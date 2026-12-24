defmodule Wyram.Ability.Climb do
  @moduledoc """
  Going up to an edge that a jump doesn't reach, and over it.

  Hold jump and a direction after jumping next to a wall. The climb goes to the lowest edge with
  room to stand, 2 blocks above the ground the jump started from up to `height`. The input's
  `climbing` does the same from the ground, starting at 1 block, without a jump. `speed` is in
  blocks per second, and `landing_duration` is how long the landing on top shows, in seconds.

  The climb ends when the input ends, when something is in the way or when the edge is gone. The
  next one needs a new press.
  """
  use Wyram.Ability,
    settings: [
      height: {3, {:integer, 1, 3}},
      speed: {6.0, {:number, 0.01, 100.0}},
      landing_duration: {0.08, {:number, 0.01, 0.25}}
    ],
    # `ground` is where the creature stood last, `origin` where its jump started. `held` is true
    # from a climb until the input ends.
    state: %{ground: nil, origin: nil, held: false}

  # How close the wall of a jumping creature has to be, and how far an edge above the feet can be.
  @near 0.12
  @above 8.0
  # Pressing down while crossing notices the ground on top.
  @press 0.2
  @same 1.0e-8

  @impl true
  def queries(turn) do
    if Turn.acting?(turn),
      do: %{edge: Query.support(turn, from: turn.action.target, posture: :stand)},
      else: turn |> places() |> look(turn)
  end

  defp look([], _turn), do: %{}

  # One question up answers for all heights, so that every place fits into one step.
  defp look(places, turn) do
    {_, y, _} = turn.creature.position
    {_, {_, top, _}, _} = List.last(places)
    {dx, dz} = direction(turn.input)

    asked = %{
      wall: Query.sweep(turn, {dx * @near, 0.0, dz * @near}, posture: :stand),
      up: Query.sweep(turn, {0.0, top - y, 0.0}, posture: :stand)
    }

    for {rise, target, above} <- places, reduce: asked do
      asked ->
        asked
        |> Map.put(
          {:across, rise},
          Query.sweep(turn, {dx, 0.0, dz}, from: above, posture: :stand)
        )
        |> Map.put({:edge, rise}, Query.support(turn, from: target, posture: :stand))
    end
  end

  # The edges to try from low to high: how high, where the creature would stand, and the place next
  # to it from which it crosses.
  defp places(%{state: %{held: false}, input: input, creature: creature} = turn) do
    if (input.forward != 0 or input.right != 0) and stands?(input) do
      {x, y, z} = creature.position
      {dx, dz} = direction(input)

      for {rise, goal} <- goals(turn, origin(turn)),
          goal - y <= @above,
          do: {rise, {x + dx, goal, z + dz}, {x, goal, z}}
    else
      []
    end
  end

  defp places(_), do: []

  defp goals(%{input: %{climbing: true}, creature: %{grounded: true} = creature} = turn, _) do
    {_, y, _} = creature.position
    for rise <- 1..turn.settings.height, do: {rise, y + rise}
  end

  defp goals(%{input: %{jump: true}, creature: %{grounded: false}} = turn, {_, y, _}),
    do: for(rise <- 2..turn.settings.height//1, do: {rise, Float.floor(y + @same) + rise})

  defp goals(_, _), do: []

  # `:takeoff` tells a jump from a fall.
  defp origin(%{creature: %{grounded: true}}), do: nil

  defp origin(%{creature: %{transition: :takeoff}, state: %{origin: nil, ground: ground}}),
    do: ground

  defp origin(%{state: %{origin: origin}}), do: origin

  defp stands?(input), do: not input.sneaking and not input.crawling

  defp direction(%{yaw: yaw, forward: forward, right: right}) do
    x = :math.sin(yaw) * forward + :math.cos(yaw) * right
    z = -:math.cos(yaw) * forward + :math.sin(yaw) * right
    if abs(x) >= abs(z), do: {sign(x), 0.0}, else: {0.0, sign(z)}
  end

  defp sign(value), do: if(value < 0, do: -1.0, else: 1.0)

  @impl true
  def update(%{creature: creature, input: input, state: state} = turn) do
    holds = input.climbing or input.jump

    next =
      cond do
        Turn.acting?(turn) ->
          if holds and stands?(input) and edge?(turn.answers.edge),
            do: turn,
            else: Turn.stop(turn)

        turn.action == nil ->
          enter(turn)

        true ->
          turn
      end

    ground = if creature.grounded, do: creature.position, else: state.ground
    held = holds and (state.held or Turn.acting?(next))
    # The action of another ability, such as flying, is not part of the jump anymore.
    origin = if next.action == nil or Turn.acting?(next), do: origin(turn)
    %{next | state: %{ground: ground, origin: origin, held: held}}
  end

  defp enter(%{answers: %{wall: wall, up: up}} = turn) do
    {_, reach, _} = up.position
    near = turn.creature.grounded or touches?(wall)

    target =
      near &&
        Enum.find_value(places(turn), fn {rise, {_, goal, _} = target, _} ->
          if goal <= reach + @same and Contact.clear?(turn.answers[{:across, rise}]) and
               edge?(turn.answers[{:edge, rise}]),
             do: target
        end)

    if target, do: Turn.start(turn, :climb, phase: :rise, target: target), else: turn
  end

  defp enter(turn), do: turn

  defp touches?(%{blocked: {x, _, z}, unavailable: unavailable}), do: (x or z) and not unavailable

  # Ground below and nothing inside the body.
  defp edge?(contact), do: contact.blocked == {false, true, false} and not contact.unavailable

  @impl true
  def move(%{creature: creature} = turn) do
    if Turn.acting?(turn) do
      {x, y, z} = creature.position
      {goal_x, goal_y, goal_z} = turn.action.target
      phase = if abs(goal_y - y) < @same, do: :cross, else: :rise

      velocity =
        if phase == :rise,
          do: {0.0, toward(goal_y - y, turn), 0.0},
          else: {toward(goal_x - x, turn), -@press, toward(goal_z - z, turn)}

      Turn.move(%{turn | action: %{turn.action | phase: phase}},
        velocity: velocity,
        gravity: 0.0,
        mode: :climb,
        # What the creature showed before stays until the climb is over.
        cue: {creature.transition, creature.transition_time}
      )
    else
      turn
    end
  end

  defp toward(distance, %{settings: %{speed: speed}, dt: dt}),
    do: max(-speed, min(speed, distance / dt))

  @impl true
  def settle(%{contact: contact} = turn) do
    if Turn.acting?(turn) do
      turn =
        if contact.landed,
          do: Turn.move(turn, cue: {:landing, turn.settings.landing_duration}),
          else: turn

      if stopped?(turn.action, contact) or (contact.grounded and there?(turn)),
        do: Turn.stop(turn),
        else: turn
    else
      turn
    end
  end

  defp stopped?(%{phase: :rise}, %{blocked: {_, hit_y, _}}), do: hit_y
  defp stopped?(%{phase: :cross}, %{blocked: {hit_x, _, hit_z}}), do: hit_x or hit_z

  defp there?(%{contact: %{position: {x, y, z}}, action: %{target: {a, b, c}}}),
    do: abs(x - a) < @same and abs(y - b) < @same and abs(z - c) < @same
end
