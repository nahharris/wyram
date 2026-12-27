defmodule TestPlayground.Archer do
  @moduledoc """
  Draws and shoots at the nearest player it sees, by pressing the same keys as a player would. So its
  weapon needs `Wyram.Ability.Draw` in its style.

  `sight` is how far it looks, in blocks. It turns to whoever is there by at most `turn` radians in a second,
  and holds each draw for `draw` seconds. After a shot it waits for `rest`. `speed` and `gravity` are those
  of its shots, so that it aims high enough. It aims where the player is and not ahead of them, so whoever
  keeps moving to the side is missed.

  It drops the draw when a block comes between them, and rests once the player is gone.
  """
  use Wyram.Ability,
    settings: [
      sight: {20.0, {:number, 1.0, 24.0}},
      turn: {4.0, {:number, 0.1, 20.0}},
      draw: {1.1, {:number, 0.1, 10.0}},
      rest: {1.2, {:number, 0.0, 60.0}},
      speed: {55.0, {:number, 1.0, 100.0}},
      gravity: {14.0, {:number, 0.0, 100.0}}
    ],
    # `target` is the place it aims at, and `clear` says that nothing was in the way in the last step.
    state: %{target: nil, clear: false, drawn: 0.0, waits: 0.0}

  alias Wyram.Ability.Vector

  # How far a ray goes on one axis.
  @far 7.9
  # How exactly it has to look at the player before it draws, in radians.
  @near 0.05

  @impl true
  def decide(%{state: state} = turn) do
    target = target(turn)
    {input, ready} = look(turn, target)
    ready = ready and state.clear and state.waits == 0.0
    {act, drawn} = next(ready, state.drawn, turn.dt, turn.settings.draw)
    waits = if act == :shoot, do: turn.settings.rest, else: max(state.waits - turn.dt, 0.0)

    # Only a key that comes up shoots. Whoever lets go of all controls drops the draw instead.
    %{
      turn
      | input: %{input | kicking: act == :draw, cancel_actions: act == :drop and state.drawn > 0},
        state: %{target: target, clear: state.clear and target != nil, drawn: drawn, waits: waits}
    }
  end

  # Turns toward the place, and says whether it looks there.
  defp look(turn, nil), do: {turn.input, false}

  defp look(%{input: input, settings: settings} = turn, target) do
    {yaw, pitch} = aim(Vector.sub(target, eyes(turn)), settings)
    off = turned(yaw - input.yaw)
    most = settings.turn * turn.dt
    yaw = turned(input.yaw + max(-most, min(off, most)))
    {%{input | yaw: yaw, pitch: pitch}, abs(off) <= @near}
  end

  @doc false
  # What it does with the string in this step, and for how long it has drawn after that. It shoots only at a
  # player it sees after a whole draw. `verification/lean/Archers.lean` proves it.
  def next(ready, drawn, dt, seconds), do: step(seconds <= drawn, ready, drawn, dt)

  @doc false
  def step(true, true, _drawn, _dt), do: {:shoot, 0.0}
  def step(false, true, drawn, dt), do: {:draw, drawn + dt}
  def step(_full, false, _drawn, _dt), do: {:drop, 0.0}

  # A line can be longer than one ray, so it asks for a few in a row.
  @impl true
  def queries(%{state: %{target: nil}}), do: %{}

  def queries(%{state: %{target: target}} = turn) do
    from = eyes(turn)
    {x, y, z} = way = Vector.sub(target, from)
    count = max(ceil(Enum.max([abs(x), abs(y), abs(z)]) / @far), 1)
    part = Vector.scale(way, 1 / count)

    Map.new(0..(count - 1), fn at ->
      {at, Query.ray(turn, part, from: Vector.add(from, Vector.scale(part, at)))}
    end)
  end

  @impl true
  def update(%{state: %{target: nil}} = turn), do: turn

  def update(%{answers: answers} = turn) do
    clear = Enum.all?(answers, fn {_, ray} -> ray.touch == nil and not ray.unavailable end)
    put_in(turn.state.clear, clear)
  end

  defp target(%{creature: %{position: position}, settings: %{sight: sight}, others: others}) do
    seen =
      Enum.find(others, &(&1.played and Vector.size(Vector.sub(&1.position, position)) <= sight))

    if seen do
      {x, y, z} = seen.position
      {x, y + seen.height * 0.6, z}
    end
  end

  defp eyes(%{creature: %{position: {x, y, z}, eye_height: height}}), do: {x, y + height, z}

  # A shot falls on its way, so it aims above the place by as much.
  defp aim({x, y, z} = way, %{speed: speed, gravity: gravity}) do
    time = Vector.size(way) / speed
    {yaw, pitch} = Vector.facing({x, y + gravity * time * time / 2, z})
    {yaw, max(-1.5, min(pitch, 1.5))}
  end

  # The same angle between half a turn to the left and to the right.
  defp turned(angle), do: angle - 2 * :math.pi() * round(angle / (2 * :math.pi()))
end
