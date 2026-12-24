defmodule Wyram.Ability.Rope do
  @moduledoc """
  What a rope does to a creature that hangs from it. This is a helper for abilities, not an ability
  itself. It only calculates, so the engine still resolves collision. `Wyram.Ability.Hook` uses it, and
  a spider on its thread can as well:

      rope = %Rope{center: {0.5, 20.0, 0.5}, length: 8.0, gravity: turn.motion.gravity, dt: turn.dt}
      swing = Rope.swing(rope, turn.creature.position, turn.motion.velocity)

  Then go to `swing.place` in `move/1` without gravity, and keep `kept/4` in `settle/1`.

  A rope only holds back. Its creature is somewhere within `length` of the `center`, and falls freely
  until the rope is tight. The center is where the feet would be if the end of the rope were at its
  anchor.

  ## Speed

  A swing makes no speed from nothing. `energy/3` counts what a creature has: its speed and its height.
  A step on the rope never leaves more of it, and as long as the rope stays tight and keeps its length,
  it takes none away either. So only `pump/3` and the drag of an ability change how high a swing goes.

  When a rope gets tight in a fall, `turned` is the part of the speed along the rope that it turns
  sideways. The rest is lost, and so is all of it below 3 blocks per second sideways, evenly less.

  ## Reeling

  A rope that gets shorter pulls its creature along. Set a negative `rate` and the shorter `length`. The
  creature then comes closer by just as much, and gets faster around the center as a skater does who
  pulls in the arms: half the length, twice the speed. That is the work of the reel, and the only way in
  which a rope adds energy, along with the lift itself.

  Close to the center this would become a whirl. So a reel never makes a creature turn faster than
  `spin` radians per second. One that turns faster already goes on turning as it does, and so gets
  slower as the rope gets shorter; see `spun/4`. `take/3` and `wind/4` say how a rope is reeled in.
  """
  @enforce_keys [:center, :length, :gravity, :dt]
  defstruct [:center, :length, :gravity, :dt, rate: 0.0, turned: 0.0, spin: 4.0]

  @typedoc """
  A rope in one step. `length` is the one at the end of the step, and `rate` how fast it got longer, in
  blocks per second. It is negative for a rope that gets shorter.
  """
  @type t :: %__MODULE__{
          center: vector(),
          length: number(),
          gravity: number(),
          dt: number(),
          rate: number(),
          turned: number(),
          spin: number()
        }
  @type vector :: {number(), number(), number()}
  @typedoc """
  Where a step ends, the velocity there, the energy that it may have, and whether the rope held the
  creature back.
  """
  @type swing :: %{place: vector(), velocity: vector(), energy: number(), held: boolean()}

  # Less than any length that matters, for sums that should be exact.
  @near 1.0e-6
  # So fast sideways a creature has to be for a fall to turn into that direction fully.
  @aside 3.0
  # The square of a speed that has no direction.
  @still 1.0e-18

  @doc """
  The length of a rope after `change` more blocks of it. It never gets longer than `most`, or than it
  was if that is more.
  """
  @spec pay(number(), number(), number()) :: number()
  def pay(length, change, most), do: min(length + change, max(length, most))

  @doc """
  The length of a rope after `change` blocks less of it. It never gets shorter than `least`, or than it
  was if that is less.
  """
  @spec take(number(), number(), number()) :: number()
  def take(length, change, least),
    do: (length - change) |> max(min(length, least)) |> min(length)

  @doc """
  How fast a reel turns after a step that can change its speed by `change`. It goes toward the `wanted`
  speed, and is never above `most`.
  """
  @spec wind(number(), number(), number(), number()) :: number()
  def wind(speed, wanted, change, most),
    do: (speed + change) |> min(wanted) |> max(speed - change) |> min(most)

  @doc """
  The speed around the center after a reel made the rope shorter. It grows as the rope shrinks, until the
  creature turns `spin` radians per second. One that turned faster before goes on turning that fast.
  """
  @spec spun(number(), number(), number(), number()) :: number()
  def spun(speed, length, shorter, spin),
    do: min(speed * length / shorter, max(spin * shorter, speed * shorter / length))

  @doc "Whether a rope of this length lets its creature be this far from the center."
  @spec reaches?(number(), number()) :: boolean()
  def reaches?(length, distance), do: distance <= length + @near

  @doc "Twice the energy of a unit of mass, from its speed and its height."
  @spec energy(vector(), number(), number()) :: number()
  def energy({x, y, z}, height, gravity), do: x * x + y * y + z * z + 2 * gravity * height

  @doc "The square of the speed that this energy leaves at a height."
  @spec left(number(), number(), number()) :: number()
  def left(energy, height, gravity), do: energy - 2 * gravity * height

  @doc "Whether the rope is tight for a creature at this place."
  @spec tight?(t(), vector()) :: boolean()
  def tight?(rope, place), do: distance(place, rope.center) >= rope.length - @near

  @doc "The part of a vector that a rope allows: all of it, or only what goes around the center."
  @spec along(t(), vector(), vector()) :: vector()
  def along(rope, place, vector) do
    if tight?(rope, place) do
      out = out(rope, place)
      add(vector, scale(out, -dot(vector, out)))
    else
      vector
    end
  end

  @doc "The part of a vector that goes to the center or away from it."
  @spec toward(t(), vector(), vector()) :: vector()
  def toward(rope, place, vector) do
    out = out(rope, place)
    scale(out, dot(vector, out))
  end

  @doc """
  The velocity after a reel that gets slower by `change` holds the creature back. A creature that comes to
  the center no faster than the rope gets shorter keeps all of its velocity.
  """
  @spec brake(t(), vector(), vector(), number()) :: vector()
  def brake(rope, place, velocity, change) do
    out = out(rope, place)
    faster = rope.rate - dot(velocity, out)
    if faster > 0, do: add(velocity, scale(out, min(change, faster))), else: velocity
  end

  @doc """
  The velocity after a push. It makes a creature no faster than the square of a speed in `most`, unless
  the creature was faster already. Then it only turns it.
  """
  @spec pump(vector(), vector(), number()) :: vector()
  def pump(velocity, push, most),
    do: at_most(add(velocity, push), max(square(velocity), most))

  @doc """
  What `pump/3` takes, so that the push alone never brings a creature above `speed` at the lowest point
  of its rope. Higher up that is less.
  """
  @spec most(t(), vector(), number()) :: number()
  def most(%{center: {_, center, _}, length: length} = rope, {_, height, _}, speed),
    do: left(speed * speed, height - (center - length), max(rope.gravity, 0.0))

  @doc "One step of a creature on a rope, as if there were no terrain."
  @spec swing(t(), vector(), vector()) :: swing()
  def swing(rope, from, velocity) do
    {_, height, _} = from
    free = fly(rope, from, velocity)

    if distance(free, rope.center) <= rope.length do
      energy = energy(velocity, height, rope.gravity)
      %{place: free, velocity: fall(rope, velocity), energy: energy, held: false}
    else
      rope |> pulled(from, caught(rope, out(rope, from), velocity)) |> Map.put(:held, true)
    end
  end

  # A reel first pulls the creature straight in, which turns it faster. The rest of the step is a swing
  # on the shorter rope, with exactly the energy that it has then.
  defp pulled(%{rate: rate, length: length} = rope, from, velocity) when rate < 0 do
    {out, far} = {out(rope, from), distance(from, rope.center)}

    if far > length do
      around = add(velocity, scale(out, -dot(velocity, out)))
      speed = :math.sqrt(square(around))
      part = if speed > @near, do: spun(speed, far, length, rope.spin) / speed, else: 1.0
      start = add(rope.center, scale(out, length))
      swing = held(%{rope | rate: 0.0}, start, scale(around, part))
      velocity = add(swing.velocity, scale(out(rope, swing.place), rate))
      energy = energy(velocity, elem(swing.place, 1), rope.gravity)
      %{swing | velocity: velocity, energy: energy}
    else
      held(rope, from, velocity)
    end
  end

  defp pulled(rope, from, velocity), do: held(rope, from, velocity)

  defp held(rope, {_, height, _} = from, velocity) do
    aim = fly(rope, from, velocity)
    out = out(rope, aim)

    place =
      if distance(aim, rope.center) > rope.length,
        do: add(rope.center, scale(out, rope.length)),
        else: aim

    energy = energy(velocity, height, rope.gravity)
    left = left(energy, elem(place, 1), rope.gravity)

    cond do
      # At the very top of a swing the rope would lift it a little. It rests there for this step.
      left < 0 -> %{place: from, velocity: {0.0, 0.0, 0.0}, energy: energy}
      place == aim -> %{place: place, velocity: fall(rope, velocity), energy: energy}
      true -> %{place: place, velocity: around(rope, from, out, velocity, left), energy: energy}
    end
  end

  # The velocity at the end of a step along the rope. On a tight rope of the same length the energy
  # says how fast that is, so a swing neither dies nor grows by rounding.
  defp around(rope, from, out, velocity, left) do
    velocity = fall(rope, velocity)
    along = add(velocity, scale(out, -max(0.0, dot(velocity, out) - rope.rate)))

    if rope.rate == 0 and tight?(rope, from) and square(along) > @still,
      do: scale(along, :math.sqrt(left / square(along))),
      else: at_most(along, left)
  end

  # What a rope that gets tight does to the speed away from the center.
  defp caught(rope, out, velocity) do
    away = dot(velocity, out)
    # A reel only pulls. What it adds is no fall that could turn sideways.
    given = max(rope.rate, 0.0)
    excess = away - given
    along = add(velocity, scale(out, -away))
    aside = :math.sqrt(square(along))

    if excess <= 0 or aside * aside <= @still do
      add(along, scale(out, min(away, given)))
    else
      turned = rope.turned * min(1.0, aside / @aside) * excess
      faster = :math.sqrt(aside * aside + turned * turned) / aside
      add(scale(along, faster), scale(out, given))
    end
  end

  @doc """
  The velocity that a creature keeps from a swing, in `settle/1`. `velocity` is what terrain left of it
  at `place`. Where nothing was in the way, that is the one of the swing.
  """
  @spec kept(t(), swing(), vector(), vector()) :: vector()
  def kept(rope, swing, {_, height, _} = place, velocity) do
    if distance(place, swing.place) <= @near,
      do: swing.velocity,
      else: at_most(velocity, max(0.0, left(swing.energy, height, rope.gravity)))
  end

  @doc "How far two places are from each other."
  @spec distance(vector(), vector()) :: float()
  def distance({x, y, z}, {a, b, c}), do: :math.sqrt(square({x - a, y - b, z - c}))

  defp fly(%{gravity: gravity, dt: dt}, {x, y, z}, {vx, vy, vz}),
    do: {x + vx * dt, y + vy * dt - gravity * dt * dt / 2, z + vz * dt}

  defp fall(%{gravity: gravity, dt: dt}, {x, y, z}), do: {x, y - gravity * dt, z}

  # The direction away from the center. At the center there is none.
  defp out(%{center: {a, b, c}}, {x, y, z}) do
    away = {x - a, y - b, z - c}
    far = :math.sqrt(square(away))
    if far <= @near, do: {0.0, 0.0, 0.0}, else: scale(away, 1 / far)
  end

  defp at_most(velocity, most) do
    speed = square(velocity)
    if speed <= most, do: velocity, else: scale(velocity, :math.sqrt(most / speed))
  end

  defp square(vector), do: dot(vector, vector)
  defp dot({x, y, z}, {a, b, c}), do: x * a + y * b + z * c
  defp add({x, y, z}, {a, b, c}), do: {x + a, y + b, z + c}
  defp scale({x, y, z}, by), do: {x * by, y * by, z * by}
end
