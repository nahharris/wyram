defmodule Wyram.Ability.Crawl do
  @moduledoc """
  Moving flat on the ground at `speed`, in blocks per second, without falling off ledges.

  The creature stays down after the input ends until there is room to rise. List it before
  `Wyram.Ability.Walk`, which does the walking, and before `Wyram.Ability.Sneak`, so that crawling
  wins when the input asks for both.
  """
  use Wyram.Ability,
    before: [Wyram.Ability.Sneak, Wyram.Ability.Walk],
    settings: [speed: {0.65, {:number, 0.01, 100.0}}]

  alias Wyram.Ability.Ledge

  @impl true
  def update(turn), do: if(turn.input.crawling, do: Turn.posture(turn, :prone), else: turn)

  @impl true
  def move(%{creature: %{posture: :prone}} = turn),
    do: Turn.move(turn, pace: turn.settings.speed, mode: :crawl)

  def move(turn), do: turn

  @impl true
  def arrival_queries(%{creature: %{posture: :prone}} = turn), do: Ledge.queries(turn)
  def arrival_queries(_), do: %{}

  @impl true
  def arrive(turn), do: if(Ledge.safe?(turn), do: turn, else: Turn.stay(turn))
end
