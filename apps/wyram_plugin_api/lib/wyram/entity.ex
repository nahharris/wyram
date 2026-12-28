defmodule Wyram.Entity do
  @moduledoc """
  Something in the world that moves by itself and is not a block, as plain data. A projectile is one.

  - `kind`: what it is like, such as a `Wyram.Entity.Projectile`. It says how the entity falls and bounces.
  - `position`, `velocity`: in blocks and blocks per second.
  - `way`: where its point looks, as a direction 1 long.
  - `hold`: `:loose` while it flies, falls or slides. `{:block, into}` when a block holds it, where `into` is
    a short way into that block. `{:creature, id, at, way}` when it is stuck in a creature, with its place and
    direction as seen from the feet and the front of that body.
  - `shot`: what it still does to whoever it meets, or nil once its flight ended.
  - `broken`: it snapped, and is gone soon.
  - `falls`: the step in which it falls off the creature that it is stuck in.
  - `until`: the step in which it vanishes.

  `Wyram.Entities` moves all of them together. The functions here are the law of motion for each.
  """
  alias Wyram.Ability.Vector
  alias Wyram.Character.{Immersion, Touch}

  @enforce_keys [:id, :kind, :position, :velocity, :way, :until]
  defstruct [
    :id,
    :kind,
    :position,
    :velocity,
    :way,
    :until,
    hold: :loose,
    wet: nil,
    shot: nil,
    broken: false,
    falls: nil,
    revision: 0
  ]

  @type vector :: {number(), number(), number()}
  @type hold ::
          :loose | {:block, vector()} | {:creature, String.t(), vector(), vector()}
  @type t :: %__MODULE__{
          id: pos_integer(),
          kind: struct(),
          position: vector(),
          velocity: vector(),
          way: vector(),
          until: pos_integer(),
          hold: hold(),
          wet: Immersion.t() | nil,
          shot: map() | nil,
          broken: boolean(),
          falls: pos_integer() | nil,
          revision: non_neg_integer()
        }

  # Nothing moves faster, in blocks per second. So the way of a step is always short enough for one ray.
  @fastest 200.0
  # How much of the speed along a side is lost for each block per second that it is pressed against it.
  @rub 0.5

  @doc "The velocity after `dt` seconds of falling, through the air or a liquid."
  @spec fall(vector(), struct(), Immersion.t() | nil, number()) :: vector()
  def fall({x, y, z}, kind, wet, dt) do
    lift = if wet, do: kind.buoyancy * wet.buoyancy * wet.part, else: 0.0
    kept = :math.exp(-kind.drag * dt) * if wet, do: Immersion.kept(wet, dt), else: 1.0

    limited({x * kept, (y - kind.gravity * (1.0 - lift) * dt) * kept, z * kept})
  end

  defp limited(velocity) do
    speed = Vector.size(velocity)
    if speed > @fastest, do: Vector.scale(velocity, @fastest / speed), else: velocity
  end

  @doc """
  The velocity after meeting a side of a block. The part into the side comes back, as much as the entity and
  the block bounce. The part along the side rubs off, less on a slippery one. It is never faster than before.
  """
  @spec bounce(vector(), struct(), Touch.t()) :: vector()
  def bounce(velocity, kind, touch) do
    out = out(touch.side)
    against = -Vector.dot(velocity, out)

    if against <= 0.0 do
      velocity
    else
      along = Vector.add(velocity, Vector.scale(out, against))
      back = max(kind.bounce, touch.bounciness)
      speed = Vector.size(along)
      left = rubbed(speed, against * (1.0 + back), Touch.grip(touch))
      along = if speed > 0.0, do: Vector.scale(along, left / speed), else: along
      Vector.add(along, Vector.scale(out, against * back))
    end
  end

  @doc false
  # What is left of the speed along a side. `verification/lean/Flights.lean` proves it.
  def rubbed(speed, pressed, grip), do: max(speed - @rub * grip * pressed, 0.0)

  @doc "The direction out of a side of a block."
  @spec out(atom()) :: vector()
  def out(:top), do: {0.0, 1.0, 0.0}
  def out(:bottom), do: {0.0, -1.0, 0.0}
  def out(:north), do: {0.0, 0.0, -1.0}
  def out(:south), do: {0.0, 0.0, 1.0}
  def out(:west), do: {-1.0, 0.0, 0.0}
  def out(:east), do: {1.0, 0.0, 0.0}

  @doc """
  When a point that starts at `from` and moves by `by` first is in the box from `low` to `high`: a part of
  that way from 0 to `last`, or nil when it never is.
  """
  @spec meet(vector(), vector(), vector(), vector(), number()) :: number() | nil
  def meet({x, y, z}, {dx, dy, dz}, {a, b, c}, {d, e, f}, last) do
    with {_, _} = span <- within(0.0, last, x, dx, a, d),
         {_, _} = span <- within(span, y, dy, b, e),
         {first, _} <- within(span, z, dz, c, f),
         do: first
  end

  defp within({first, last}, from, by, low, high), do: within(first, last, from, by, low, high)

  @doc false
  # The part of the time from `first` to `last` in which a value that starts at `from` is from `low` to `high`.
  def within(first, last, from, by, low, high) do
    cond do
      by == 0 ->
        if from >= low and from <= high, do: {first, last}

      by > 0 ->
        between(max(first, (low - from) / by), min(last, (high - from) / by))

      true ->
        between(max(first, (high - from) / by), min(last, (low - from) / by))
    end
  end

  defp between(first, last), do: if(first <= last, do: {first, last})
end
