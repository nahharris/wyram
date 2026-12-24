defmodule Wyram.Character.Query do
  @moduledoc """
  A question about terrain. An ability returns queries from `queries/1` and reads the answers in
  `update/1`, under the same keys. It can ask at most 8 per step.

  Queries use the creature's own body where it stands now. Options:

  - `from:` asks at another position of the feet, at most 64 blocks away.
  - `posture:` asks for the body in another posture, which `creature.body.postures` must have.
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

  defp valid_query?(%__MODULE__{kind: :sweep} = query, at),
    do:
      vector?(query.from, &(abs(&1) <= 1_000_000)) and vector?(query.by, &(abs(&1) <= 8)) and
        near?(query.from, at) and within?(query.radius, 0.1, 2) and within?(query.height, 0.1, 8)

  defp valid_query?(_, _), do: false

  defp vector?({x, y, z}, allowed), do: Enum.all?([x, y, z], &(is_number(&1) and allowed.(&1)))
  defp vector?(_, _), do: false

  defp near?({x, y, z}, {a, b, c}),
    do: Enum.all?([x - a, y - b, z - c], &(abs(&1) <= @reach))

  defp within?(value, min, max), do: is_number(value) and value >= min and value <= max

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
