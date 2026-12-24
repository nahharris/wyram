defmodule Wyram.Ability.Scramble do
  @moduledoc """
  A few quick kicks up a wall, to an edge that a jump doesn't reach.

  In the air, a creature that moves toward a wall with jump held kicks its way up when its jump gets
  slow. It doesn't when the jump brings its hands to an edge anyway. It has `duration` seconds of kicks
  until it stands on the ground again, or a liquid carries it.

  ## How high

  The kicks end when the hands are at an edge, or `reach` blocks above the ground the jump started from.
  The hands are `arms` above the feet, as a part of the standing height. The feet never get higher than
  `reach`, whatever the timing, so two facing walls are no way up. Feet find no hold while a liquid
  carries the creature. After a leap out of it, the surface takes the place of the ground.

  This ability only goes up, and lets go of the creature at the edge. `Wyram.Ability.Hang` grabs it from
  there, as it does after any jump. Give both the same `reach` and `arms`. An ability of your own can
  do that as well. `Wyram.Ability.Edge` has what the two share.

  ## Grip

  The kicks push up with `push` blocks per second squared against gravity, up to `speed` blocks per
  second. A slippery wall leaves only the part of both that `Wyram.Character.Touch.grip/1` says. So
  the scramble gets shorter, and where the push is weaker than gravity the creature slides down while
  it kicks. The feet slip off when it falls faster than `catch_speed`.

  ## Pose

  It asks for `:scramble`, and the body faces the wall.
  """
  use Wyram.Ability,
    settings: [
      reach: {4, {:number, 0.5, 8}},
      arms: {1.05, {:number, 0.5, 2.0}},
      speed: {5.0, {:number, 0.01, 100.0}},
      duration: {0.3, {:number, 0.02, 5.0}},
      push: {100.0, {:number, 0.01, 1000.0}},
      catch_speed: {6.0, {:number, 0.0, 100.0}}
    ],
    # `ground` is the height that the reach is measured from, `left` how many seconds of kicks are left
    # and `grip` that of the wall. `afloat` says whether a liquid carries the creature.
    state: %{ground: nil, left: 0.0, edge: nil, grip: 0.0, afloat: false}

  alias Wyram.Ability.Edge
  alias Wyram.Character.Touch

  # Leaning on the wall keeps the feet on it.
  @lean 1.0
  # Less time than this is only a rounding error.
  @moment 1.0e-9

  @impl true
  def queries(turn) do
    turn = around(turn)
    if into = wanted(turn), do: Edge.lean(turn, into, arms(turn) + ahead(turn)), else: %{}
  end

  # The feet find no hold while a liquid carries the creature. It gets its kicks back there.
  defp around(%{creature: creature, state: state, settings: settings} = turn) do
    afloat = Edge.afloat?(turn, state.afloat)
    ground = Edge.ground(turn, state.ground, settings.reach, afloat)
    left = if creature.grounded or afloat, do: settings.duration, else: state.left
    %{turn | state: %{state | ground: ground, left: left, afloat: afloat}}
  end

  # The direction of the wall that the creature wants up.
  defp wanted(%{input: %{jump_held: true} = input, state: %{left: left}} = turn)
       when left > @moment do
    if not (input.sneaking or input.crawling or input.cancel_actions) and ready?(turn),
      do: Edge.toward(input)
  end

  defp wanted(_), do: nil

  defp ready?(%{
         creature: %{grounded: grounded, unavailable: unavailable},
         state: %{afloat: afloat}
       })
       when grounded or unavailable or afloat,
       do: false

  defp ready?(%{creature: %{velocity: {_, up, _}, body: body}, settings: settings} = turn) do
    slow = up <= settings.speed and up >= -settings.catch_speed
    body.gravity > 0 and (Turn.acting?(turn) or (turn.action == nil and slow))
  end

  defp arms(%{creature: creature, settings: settings}),
    do: settings.arms * elem(creature.body.postures.stand, 0)

  # How much higher the hands get: in this step while it kicks, and before that on their own.
  defp ahead(%{creature: %{velocity: {_, up, _}, body: body}, settings: settings, dt: dt} = turn) do
    if Turn.acting?(turn),
      do: settings.speed * dt,
      else: max(up, 0.0) * max(up, 0.0) / (2 * body.gravity)
  end

  @impl true
  def update(turn) do
    turn = around(turn)

    with into when into != nil <- wanted(turn),
         {edge, touch} <- Edge.leaned(turn, into),
         grip = Touch.grip(touch),
         turn = %{turn | state: %{turn.state | edge: edge, grip: grip}},
         true <- kicks?(turn) do
      if Turn.acting?(turn), do: turn, else: Turn.start(turn, :scramble)
    else
      _ -> Turn.stop(turn)
    end
  end

  defp kicks?(%{state: state, settings: settings, creature: creature} = turn) do
    {{_, y, _}, {_, up, _}} = {creature.position, creature.velocity}

    y + arms(turn) < state.ground + settings.reach and
      (Turn.acting?(turn) or (state.edge.top == nil and up <= settings.speed * state.grip))
  end

  @impl true
  def move(%{state: state} = turn) do
    if Turn.acting?(turn) do
      {x, up, z} = turn.creature.velocity
      {_, side} = Edge.split(state.edge, {x, 0.0, z})
      brake = turn.settings.push * state.grip * turn.dt
      {x, _, z} = Edge.place(state.edge, {@lean, side - clamp(side, brake)}, 0.0)

      Turn.move(put_in(turn.state.left, state.left - turn.dt),
        velocity: {x, min(kick(up, turn), highest(turn)), z},
        gravity: 0.0,
        mode: :scramble
      )
    else
      turn
    end
  end

  defp clamp(value, most), do: value |> max(-most) |> min(most)

  defp kick(up, %{state: %{grip: grip}, settings: settings, dt: dt} = turn) do
    gravity = turn.creature.body.gravity
    speed = settings.speed * grip

    if up > speed,
      do: max(speed, up - gravity * dt),
      else: min(speed, up + (settings.push * grip - gravity) * dt)
  end

  # The speed at which the feet get no higher than the reach after this step.
  defp highest(%{state: state, settings: settings, creature: creature, dt: dt}) do
    {_, y, _} = creature.position
    gravity = creature.body.gravity
    rest = max(state.ground + settings.reach - y, 0.0)
    gravity * (:math.sqrt(dt * dt + 2 * rest / gravity) - dt)
  end

  @impl true
  def settle(%{contact: contact, state: %{edge: edge}} = turn) do
    {_, y, _} = contact.position
    {_, hit, _} = contact.blocked

    if Turn.acting?(turn) do
      turn = turn |> Turn.pose(:scramble) |> Turn.face(Edge.yaw(edge))
      there = edge.top != nil and y + arms(turn) >= edge.top
      if hit or there, do: Turn.stop(turn), else: turn
    else
      turn
    end
  end
end
