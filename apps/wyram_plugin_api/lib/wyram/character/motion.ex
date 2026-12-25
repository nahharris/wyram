defmodule Wyram.Character.Motion do
  @moduledoc """
  What abilities propose for one step. The engine turns it into a position.

  - `velocity` starts as the creature's own velocity, in blocks per second. A liquid already took
    its part.
  - `gravity` starts as the body's gravity, less what a liquid carries. Set 0.0 to follow `velocity`
    exactly, or a negative value to float up.
  - `pace` is nil, or a speed limit that an earlier ability gives to ordinary movement.
  - `mode` names the kind of movement for presentation, such as `:run`. It is `:walk` when no
    ability sets it.
  - `cue` is nil, or a short transition to show, as `{name, seconds}` with at most 60 seconds.
  - `carried` is true when something carries the creature in this step, such as a rope or a balloon.
    Abilities that climb then measure their reach from where it brings the creature. Set it in every
    step. The next one reads it as `turn.creature.carried`.

  In `settle/1` only `velocity`, `mode` and `cue` count. `mode` starts there as `move/1` left it.
  """
  alias Wyram.Character.{Body, Immersion, Plain}

  defstruct velocity: {0.0, 0.0, 0.0},
            gravity: 0.0,
            pace: nil,
            mode: nil,
            cue: nil,
            carried: false

  @type vector :: {number(), number(), number()}
  @type t :: %__MODULE__{
          velocity: vector(),
          gravity: number(),
          pace: number() | nil,
          mode: atom(),
          cue: {atom(), number()} | nil,
          carried: boolean()
        }

  # Positions closer than this count as the same.
  @touching 1.0e-9

  @doc false
  def valid?(
        %__MODULE__{
          velocity: velocity,
          gravity: gravity,
          pace: pace,
          mode: mode,
          cue: cue,
          carried: carried
        } = motion
      )
      when map_size(motion) == 7 and is_boolean(carried) do
    Plain.vector?(velocity) and Plain.number?(gravity) and
      (pace == nil or Plain.number?(pace, 0, 1.0e6)) and (mode == nil or Plain.name?(mode)) and
      cue?(cue)
  end

  def valid?(_), do: false

  @doc false
  # What a creature does without any ability. A liquid slows it and carries its weight.
  def start(%{velocity: {x, y, z} = velocity, body: body, contact: contact}, dt) do
    case contact do
      %{immersion: %Immersion{} = immersion} ->
        kept = Immersion.kept(immersion, dt)

        %__MODULE__{
          velocity: {x * kept, y * kept, z * kept},
          gravity: body.gravity * (1 - Immersion.lift(immersion, body))
        }

      _ ->
        %__MODULE__{velocity: velocity, gravity: body.gravity}
    end
  end

  @doc false
  # The new velocity and the displacement of one step, within the limits of the body.
  def integrate(%__MODULE__{} = motion, %Body{} = body, dt) do
    {x, start, z} = limit(motion.velocity, body)
    y = clamp(start - motion.gravity * dt, body)
    {{x, y, z}, {x * dt, (start + y) * 0.5 * dt, z * dt}}
  end

  @doc false
  # The velocity and displacement that lead to another `place` than the one a step reached, within
  # the limits of the body. `velocity` and `by` are those of that step and `contact` what it met. On
  # a side that stopped the creature and isn't corrected they stay as they are. The new sweep then
  # finds out whether it still hits that side, and how hard.
  def redirect({vx, fall, vz}, {_, by, _}, {x, y, z}, {to_x, to_y, to_z}, contact, body, dt) do
    {hit_x, hit_y, hit_z} = contact.blocked
    {at_x, at_y, at_z} = contact.position
    vx = if kept?(hit_x, at_x, to_x), do: vx, else: (to_x - x) / dt
    vz = if kept?(hit_z, at_z, to_z), do: vz, else: (to_z - z) / dt
    {vx, up, vz} = limit({vx, (to_y - y) / dt, vz}, body)

    {vy, dy} =
      cond do
        kept?(hit_y, at_y, to_y) -> {fall, by}
        # A creature that stands stays pressed to the ground, unless the new place lifts it.
        contact.grounded and to_y < at_y -> {fall, min(by, up * dt)}
        true -> {clamp(fall + up - by / dt, body), up * dt}
      end

    {{vx, vy, vz}, {vx * dt, dy, vz * dt}}
  end

  defp kept?(hit, at, to), do: hit and abs(to - at) <= @touching

  @doc false
  def limit({x, y, z}, body) do
    speed = :math.sqrt(x * x + z * z)
    scale = if speed > body.max_speed, do: body.max_speed / speed, else: 1.0
    {x * scale, clamp(y, body), z * scale}
  end

  defp clamp(y, body), do: y |> max(-body.max_fall_speed) |> min(body.max_speed) |> Kernel./(1)

  defp cue?(nil), do: true
  defp cue?({name, seconds}), do: Plain.name?(name) and Plain.number?(seconds, 0, 60)
  defp cue?(_), do: false
end
