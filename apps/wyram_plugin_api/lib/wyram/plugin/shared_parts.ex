defmodule Wyram.Plugin.SharedParts do
  @moduledoc """
  Stores each list of structure parts once in a plugin's catalog file.

  The same remains lie in several biomes, and a compiled catalog holds every biome several
  times: on its own, in the world that lists it, in the game, and again in the interface for
  plugins that build on this one. `pack/1` moves each distinct list of parts to `shared` and
  leaves a reference in its place. `unpack/1` puts the lists back, so everything that reads
  an artifact after it sees the same terms as before.

  A reference only stands where the parts of a `Wyram.WorldGen.Structure` stand, and names
  one list that holds no references itself. `unpack/1` adds up what it would put back first
  and refuses an artifact that would grow too large.
  """
  alias Wyram.WorldGen.Structure

  @tag "wyram:shared"
  # All copies of all parts of one artifact, as they would be written out.
  @max_unpacked_bytes 128 * 1024 * 1024

  @doc "The artifact as it is written to disk."
  @spec pack(map()) :: map()
  def pack(%{} = artifact) do
    {artifact, pool} = swap(Map.delete(artifact, :shared), %{}, &store/2)

    if map_size(pool) == 0 do
      artifact
    else
      shared = pool |> Enum.sort_by(&elem(&1, 1)) |> Enum.map(&elem(&1, 0))
      Map.put(artifact, :shared, shared)
    end
  end

  @doc "The artifact as the compiler made it."
  @spec unpack(term()) ::
          {:ok, term()} | {:error, :invalid_shared_parts | :shared_parts_too_large}
  def unpack(%{shared: shared} = artifact) when is_list(shared) do
    parts = List.to_tuple(shared)
    sizes = shared |> Enum.map(&:erlang.external_size/1) |> List.to_tuple()
    artifact = Map.delete(artifact, :shared)

    fetch = fn index, total ->
      if is_integer(index) and index >= 0 and index < tuple_size(parts),
        do: {elem(parts, index), total + elem(sizes, index)},
        else: throw(:invalid_shared_parts)
    end

    # Count first: putting the parts back is cheap, but writing them out is not.
    {_, total} = swap(artifact, 0, fn choice, total -> {choice, load(choice, total, fetch)} end)

    if total > @max_unpacked_bytes do
      {:error, :shared_parts_too_large}
    else
      {artifact, _} =
        swap(artifact, 0, fn
          {@tag, index}, total -> fetch.(index, total)
          _other, _total -> throw(:invalid_shared_parts)
        end)

      {:ok, artifact}
    end
  catch
    :invalid_shared_parts -> {:error, :invalid_shared_parts}
  end

  def unpack(%{shared: _}), do: {:error, :invalid_shared_parts}
  def unpack(artifact), do: {:ok, artifact}

  defp load({@tag, index}, total, fetch), do: index |> fetch.(total) |> elem(1)
  defp load(_other, _total, _fetch), do: throw(:invalid_shared_parts)

  defp store(choice, pool) do
    index = Map.get_lazy(pool, choice, fn -> map_size(pool) end)
    {{@tag, index}, Map.put(pool, choice, index)}
  end

  # Hands every list of parts to `change`, in an order that depends on the artifact alone.
  defp swap(
         %{__struct__: Structure, parts: parts, alternatives: alternatives} = value,
         acc,
         change
       )
       when is_list(alternatives) do
    {parts, acc} = change.(parts, acc)
    {alternatives, acc} = Enum.map_reduce(alternatives, acc, change)
    {%{value | parts: parts, alternatives: alternatives}, acc}
  end

  defp swap(%{} = map, acc, change) do
    {pairs, acc} =
      map
      |> :maps.iterator(:ordered)
      |> :maps.to_list()
      |> Enum.map_reduce(acc, fn {key, value}, acc ->
        {value, acc} = swap(value, acc, change)
        {{key, value}, acc}
      end)

    {:maps.from_list(pairs), acc}
  end

  defp swap([head | tail], acc, change) do
    {head, acc} = swap(head, acc, change)
    {tail, acc} = swap(tail, acc, change)
    {[head | tail], acc}
  end

  defp swap(tuple, acc, change) when is_tuple(tuple) do
    {values, acc} = tuple |> Tuple.to_list() |> swap(acc, change)
    {List.to_tuple(values), acc}
  end

  defp swap(other, acc, _change), do: {other, acc}
end
