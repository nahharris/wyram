defmodule Wyram.Character.Query do
  @moduledoc """
  A question about terrain. An ability returns queries from `queries/1` and reads the answers in
  `update/1`, under the same keys. It can ask at most 8 per step.

  Queries use the creature's own body where it stands now. Options:

  - `from:` asks at another position of the feet, at most 64 blocks away.
  - `posture:` asks for the body in another posture.
  """
  alias Wyram.Character.{Contact, Turn}

  @enforce_keys [:kind, :from, :by, :radius, :height]
  defstruct [:kind, :from, :by, :radius, :height]

  @type vector :: {number(), number(), number()}
  @type t :: %__MODULE__{
          kind: :sweep,
          from: vector(),
          by: vector(),
          radius: number(),
          height: number()
        }
  @type terrain :: ([tuple()] -> {:ok, [tuple()]} | {:error, term()})

  @limit 8
  @batch 256
  @reach 64
  @support 0.05

  @doc "Move the body by up to 8 blocks per axis. The answer is a `Wyram.Character.Contact`."
  @spec sweep(Turn.t(), vector(), keyword()) :: t()
  def sweep(%Turn{creature: creature}, by, options \\ []) do
    %__MODULE__{
      kind: :sweep,
      from: Keyword.get(options, :from, creature.position),
      by: by,
      radius: creature.radius,
      height: height(creature, Keyword.get(options, :posture))
    }
  end

  @doc "Whether the body would stand on something. The answer is a contact; read `grounded`."
  @spec support(Turn.t(), keyword()) :: t()
  def support(turn, options \\ []), do: sweep(turn, {0.0, -@support, 0.0}, options)

  defp height(creature, nil), do: creature.height
  defp height(creature, posture), do: creature.body.postures |> Map.fetch!(posture) |> elem(0)

  @doc false
  def valid?(queries, creature) when is_map(queries) and map_size(queries) <= @limit,
    do: Enum.all?(queries, fn {_, query} -> valid_query?(query, creature.position) end)

  def valid?(_, _), do: false

  defp valid_query?(%__MODULE__{kind: :sweep, from: {_, _, _}, by: {_, _, _}} = query, at) do
    [Tuple.to_list(query.from), Tuple.to_list(query.by), Tuple.to_list(at)]
    |> Enum.zip()
    |> Enum.all?(fn {from, by, at} ->
      is_number(from) and is_number(by) and abs(by) <= 8 and abs(from - at) <= @reach and
        abs(from) <= 1_000_000
    end) and is_number(query.radius) and query.radius >= 0.1 and query.radius <= 2 and
      is_number(query.height) and query.height >= 0.1 and query.height <= 8
  end

  defp valid_query?(_, _), do: false

  @doc false
  # Answers every query, in order, with as few terrain calls as possible. A new kind of query
  # gets its own terrain call here and its own answer struct.
  @spec answer([t()], terrain()) :: {:ok, [Contact.t()]} | {:error, term()}
  def answer(queries, terrain) do
    queries
    |> Enum.chunk_every(@batch)
    |> Enum.reduce_while({:ok, []}, fn batch, {:ok, answers} ->
      case terrain.(Enum.map(batch, &lower/1)) do
        {:ok, results} ->
          contacts = Enum.zip_with(batch, results, &Contact.new(&2, &1.by))
          {:cont, {:ok, answers ++ contacts}}

        error ->
          {:halt, error}
      end
    end)
  end

  defp lower(query), do: {floats(query.from), floats(query.by), query.radius, query.height}
  defp floats({x, y, z}), do: {x / 1, y / 1, z / 1}
end
