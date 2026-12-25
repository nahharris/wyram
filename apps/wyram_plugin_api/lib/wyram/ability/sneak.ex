defmodule Wyram.Ability.Sneak do
  @moduledoc """
  Moving crouched at `speed`, in blocks per second, without falling off ledges.

  The creature stays crouched after the input ends until there is room to stand. List it before
  `Wyram.Ability.Walk`, which does the walking, and after `Wyram.Ability.Crawl`.
  """
  use Wyram.Ability,
    before: [Wyram.Ability.Walk],
    settings: [speed: {2.0, {:number, 0.01, 100.0}}]

  alias Wyram.Ability.Ledge

  @impl true
  def update(turn), do: if(turn.input.sneaking, do: Turn.posture(turn, :crouch), else: turn)

  @impl true
  def move(%{creature: %{posture: :crouch}} = turn),
    do: Turn.move(turn, pace: turn.settings.speed, mode: :sneak)

  def move(turn), do: turn

  @impl true
  def arrival_queries(%{creature: %{posture: :crouch}} = turn), do: Ledge.queries(turn)
  def arrival_queries(_), do: %{}

  @impl true
  def arrive(turn), do: if(Ledge.safe?(turn), do: turn, else: Turn.stay(turn))
end
