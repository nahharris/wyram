defmodule Wyram.Character.Strike do
  @moduledoc """
  One strike of a creature, as plain data. An ability proposes it with `Wyram.Character.Turn.strike/2`.

  - `reach`: how far it goes, in blocks.
  - `aim`: where it goes. `:look` is from the eyes along the look, `:low` from just above the feet straight
    ahead, and `:down` from there straight down. `:level` is from the middle of the body straight ahead, wherever
    the look goes up or down, and pushes everybody away from there instead of ahead. It is for a spin.
  - `width`: how far beside that line it still touches a body.
  - `arc`: how wide it sweeps to both sides together, in degrees. Each body in it is met by the line that
    comes closest to its middle. 0 is a thrust along one line. A strike straight down has no arc.
  - `kind`: `:cut`, `:pierce` or `:blunt`.
  - `harm`: a fraction of full health, before weak spots and speed.
  - `push` and `lift`: the speed that it gives to a body of weight 1, ahead and up, in blocks per second.
  - `heavy`: whether it knocks open a block that it meets; see `Wyram.Ability.Block`.
  - `opens`: for how many seconds such a block then stays down at least, if it is a heavy one. A block that stays
    down longer by itself still does.
  - `miss`: for how many seconds it leaves the striker open if it lands on nobody. Until then every strike of
    a `Wyram.Ability.Punch` or a `Wyram.Ability.Kick` is at its weakest, with any weapon, and doesn't recover.
    Everything else still works. A strike straight down never does this, because it can go on for many steps.

  At the end of the step the engine finds everyone the strike touches with a clear line through terrain,
  and gives each a `Wyram.Character.Hit`. The part is the one that its line aims at. Harm and push grow
  with the speed at which the two close; see `gain/1`. In the next step the struck creatures take their
  hits, and `Wyram.Character.Turn.landed/1` tells the ability how many it struck.
  """
  alias Wyram.Ability.Vector
  alias Wyram.Character.{Body, Hit, Plain}

  @farthest 6.0
  # The closing speed at which speed begins to count, and how much more doubles a strike, in blocks per
  # second. `verification/lean/Strikes.lean` proves `gain/1` and `strength/3` with these numbers.
  @walk 5.0
  @doubles 25.0
  @tiny 1.0e-9
  # Nobody needs to know about a longer rest, in seconds.
  @long 60.0
  # How far inside of a body a strike meets it at least, in blocks.
  @edge 0.01
  @aims [:look, :low, :level, :down]
  @limits [
    reach: {0, @farthest},
    width: {0, 2},
    arc: {0, 360},
    harm: {0, 10},
    push: {0, 100},
    lift: {-100, 100},
    opens: {0, 10},
    miss: {0, 10}
  ]
  # How far up a body the strikes begin that don't come from the eyes, as a part of its height.
  @shin 0.2
  @middle 0.5

  defstruct reach: 2.0,
            width: 0.2,
            arc: 0.0,
            aim: :look,
            kind: :blunt,
            harm: 0.0,
            push: 0.0,
            lift: 0.0,
            heavy: false,
            opens: 0.0,
            miss: 0.0

  @type t :: %__MODULE__{
          reach: number(),
          width: number(),
          arc: number(),
          aim: :look | :low | :level | :down,
          kind: Hit.kind(),
          harm: number(),
          push: number(),
          lift: number(),
          heavy: boolean(),
          opens: number(),
          miss: number()
        }

  @spec valid?(term()) :: boolean()
  def valid?(%__MODULE__{} = strike) do
    strike.aim in @aims and strike.kind in Hit.kinds() and is_boolean(strike.heavy) and
      Enum.all?(@limits, fn {name, {least, most}} ->
        Plain.number?(Map.fetch!(strike, name), least, most)
      end)
  end

  def valid?(_), do: false

  @doc "What `aim` can be."
  @spec aims() :: [atom()]
  def aims, do: @aims

  @doc false
  # Where a strike of this creature begins, and its direction to this target.
  def line(%{aim: :look} = strike, %{position: {x, y, z}} = striker, target),
    do:
      {{x, y + striker.eye_height, z},
       Vector.look(striker.yaw + turned(strike, striker, target), striker.pitch)}

  def line(%{aim: aim} = strike, %{position: {x, y, z}} = striker, target) do
    way =
      if aim == :down,
        do: {0.0, -1.0, 0.0},
        else: Vector.look(striker.yaw + turned(strike, striker, target), 0.0)

    from = if aim == :level, do: @middle, else: @shin
    {{x, y + striker.height * from, z}, way}
  end

  # How far a sweep turns away from the middle to meet a target, in radians.
  defp turned(%{arc: arc}, _striker, _target) when arc == 0, do: 0.0

  defp turned(%{arc: arc}, %{position: {x, _, z}, yaw: yaw}, %{position: {to_x, _, to_z}}) do
    off = :math.atan2(to_x - x, z - to_z) - yaw
    around = 2 * :math.pi()
    within_arc(off - around * round(off / around), arc * :math.pi() / 360)
  end

  @doc false
  # The angle in an arc of `half` to each side that is nearest to `off`.
  # `verification/lean/Strikes.lean` proves it.
  def within_arc(off, half), do: min(max(off, -half), half)

  @doc """
  How much harder a strike lands at this closing speed: 1.0 up to walking speed, then evenly up to 2.0 at
  30 blocks per second.
  """
  @spec gain(number()) :: float()
  def gain(closing), do: 1.0 + min(max((closing - @walk) / @doubles, 0.0), 1.0)

  @doc """
  What is left of a strike `since` seconds after the last one, as a part of its full strength. It grows
  from `weakest`, slowly at first, and is whole again after `cooldown` seconds.
  """
  @spec strength(number(), number(), number()) :: float()
  def strength(since, cooldown, weakest) do
    rested = min(since / cooldown, 1.0)
    weakest + (1.0 - weakest) * (rested * rested)
  end

  @doc """
  The same for a creature that a missed strike leaves open for `open` more seconds: exactly `weakest` until
  that is over.
  """
  @spec strength(number(), number(), number(), number()) :: number()
  def strength(_since, _cooldown, weakest, open) when open > 0, do: weakest
  def strength(since, cooldown, weakest, _open), do: strength(since, cooldown, weakest)

  @doc """
  How long a strike rested after a step of `dt` seconds. It stands still while a missed strike leaves its
  creature open for `open` more seconds.
  """
  @spec rest(number(), number(), number()) :: number()
  def rest(since, _dt, open) when open > 0, do: since
  def rest(since, dt, _open), do: min(since + dt, @long)

  @doc false
  # For how long a creature is still open after a step. `verification/lean/Strikes.lean` proves this and both above.
  def close(open, dt), do: max(open - dt, 0.0)

  @doc false
  # For how long a block still has to stay down after a step in which it was knocked open for `knocked` seconds, or 0
  # for not at all. No hit makes it shorter. `verification/lean/Strikes.lean` proves it.
  def down(before, dt, knocked), do: max(close(before, dt), knocked)

  @doc false
  # Where a strike touches a body: the point that its line comes closest to, inside of the body. Nil
  # when it doesn't touch it. The floor below a body and a wall beside it are no cover, so the point is
  # never on its surface.
  def touch(strike, from, look, target) do
    by = Vector.scale(look, strike.reach)
    {x, y, z} = target.position
    {left, right} = {x - target.radius, x + target.radius}
    {bottom, top} = {y, y + target.height}
    {back, front} = {z - target.radius, z + target.radius}
    width = strike.width

    with {_, _} = span <-
           side({0.0, 1.0}, elem(from, 0), elem(by, 0), left - width, right + width),
         {_, _} = span <- side(span, elem(from, 1), elem(by, 1), bottom - width, top + width),
         {first, last} <- side(span, elem(from, 2), elem(by, 2), back - width, front + width) do
      at = nearest(from, by, {x, z}) |> max(first) |> min(last)
      {a, b, c} = Vector.add(from, Vector.scale(by, at))
      {inside(a, left, right), inside(b, bottom, top), inside(c, back, front)}
    end
  end

  # The part of a line between two sides of a box.
  defp side({first, last}, from, by, lower, upper) when abs(by) < @tiny,
    do: if(from >= lower and from <= upper, do: {first, last})

  defp side({first, last}, from, by, lower, upper) do
    {one, two} = {(lower - from) / by, (upper - from) / by}
    {first, last} = {max(first, min(one, two)), min(last, max(one, two))}
    if first <= last, do: {first, last}
  end

  # How far along the line it comes closest to the middle of a body, seen from above.
  defp nearest({x, _, z}, {dx, _, dz}, {to_x, to_z}) do
    long = dx * dx + dz * dz
    if long < @tiny, do: 0.0, else: ((to_x - x) * dx + (to_z - z) * dz) / long
  end

  defp inside(value, lower, upper) do
    edge = min(@edge, (upper - lower) / 4)
    value |> max(lower + edge) |> min(upper - edge)
  end

  defp pushed(%{aim: :level}, _striker, {x, _, z}, push), do: {x * push, z * push}
  defp pushed(_strike, striker, _look, push), do: Vector.level(striker.yaw, push, 0.0)

  @doc false
  # The hit that a strike gives to a body that it touches here.
  def hit(strike, striker, from, look, target, {_, height, _} = point) do
    way = Vector.sub(point, from)
    far = Vector.size(way)
    way = if far < @tiny, do: look, else: Vector.scale(way, 1 / far)
    gain = gain(Vector.dot(Vector.sub(striker.velocity, target.velocity), way))
    {part, weak} = Body.part(target.body, (height - elem(target.position, 1)) / target.height)
    {x, z} = pushed(strike, striker, look, strike.push * gain)

    %Hit{
      part: part,
      kind: strike.kind,
      harm: strike.harm * weak * gain,
      speed: gain,
      push: {x, strike.lift * gain, z},
      way: way,
      heavy: strike.heavy,
      opens: strike.opens
    }
  end
end
