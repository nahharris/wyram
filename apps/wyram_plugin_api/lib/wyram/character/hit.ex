defmodule Wyram.Character.Hit do
  @moduledoc """
  One hit on a creature, as plain data.

  - `part`: which part of the body it met, such as `:head` or `:body`.
  - `kind`: `:cut`, `:pierce` or `:blunt`.
  - `harm`: a fraction of full health, with weak spots and speed already counted.
  - `speed`: how much the closing speed added, from 1.0 for none to 2.0.
  - `push`: which way it pushes and how hard. A body of weight 1 gets this velocity, in blocks per second.
  - `way`: the direction in which it travels, 1 long, or nil when it comes from nowhere. A shield needs it.
  - `heavy`: whether it knocks a block open, as a heavy strike with a full charge does.
  - `opens`: for how many seconds a heavy one keeps that block down at least.

  `Wyram.Character.State.hit/2` gives a hit to a creature. It counts in the creature's next step, exactly
  once. The abilities of the creature see it there under `turn.hits`. In `update/1` they can lower it
  with `lower/2`, as armor does. Then the push moves the body, and `settle/1` sees what was left.

  Health then takes the harm that is left, together with that of a fall, a burn or drowning in the same step.
  In Creative play it takes none, and neither does a creature whose definition says `dies: false`.
  """
  alias Wyram.Character.Plain

  @kinds [:cut, :pierce, :blunt]
  @most_harm 100
  @most_push 1_000

  defstruct part: :body,
            kind: :blunt,
            harm: 0.0,
            speed: 1.0,
            push: {0.0, 0.0, 0.0},
            way: nil,
            heavy: false,
            opens: 0.0

  @type kind :: :cut | :pierce | :blunt
  @type vector :: {number(), number(), number()}
  @type t :: %__MODULE__{
          part: atom(),
          kind: kind(),
          harm: number(),
          speed: number(),
          push: vector(),
          way: vector() | nil,
          heavy: boolean(),
          opens: number()
        }

  @spec kinds() :: [kind()]
  def kinds, do: @kinds

  @spec valid?(term()) :: boolean()
  def valid?(%__MODULE__{part: part, kind: kind, harm: harm, speed: speed, push: push} = hit) do
    Plain.name?(part) and kind in @kinds and Plain.number?(harm, 0, @most_harm) and
      Plain.number?(speed, 1, 2) and push?(push) and
      way?(hit.way) and is_boolean(hit.heavy) and Plain.number?(hit.opens, 0, 10)
  end

  def valid?(_), do: false

  defp push?({x, y, z}), do: speed?(x) and speed?(y) and speed?(z)
  defp push?(_), do: false

  defp way?(nil), do: true
  defp way?({x, y, z}), do: along?(x) and along?(y) and along?(z)
  defp way?(_), do: false

  defp along?(value), do: Plain.number?(value, -1.01, 1.01)
  defp speed?(value), do: Plain.number?(value, -@most_push, @most_push)

  @doc "The same hit with only a part of its harm and its push left, each from 0 to 1."
  @spec lower(t(), harm: number(), push: number()) :: t()
  def lower(%__MODULE__{push: {x, y, z}} = hit, left) do
    harm = Keyword.get(left, :harm, 1.0)
    push = Keyword.get(left, :push, 1.0)
    %{hit | harm: hit.harm * harm, push: {x * push, y * push, z * push}}
  end

  @doc "The harm of all these hits together."
  @spec harm([t()]) :: number()
  def harm([]), do: 0.0
  def harm([%{harm: harm} | hits]), do: harm + harm(hits)

  @doc false
  # Whether an ability left every hit in its place and made none of them worse. This and `pushed/3`
  # are plain enough for `verification/lean/Hits.lean`, which proves them as they stand.
  def lowered?([], []), do: true

  def lowered?([before | others], [hit | hits]),
    do: lower?(before, hit) and lowered?(others, hits)

  def lowered?(_, _), do: false

  defp lower?(same, same), do: true

  defp lower?(
         %{part: part, kind: kind, speed: speed, harm: most, push: strongest},
         %__MODULE__{part: part, kind: kind, speed: speed, harm: harm, push: push} = hit
       ),
       do: valid?(hit) and harm <= most and weaker?(strongest, push)

  defp lower?(_, _), do: false

  defp weaker?({x, y, z}, {a, b, c}), do: less?(x, a) and less?(y, b) and less?(z, c)

  # Between nothing and what it was, so a push is never turned around.
  defp less?(before, now) when before >= 0, do: now >= 0 and now <= before
  defp less?(before, now), do: now <= 0 and now >= before

  @doc false
  # The velocity of a body of this weight after the pushes.
  def pushed(velocity, [], _weight), do: velocity

  def pushed({x, y, z}, [%{push: {a, b, c}} | hits], weight),
    do: pushed({x + a / weight, y + b / weight, z + c / weight}, hits, weight)
end
