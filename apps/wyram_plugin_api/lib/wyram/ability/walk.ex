defmodule Wyram.Ability.Walk do
  @moduledoc """
  Walking and running on the ground, and steering in the air.

  Speeds are in blocks per second and accelerations in blocks per second squared.
  `landing_duration` is how long the landing shows, in seconds. When an earlier ability sets the
  motion's `pace`, that replaces both speeds and also limits the speed kept from before.
  """
  use Wyram.Ability,
    settings: [
      walk_speed: {5.0, {:number, 0.01, 100.0}},
      run_speed: {9.0, {:number, 0.01, 100.0}},
      ground_acceleration: {40.0, {:number, 0.01, 100.0}},
      ground_deceleration: {55.0, {:number, 0.01, 100.0}},
      air_acceleration: {12.0, {:number, 0.01, 100.0}},
      landing_duration: {0.08, {:number, 0.01, 0.25}}
    ]

  @impl true
  def check(%{run_speed: run, walk_speed: walk}) when run < walk,
    do: {:error, "run_speed must be at least walk_speed (#{walk}), got #{run}"}

  def check(_), do: :ok

  @impl true
  def move(%{motion: motion, input: input, settings: settings} = turn) do
    own = if input.running, do: settings.run_speed, else: settings.walk_speed
    {_, y, _} = motion.velocity
    {x, z} = steer(turn, motion.pace || own)
    mode = motion.mode || if(input.running, do: :run, else: :walk)
    Turn.move(turn, velocity: {x, y, z}, mode: mode)
  end

  @impl true
  def settle(%{contact: %{landed: true}} = turn),
    do: Turn.move(turn, cue: {:landing, turn.settings.landing_duration})

  def settle(turn), do: turn

  defp steer(%{input: %{cancel_actions: true}}, _speed), do: {0.0, 0.0}

  defp steer(%{input: input, motion: motion} = turn, speed) do
    length = max(1.0, :math.sqrt(input.forward * input.forward + input.right * input.right))
    sin = :math.sin(input.yaw)
    cos = :math.cos(input.yaw)
    x = (sin * input.forward + cos * input.right) / length * speed
    z = (-cos * input.forward + sin * input.right) / length * speed

    {vx, _, vz} = motion.velocity
    dx = x - vx
    dz = z - vz
    rate = acceleration(turn, x * x + z * z < vx * vx + vz * vz)
    factor = min(1.0, rate * turn.dt / max(1.0e-9, :math.sqrt(dx * dx + dz * dz)))
    limit({vx + dx * factor, vz + dz * factor}, motion.pace)
  end

  defp acceleration(%{creature: %{grounded: false}, settings: settings}, _slowing),
    do: settings.air_acceleration

  defp acceleration(%{settings: settings}, true), do: settings.ground_deceleration
  defp acceleration(%{settings: settings}, false), do: settings.ground_acceleration

  defp limit(velocity, nil), do: velocity

  defp limit({x, z}, pace) do
    scale = min(1.0, pace / max(1.0e-9, :math.sqrt(x * x + z * z)))
    {x * scale, z * scale}
  end
end
