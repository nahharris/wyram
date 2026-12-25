defmodule Wyram.Character.Query do
  @moduledoc """
  A question about terrain. An ability returns queries from `queries/1` and reads the answers in
  `update/1`, or returns them from `arrival_queries/1` and reads the answers in `arrive/1`. The
  answers have the keys of the queries. An ability can ask at most 8 each time.

  `sweep/3` and `support/2` move a body, and `ray/3` and `block/2` look for a block. The questions of all
  creatures go to the terrain together, so asking costs little, but a creature that doesn't need an
  answer shouldn't ask.

  Sweeps use the creature's own body where it stands before the step. Options:

  - `from:` asks at another position of the feet, at most 64 blocks away. Terrain past the end of
    the world, 1 000 000 blocks from its origin, is always missing.
  - `posture:` asks for the body in another posture, which `creature.body.postures` must have.
  - `size:` asks for a smaller or larger body than the creature's, as `{radius, height}`, such as a hand
    that feels for an edge. The radius is from 0.1 to 2 and the height from 0.1 to 8.

  Make queries with the functions here and don't look inside them. Later versions add functions for
  other kinds of questions, each with its own kind of answer.
  """
  alias Wyram.Character.{Contact, Ray, State, Turn}

  @enforce_keys [:kind, :args]
  defstruct [:kind, :args]

  @type vector :: {number(), number(), number()}
  @type t :: %__MODULE__{kind: atom(), args: tuple()}
  @type answer :: Contact.t() | Ray.t()
  @type terrain :: ([tuple()] -> {:ok, [tuple()]} | {:error, term()})

  @limit 8
  @reach 64
  @support 0.05
  @still {0.0, 0.0, 0.0}

  @doc "Move the body by up to 8 blocks per axis. The answer is a `Wyram.Character.Contact`."
  @spec sweep(Turn.t(), vector(), keyword()) :: t()
  def sweep(turn, by, options \\ [])

  def sweep(%Turn{creature: creature}, by, []),
    do: sweep(creature.position, by, creature.radius, creature.height)

  def sweep(%Turn{creature: creature}, by, options) do
    from = Keyword.get(options, :from, creature.position)
    height = height(creature, Keyword.get(options, :posture))
    {radius, height} = Keyword.get(options, :size, {creature.radius, height})
    sweep(from, by, radius, height)
  end

  @doc "Whether the body would stand on something. The answer is a contact; read `grounded`."
  @spec support(Turn.t(), keyword()) :: t()
  def support(turn, options \\ []), do: sweep(turn, {0.0, -@support, 0.0}, options)

  @doc """
  How deep the body would be in a liquid. The answer is a contact; read `immersion`, which is nil
  where it is dry. `Wyram.Character.Contact.clear?/1` says whether the body has room there.

  The creature's own `turn.contact` and `turn.arrival` already say it for where the body is and
  where it would end up.
  """
  @spec immersion(Turn.t(), keyword()) :: t()
  def immersion(turn, options \\ []), do: sweep(turn, {0.0, 0.0, 0.0}, options)

  @doc """
  Look along a straight line of up to 8 blocks per axis. The answer is a `Wyram.Character.Ray` with the
  first solid block on the line.

      Query.ray(turn, {0.0, -8.0, 0.0})

  The line starts at the eyes of the creature. `from:` starts it at another point, at most 64 blocks from
  the feet. To look further, go on from where the answer ended in the next step.
  """
  @spec ray(Turn.t(), vector(), keyword()) :: t()
  def ray(%Turn{creature: creature}, by, options \\ []) do
    {x, y, z} = creature.position
    from = Keyword.get(options, :from, {x, y + creature.eye_height, z})
    %__MODULE__{kind: :ray, args: {:ray, floats(from), floats(by)}}
  end

  @doc """
  The block in one cell, given as whole numbers. The answer is a `Wyram.Character.Ray` that has a
  `touch` when a solid block is there. The cell can be 64 blocks away from the feet.
  """
  @spec block(Turn.t(), Ray.cell()) :: t()
  def block(turn, {x, y, z}), do: ray(turn, @still, from: {x + 0.5, y + 0.5, z + 0.5})

  # Terrain takes these arguments as they are.
  defp sweep(from, by, radius, height),
    do: %__MODULE__{kind: :sweep, args: {floats(from), floats(by), radius / 1, height / 1}}

  defp floats({x, y, z} = same) when is_float(x) and is_float(y) and is_float(z), do: same
  defp floats({x, y, z}), do: {x / 1, y / 1, z / 1}

  defp height(creature, nil), do: creature.height
  defp height(creature, posture), do: creature.body.postures |> Map.fetch!(posture) |> elem(0)

  @doc false
  # The keys and the queries of what an ability returned, in the same order.
  @spec read(term(), State.t()) :: {:ok, [term()], [t()]} | :invalid
  def read(queries, _) when queries == %{}, do: {:ok, [], []}

  def read(queries, creature)
      when is_non_struct_map(queries) and map_size(queries) <= @limit,
      do: read(:maps.to_list(queries), creature.position, [], [])

  def read(_, _), do: :invalid

  defp read([], _at, keys, queries), do: {:ok, keys, queries}

  defp read([{key, query} | rest], at, keys, queries) do
    if valid?(query, at), do: read(rest, at, [key | keys], [query | queries]), else: :invalid
  end

  # Terrain only takes floats.
  defguardp is_near(value, at) when is_float(value) and abs(value - at) <= @reach
  defguardp is_size(value, max) when is_float(value) and value >= 0.1 and value <= max
  defguardp is_step(value) when is_float(value) and abs(value) <= 8

  # A new kind of question gets a clause here and in answer/2, and terrain has to know its arguments.
  defp valid?(
         %__MODULE__{kind: :sweep, args: {{x, y, z}, by, radius, height}} = query,
         {a, b, c}
       )
       when map_size(query) == 3 and is_near(x, a) and is_near(y, b) and is_near(z, c) and
              is_size(radius, 2) and is_size(height, 8),
       do: step?(by)

  defp valid?(%__MODULE__{kind: :ray, args: {:ray, {x, y, z}, by}} = query, {a, b, c})
       when map_size(query) == 3 and is_near(x, a) and is_near(y, b) and is_near(z, c),
       do: step?(by)

  defp valid?(_, _), do: false

  defp step?({x, y, z}), do: is_step(x) and is_step(y) and is_step(z)
  defp step?(_), do: false

  @doc false
  # Answers every query, in order, with one terrain call for all of them.
  @spec answer([t()], terrain()) :: {:ok, [answer()]} | {:error, term()}
  def answer(queries, terrain) do
    with {:ok, results} <- terrain.(Enum.map(queries, & &1.args)),
         do: {:ok, Enum.zip_with(queries, results, &answer_to/2)}
  end

  defp answer_to(%{args: {:ray, from, _by}}, result), do: Ray.new(result, from)
  defp answer_to(%{args: {_from, by, _radius, _height}}, result), do: Contact.new(result, by)
end
