defmodule Wyram.Ability.Block do
  @moduledoc """
  Holds a shield up while the key of its gadget slot is down. Put it into a `Wyram.Character.Gadget`.

  - `share` is the part of the harm and of the push that it stops, from 0 to 1.
  - `width` is how wide it covers, in degrees around the look, also up and down. A hit from outside of that
    lands whole, and so does one that says nothing about its way.
  - `raise` is how long it takes to come up, in seconds. It stops nothing before that, and goes down at once.
  - `pace` is how fast the creature walks behind it, in blocks per second. It counts on the ground only, as in
    `Wyram.Ability.Walk`.
  - A `heavy` hit on it is stopped like any other and knocks it open. Then it stays down for `opened` seconds.
    With the key still held it comes up again after that.
  - `run_speed` tells a run from a walk, as in `Wyram.Ability.Punch`.

  It works during any movement that leaves the arms free, so not while the creature rolls, hangs or climbs.
  Whoever holds something with both hands can't raise it. It waits for the end of a strike, and a strike has to
  wait until it is down; see `gesture` in `Wyram.Ability`.

  It names the poses `:block`, `:block_run`, `:block_air`, `:block_slide`, `:block_crawl` and `:block_rope`, whose part
  says how far up it is, and `:block_open` when it is knocked open. Each has a mirrored one with `_left` at the end, for
  a main hand on the left. The shield is on the other arm.
  """
  alias Wyram.Ability.{Blow, Vector}
  alias Wyram.Character.{Hit, Weapon}

  use Wyram.Ability,
    gesture: true,
    settings: [
      share: {0.75, {:number, 0.0, 1.0}},
      width: {120.0, {:number, 0.0, 360.0}},
      raise: {0.2, {:number, 0.02, 5.0}},
      pace: {2.0, {:number, 0.01, 100.0}},
      opened: {1.0, {:number, 0.0, 10.0}},
      run_speed: {7.0, {:number, 0.01, 100.0}}
    ],
    # `up` is for how long it has been coming up, and `down` how long it still has to stay down.
    state: %{up: 0.0, down: 0.0}

  @poses %{
    stand: {:block, :block_left},
    run: {:block_run, :block_run_left},
    air: {:block_air, :block_air_left},
    slide: {:block_slide, :block_slide_left},
    prone: {:block_crawl, :block_crawl_left},
    rope: {:block_rope, :block_rope_left}
  }
  # How long the arm takes to come back after it was knocked aside.
  @open 0.6
  # Less time than this is only a rounding error.
  @moment 1.0e-9

  @impl true
  def update(%{state: state, settings: settings, input: input} = turn) do
    wants = input.gadget and Blow.free?(turn, :weapon) and not both_hands?(turn)
    {up, down} = next(wants, state.up, state.down, turn.dt, settings.raise)
    turn = %{turn | state: %{up: up, down: down}}
    if up?(up, settings.raise), do: stop(turn), else: show(turn)
  end

  @impl true
  def move(%{state: %{up: up}} = turn) when up == 0, do: turn
  def move(turn), do: Blow.aim(turn)

  @doc false
  # For how long it has been coming up after this step, and how long it still stays down.
  # `verification/lean/Blocks.lean` proves this, `up?/2`, `left/2` and `covered?/2`.
  def next(wants, up, down, dt, raise) do
    cond do
      down > dt -> {0.0, down - dt}
      wants -> {min(up + dt, raise), 0.0}
      true -> {0.0, 0.0}
    end
  end

  @doc false
  def up?(up, raise), do: up >= raise - @moment

  @doc false
  # What is left of a hit.
  def left(covered, share), do: if(covered, do: 1.0 - share, else: 1.0)

  # A creature with a string or a grip for its other hand has none for a shield.
  defp both_hands?(%{creature: %{combat: %{weapon: weapon}}}), do: Weapon.both_hands?(weapon)

  defp stop(%{hits: []} = turn), do: show(turn)

  defp stop(%{hits: hits, settings: settings, input: input} = turn) do
    look = Vector.look(input.yaw, input.pitch)
    least = :math.cos(settings.width * :math.pi() / 360)
    covered = Enum.map(hits, &covers?(look, &1.way, least))

    hits =
      Enum.zip_with(hits, covered, fn hit, covered ->
        left = left(covered, settings.share)
        Hit.lower(hit, harm: left, push: left)
      end)

    turn = %{turn | hits: hits}

    if Enum.any?(Enum.zip(hits, covered), fn {hit, covered} -> covered and hit.heavy end),
      do: knock_open(turn),
      else: show(turn)
  end

  @doc false
  # Whether something that comes along `way` meets a shield held towards `look`. `least` is the cosine of the
  # angle to its edge.
  def covers?(_look, nil, _least), do: false
  def covers?(look, way, least), do: covered?(-Vector.dot(look, way), least)

  @doc false
  def covered?(ahead, least), do: ahead >= least

  defp knock_open(turn) do
    {right, left} = {:block_open, :block_open_left}

    %{turn | state: %{up: 0.0, down: turn.settings.opened}}
    |> Turn.pose(side(turn, right, left), seconds: @open)
  end

  defp show(%{state: %{up: up}} = turn) when up == 0, do: turn

  defp show(%{state: %{up: up}, settings: settings} = turn) do
    {right, left} = @poses[moving(turn)]
    Turn.pose(turn, side(turn, right, left), part: min(up / settings.raise, 1.0))
  end

  # A body that lies down needs another pose, on the ground and in water.
  defp moving(%{creature: %{posture: :prone}}), do: :prone
  defp moving(turn), do: Blow.moving(turn, nil)

  defp side(turn, right, left), do: if(Blow.main(turn) == :left, do: left, else: right)
end
