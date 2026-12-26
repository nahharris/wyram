defmodule TestPlayground.Dummy do
  @moduledoc """
  Stands where it was put and shows the last hit it took. Pushes move it, and it goes back.

  `wait` is how long it stays where a push left it, in seconds, and `speed` how fast it goes back,
  in blocks per second.

  It shows `:hit` with the `part`, `kind`, `harm` and `speed` of the last hit, the `push` as the speed
  it gave to this body, and the `count` of all hits.
  """
  use Wyram.Ability,
    settings: [wait: {1.5, {:number, 0.0, 60.0}}, speed: {3.0, {:number, 0.1, 20.0}}],
    # `rest` is how long ago the last hit was.
    state: %{count: 0, rest: 0.0}

  alias Wyram.Ability.Vector

  # The part of its speed that a pushed dummy keeps on the ground in each step.
  @kept 0.88

  @impl true
  def move(%{creature: %{grounded: false}} = turn), do: turn

  def move(%{state: %{rest: rest}, settings: %{wait: wait}} = turn) when rest < wait do
    {x, y, z} = turn.motion.velocity
    Turn.move(turn, velocity: {x * @kept, y, z * @kept})
  end

  def move(%{creature: %{position: {x, _, z}, start: {home_x, _, home_z}}} = turn) do
    {_, y, _} = turn.motion.velocity
    {dx, dz} = {home_x - x, home_z - z}
    far = :math.sqrt(dx * dx + dz * dz)
    # The last step ends exactly at its place.
    pace = if far > 0, do: min(turn.settings.speed, far / turn.dt) / far, else: 0.0
    Turn.move(turn, velocity: {dx * pace, y, dz * pace})
  end

  @impl true
  def settle(%{hits: []} = turn),
    do: %{turn | state: %{turn.state | rest: min(turn.state.rest + turn.dt, 60.0)}}

  def settle(%{hits: hits, state: state} = turn) do
    hit = List.last(hits)
    count = state.count + length(hits)

    %{turn | state: %{count: count, rest: 0.0}}
    |> Turn.pose(:struck, seconds: 0.3)
    |> Turn.show(:hit,
      part: hit.part,
      kind: hit.kind,
      harm: hit.harm,
      speed: hit.speed,
      push: Vector.size(hit.push) / turn.creature.body.weight,
      count: count
    )
  end
end
