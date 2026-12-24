defmodule Wyram.Character.Motion do
  @moduledoc """
  What abilities propose for one step. The engine turns it into a position.

  - `velocity` starts as the creature's own velocity, in blocks per second.
  - `gravity` starts as the body's gravity. Set 0.0 to follow `velocity` exactly, or a negative
    value to float up.
  - `pace` is nil, or a speed limit that an earlier ability gives to ordinary movement.
  - `mode` names the kind of movement for presentation, such as `:run`. It is `:walk` when no
    ability sets it.
  - `cue` is nil, or a short transition to show, as `{name, seconds}` with at most 60 seconds.

  In `settle/1` only `velocity`, `mode` and `cue` count. `mode` starts there as `move/1` left it.
  """
  alias Wyram.Character.{Body, Contact, Plain}

  defstruct velocity: {0.0, 0.0, 0.0}, gravity: 0.0, pace: nil, mode: nil, cue: nil

  @type vector :: {number(), number(), number()}
  @type t :: %__MODULE__{
          velocity: vector(),
          gravity: number(),
          pace: number() | nil,
          mode: atom(),
          cue: {atom(), number()} | nil
        }

  # Positions closer than this count as the same height.
  @touching 1.0e-9

  @doc false
  def valid?(
        %__MODULE__{velocity: velocity, gravity: gravity, pace: pace, mode: mode, cue: cue} =
          motion
      )
      when map_size(motion) == 6 do
    Plain.vector?(velocity) and Plain.number?(gravity) and
      (pace == nil or Plain.number?(pace, 0, 1.0e6)) and (mode == nil or Plain.name?(mode)) and
      cue?(cue)
  end

  def valid?(_), do: false

  @doc false
  # The new velocity and the displacement of one step, within the limits of the body.
  def integrate(%__MODULE__{} = motion, %Body{} = body, dt) do
    {x, start, z} = limit(motion.velocity, body)
    y = clamp(start - motion.gravity * dt, body)
    {{x, y, z}, {x * dt, (start + y) * 0.5 * dt, z * dt}}
  end

  @doc false
  # The velocity and displacement that lead to another `place` than the one a step reached, within
  # the limits of the body. `by` is the displacement of that step and `contact` what it met.
  def redirect({_, fall, _}, {_, by, _}, {x, y, z}, {to_x, to_y, to_z}, contact, body, dt) do
    {vx, vy, vz} = limit({(to_x - x) / dt, (to_y - y) / dt, (to_z - z) / dt}, body)

    # A creature that stands stays pressed to the ground, unless the new place lifts it.
    {vy, dy} =
      if pressed?(contact, to_y),
        do: {fall, min(by, vy * dt)},
        else: {clamp(fall + vy - by / dt, body), vy * dt}

    {{vx, vy, vz}, {vx * dt, dy, vz * dt}}
  end

  defp pressed?(%Contact{grounded: grounded, position: {_, y, _}}, to_y),
    do: grounded and to_y <= y + @touching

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
