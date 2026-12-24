defmodule Wyram.Character.Motion do
  @moduledoc """
  What abilities propose for one step. The engine turns it into a position.

  - `velocity` starts as the creature's own velocity, in blocks per second.
  - `gravity` starts as the body's gravity. Set 0.0 to follow `velocity` exactly, or a negative
    value to float up.
  - `pace` is nil, or a speed limit that an earlier ability gives to ordinary movement.
  - `mode` names the kind of movement for presentation, such as `:run`. It is `:walk` when no
    ability sets it.
  - `cue` is nil, or a short transition to show, as `{name, seconds}`.
  """
  alias Wyram.Character.{Action, Body}

  defstruct velocity: {0.0, 0.0, 0.0}, gravity: 0.0, pace: nil, mode: nil, cue: nil

  @type vector :: {number(), number(), number()}
  @type t :: %__MODULE__{
          velocity: vector(),
          gravity: number(),
          pace: number() | nil,
          mode: atom(),
          cue: {atom(), number()} | nil
        }

  @doc false
  def valid?(%__MODULE__{velocity: {x, y, z}} = motion) do
    Enum.all?([x, y, z, motion.gravity, motion.pace || 0.0], &bounded?/1) and
      (motion.pace || 0.0) >= 0 and (motion.mode == nil or Action.name?(motion.mode)) and
      cue?(motion.cue)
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
  def limit({x, y, z}, body) do
    speed = :math.sqrt(x * x + z * z)
    scale = if speed > body.max_speed, do: body.max_speed / speed, else: 1.0
    {x * scale, clamp(y, body), z * scale}
  end

  defp clamp(y, body), do: y |> max(-body.max_fall_speed) |> min(body.max_speed) |> Kernel./(1)

  defp bounded?(value), do: is_number(value) and abs(value) <= 1.0e6

  defp cue?(nil), do: true
  defp cue?({name, seconds}), do: Action.name?(name) and is_number(seconds) and seconds >= 0
  defp cue?(_), do: false
end
