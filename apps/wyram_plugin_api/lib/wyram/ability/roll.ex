defmodule Wyram.Ability.Roll do
  @moduledoc """
  A roll on the ground in one of four directions, once per press.

  It covers `distance` blocks in `duration` seconds. `cooldown` is the time from one start to the
  next, in seconds. Walls and ledges end it early, and so do jumping, crawling and climbing. List it
  before abilities that ask for a posture.
  """
  use Wyram.Ability,
    settings: [
      distance: {3.0, {:number, 0.01, 8.0}},
      duration: {0.35, {:number, 0.1, 3.0}},
      cooldown: {0.8, {:number, 0.01, 100.0}}
    ],
    state: %{held: false, cooldown: 0.0, direction: nil}

  alias Wyram.Ability.Ledge

  @impl true
  def check(%{cooldown: cooldown, duration: duration}) when cooldown < duration,
    do: {:error, "cooldown must be at least duration (#{duration}), got #{cooldown}"}

  def check(_), do: :ok

  @impl true
  def update(%{state: state, input: input} = turn) do
    pressed = input.rolling and not state.held
    turn = %{turn | state: %{state | held: input.rolling, cooldown: cooldown(turn)}}

    cond do
      not turn.creature.grounded or interrupted?(input) -> Turn.stop(turn)
      Turn.acting?(turn) -> Turn.posture(turn, :prone)
      pressed and ready?(turn) -> enter(turn)
      true -> turn
    end
  end

  defp cooldown(turn), do: max(0.0, turn.state.cooldown - turn.dt)

  defp interrupted?(input),
    do: input.cancel_actions or input.jump or input.crawling or input.climbing

  # A jump that already winds up goes first.
  defp ready?(%{action: action, state: state, creature: creature}),
    do: action == nil and state.cooldown <= 0 and creature.transition != :jump_start

  defp enter(%{input: %{yaw: yaw}, settings: settings, creature: creature} = turn) do
    {forward, right, name} = local_direction(turn.input)
    dx = :math.sin(yaw) * forward + :math.cos(yaw) * right
    dz = -:math.cos(yaw) * forward + :math.sin(yaw) * right
    {x, y, z} = creature.position

    %{turn | state: %{turn.state | cooldown: settings.cooldown, direction: {dx, dz}}}
    |> Turn.start(:roll,
      duration: settings.duration,
      target: {x + dx * settings.distance, y, z + dz * settings.distance},
      local_direction: name
    )
    |> Turn.posture(:prone)
  end

  defp local_direction(%{forward: forward, right: right}) when forward == 0 and right == 0,
    do: {1.0, 0.0, :forward}

  defp local_direction(%{forward: forward, right: right}) when abs(forward) >= abs(right),
    do: if(forward < 0, do: {-1.0, 0.0, :back}, else: {1.0, 0.0, :forward})

  defp local_direction(%{right: right}),
    do: if(right < 0, do: {0.0, -1.0, :left}, else: {0.0, 1.0, :right})

  @impl true
  def move(%{settings: settings, motion: %{velocity: {_, y, _}}} = turn) do
    if Turn.acting?(turn) do
      # The last step is shorter, so that the distance is exact.
      part = min(1.0, max(0.0, settings.duration - turn.action.elapsed) / turn.dt)
      speed = settings.distance / settings.duration * part
      {dx, dz} = turn.state.direction
      Turn.move(turn, velocity: {dx * speed, y, dz * speed}, mode: :roll)
    else
      turn
    end
  end

  @impl true
  def arrival_queries(turn), do: if(Turn.acting?(turn), do: Ledge.queries(turn), else: %{})

  @impl true
  def arrive(turn), do: if(Ledge.safe?(turn), do: turn, else: Turn.stay(turn))

  @impl true
  def settle(%{contact: %{blocked: {hit_x, _, hit_z}} = contact, settings: settings} = turn) do
    if Turn.acting?(turn) and
         (hit_x or hit_z or not contact.grounded or Ledge.held?(turn) or
            turn.action.elapsed >= settings.duration - 1.0e-9) do
      {_, y, _} = turn.motion.velocity
      turn |> Turn.move(velocity: {0.0, y, 0.0}) |> Turn.stop()
    else
      turn
    end
  end
end
