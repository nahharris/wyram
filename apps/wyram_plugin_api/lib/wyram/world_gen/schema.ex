defmodule Wyram.WorldGen.Schema do
  @moduledoc false
  alias Wyram.Block.{Ref, Submerged}

  def new!(module, attrs) when is_map(attrs) do
    fields = Map.keys(module.__struct__()) -- [:__struct__]

    if unknown = Enum.find(Map.keys(attrs), &(&1 not in fields)),
      do: raise(ArgumentError, "unknown world generation field #{inspect(unknown)}")

    value = struct!(module, attrs)

    if module.validate(value) != :ok,
      do: raise(ArgumentError, "invalid #{inspect(module)}#{explain(module, value)}")

    value
  end

  defp explain(module, value),
    do: if(function_exported?(module, :problem, 1), do: ": #{module.problem(value)}")

  def complete?(value, module) when is_map(value),
    do:
      Map.get(value, :__struct__) == module and
        Enum.sort(Map.keys(value)) == Enum.sort(Map.keys(module.__struct__()))

  def complete?(_, _), do: false

  @doc """
  What is wrong with a value of `module`: the first setting that is not allowed, what it is and
  what it takes. Nil if nothing is.

  Each check is `{setting, allowed?, takes}`, or `{setting, problem}` where `problem` explains
  a setting that has parts of its own. They run in order, and only until one fails, so a check
  can count on those before it.
  """
  def problem(value, module, checks) do
    cond do
      complete?(value, module) -> Enum.find_value(checks.(value), &failed(&1, value))
      is_struct(value, module) -> "fields are missing or unknown"
      true -> "is #{show(value)}, but takes a #{name(module)}"
    end
  end

  defp failed({key, problem}, value) do
    problem = problem.(Map.fetch!(value, key))
    problem && "#{key}: #{problem}"
  end

  defp failed({key, allowed?, takes}, value) do
    value = Map.fetch!(value, key)
    if not allowed?.(value), do: "#{key}: is #{show(value)}, but takes #{takes}"
  end

  @doc "The check of a whole number."
  def whole(key, low, high),
    do: {key, &integer?(&1, low, high), "a whole number from #{low} to #{high}"}

  @doc "The check of any number."
  def number(key, low, high),
    do: {key, &number?(&1, low, high), "a number from #{low} to #{high}"}

  def salt, do: whole(:salt, 0, 4_294_967_295)

  @doc "The check of a setting that is nil or a value of `module`."
  def optional(key, module) do
    {key,
     fn
       nil -> nil
       value when is_struct(value, module) -> module.problem(value)
       value -> "is #{show(value)}, but takes a #{name(module)} or nil"
     end}
  end

  @doc """
  What is wrong with a list of up to `most` values of `module`. Those with a salt each need one
  of their own. `more` can ask for more than `module` does.
  """
  def list_problem(values, module, most, more \\ fn _ -> nil end)

  def list_problem(values, module, most, more) when is_list(values) do
    if length(values) > most,
      do: "are #{length(values)}, but at most #{most} are allowed",
      else: member_problem(values, module, more) || salt_problem(values)
  end

  def list_problem(value, module, _, _),
    do: "takes a list of #{name(module)}, but is #{show(value)}"

  defp member_problem(values, module, more) do
    values
    |> Enum.with_index(1)
    |> Enum.find_value(fn {value, number} ->
      problem = module.problem(value) || more.(value)
      problem && "#{member(value, number)}: #{problem}"
    end)
  end

  defp salt_problem(values) do
    salts = for %{salt: salt} <- values, do: salt

    case salts -- Enum.uniq(salts) do
      [] -> nil
      [salt | _] -> "two have the salt #{salt}, but each needs a salt of its own"
    end
  end

  @doc "How messages name one value of a list, by its place and by what tells it from others."
  def member(value, number) do
    known =
      for key <- [:kind, :salt],
          is_map(value) and is_map_key(value, key),
          do: "#{key}: #{show(Map.fetch!(value, key))}"

    "number #{number}" <> if(known == [], do: "", else: " (#{Enum.join(known, ", ")})")
  end

  @doc "A value as messages show it: short, and blocks by their name."
  def show(%Submerged{} = value) do
    if place?(value), do: "#{show(value.block)} in #{show(value.liquid)}", else: cut(value)
  end

  def show(%Ref{} = value), do: if(ref?(value), do: Ref.canonical_id(value), else: cut(value))
  def show(value), do: cut(value)

  defp cut(value), do: inspect(value, limit: 6, printable_limit: 60)
  defp name(module), do: "%#{inspect(module)}{}"

  def number?(value, low, high), do: is_number(value) and value >= low and value <= high
  def integer?(value, low, high), do: is_integer(value) and value >= low and value <= high

  def ref?(%Ref{} = ref),
    do: complete?(ref, Ref) and match?({:ok, _}, Ref.new(ref.plugin_id, ref.local_id))

  def ref?(_), do: false

  @doc "Whether something can grow or stand in the world: a block, or one in a liquid."
  def place?(%Submerged{} = place),
    do: complete?(place, Submerged) and ref?(place.block) and ref?(place.liquid)

  def place?(ref), do: ref?(ref)
  def result(true), do: :ok
  def result(_), do: {:error, :invalid_worldgen}
end
