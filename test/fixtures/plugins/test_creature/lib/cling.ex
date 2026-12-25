defmodule TestCreature.Cling do
  @moduledoc """
  Holds on to a ceiling while jump is held, and crawls along it.

  `speed` is in blocks per second. `at_edge` says what happens where the ceiling ends: `:stop`
  holds on, `:let_go` drops.
  """
  use Wyram.Ability,
    settings: [
      speed: {2.0, {:number, 0.1, 10.0}},
      at_edge: {:stop, {:one_of, [:stop, :let_go]}}
    ],
    before: [Wyram.Ability.Jump, Wyram.Ability.Walk]

  alias Wyram.Ability.Vector

  @reach 0.1

  # Is there a ceiling right above?
  @impl true
  def queries(turn), do: %{ceiling: Query.sweep(turn, {0.0, @reach, 0.0})}

  # Hold on while there is one and jump is held. Otherwise let go.
  @impl true
  def update(turn) do
    cond do
      not turn.input.jump_held or not ceiling?(turn.answers.ceiling) -> Turn.stop(turn)
      Turn.acting?(turn) or turn.creature.grounded -> turn
      true -> Turn.start(turn, :cling)
    end
  end

  # Crawl where the player steers, without gravity. Press against the ceiling, and let the engine
  # stop the body there. Show the pose the creature has for this.
  @impl true
  def move(turn) do
    if Turn.acting?(turn) do
      {x, z} = direction(turn.input)
      speed = turn.settings.speed

      turn
      |> Turn.move(velocity: {x * speed, 1.0, z * speed}, gravity: 0.0, mode: :cling)
      |> Turn.pose(:cling)
    else
      turn
    end
  end

  # Does the ceiling go on where this step would end?
  @impl true
  def arrival_queries(turn) do
    if Turn.acting?(turn),
      do: %{ceiling: Query.sweep(turn, {0.0, @reach, 0.0}, from: turn.arrival.position)},
      else: %{}
  end

  @impl true
  def arrive(%{answers: %{ceiling: ceiling}} = turn) do
    if turn.settings.at_edge == :stop and not ceiling?(ceiling),
      do: Turn.stay(turn),
      else: turn
  end

  def arrive(turn), do: turn

  defp ceiling?(contact), do: elem(contact.blocked, 1) and not contact.unavailable

  defp direction(%{forward: forward, right: right, yaw: yaw}) do
    length = max(1.0, :math.sqrt(forward * forward + right * right))
    {x, z} = Vector.level(yaw, forward, right)
    {x / length, z / length}
  end
end
