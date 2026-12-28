defmodule Wyram.Ability.Block do
  @moduledoc """
  Holds a shield up while the key of its gadget slot is down. Put it into a `Wyram.Character.Gadget`.

  - `share` is the part of the harm and of the push that it stops, from 0 to 1.
  - `width` is how wide it covers, in degrees around the look, also up and down. A hit from outside of that
    lands whole, and so does one that says nothing about its way.
  - `raise` is how long it takes to come up, in seconds. It stops nothing before that, and goes down at once.
  - `pace` is how fast the creature walks behind it, in blocks per second. It counts on the ground only, as in
    `Wyram.Ability.Walk`.
  - A `heavy` hit on it is stopped like any other and knocks it open. Then it stays down for `opened` seconds,
    or longer if the hit says so with `opens`. With the key still held it comes up again after that. The time belongs
    to the creature, so taking the shield off and on again doesn't help; see `Wyram.Character.Turn.knock/2`.
  - `back` is the part that it stops while it hangs on the back, from 0 to 1. See below.
  - `run_speed` tells a run from a walk, as in `Wyram.Ability.Punch`.
  - `bash` has the shape of the strike with the shield for `:stand`, and what differs for other movements; see
    `Wyram.Ability.Blow`. Settings that you leave out keep their defaults.
  - A bash within `cooldown` seconds of the last one is weaker, down to `weakest` as a part of its strength.

  It works during any movement that leaves the arms free, so not while the creature rolls, hangs or climbs.
  Whoever holds something with both hands can't raise it, and has it on the back instead. There it stops `back` of
  what comes from behind the body, as wide as in front but never from ahead, during every movement and without
  a key. Nothing knocks it open. It waits for the end of a strike, and a strike has to
  wait until it is down; see `gesture` in `Wyram.Ability`.

  A press of `punching` behind the raised shield is a bash. It pushes hard, harms little and is never heavy. The
  shield stays up during it. A press while the shield comes up waits until it is there, and one in the step in which
  the key is let go still counts. A press that already gave a strike of the weapon never gives a bash too.

  It names the poses `:block`, `:block_run`, `:block_air`, `:block_slide`, `:block_crawl` and `:block_rope`, whose part
  says how far up it is, and `:block_open` when it is knocked open. A bash shows `:bash`, `:bash_run`, `:bash_air`, `:bash_slide`, `:bash_crawl`
  or `:bash_rope`. Each has a mirrored one with `_left` at the end, for
  a main hand on the left. The shield is on the other arm.
  """
  alias Wyram.Ability.{Blow, Vector}
  alias Wyram.Character.{Hit, Strike, Weapon}

  @bash %{
    stand: %{
      reach: 2.0,
      width: 0.45,
      arc: 0.0,
      aim: :look,
      kind: :blunt,
      harm: 0.05,
      push: 9.0,
      lift: 1.5
    },
    run: %{push: 13.0, lift: 2.5},
    air: %{push: 8.0, lift: 0.5},
    slide: %{aim: :low, push: 6.0, lift: 5.0},
    crawl: %{reach: 1.8, push: 6.0, lift: 0.5},
    rope: %{push: 11.0}
  }

  use Wyram.Ability,
    gesture: true,
    settings: [
      share: {0.75, {:number, 0.0, 1.0}},
      width: {120.0, {:number, 0.0, 360.0}},
      raise: {0.2, {:number, 0.02, 5.0}},
      pace: {2.0, {:number, 0.01, 100.0}},
      opened: {1.0, {:number, 0.0, 10.0}},
      run_speed: {7.0, {:number, 0.01, 100.0}},
      bash: {@bash, {:some, Map.keys(@bash), Blow.shape()}},
      back: {0.4, {:number, 0.0, 1.0}},
      cooldown: {0.7, {:number, 0.02, 10.0}},
      weakest: {0.2, {:number, 0.0, 1.0}}
    ],
    # `up` is for how long it has been coming up. `since` is how long ago the last bash was, `held` whether that key
    # was down in the last step, and `waits` a press that waits for the shield.
    state: %{up: 0.0, since: 60.0, held: false, waits: false},
    # A key that is down when the shield is put on has to come up first.
    drawn: %{held: true}

  @poses %{
    stand: {:block, :block_left},
    run: {:block_run, :block_run_left},
    air: {:block_air, :block_air_left},
    slide: {:block_slide, :block_slide_left},
    crawl: {:block_crawl, :block_crawl_left},
    rope: {:block_rope, :block_rope_left}
  }
  @bashes %{
    stand: {:bash, :bash_left},
    run: {:bash_run, :bash_run_left},
    air: {:bash_air, :bash_air_left},
    slide: {:bash_slide, :bash_slide_left},
    crawl: {:bash_crawl, :bash_crawl_left},
    rope: {:bash_rope, :bash_rope_left}
  }
  # How long a bash shows.
  @bashing 0.4
  # How long the arm takes to come back after it was knocked aside.
  @open 0.6
  # Less time than this is only a rounding error.
  @moment 1.0e-9

  @impl true
  def update(%{state: before, settings: settings, input: input} = turn) do
    both = both_hands?(turn)
    free = Blow.free?(turn, :weapon) and not both

    {up, down} =
      next(input.gadget and free, before.up, turn.creature.combat.down, turn.dt, settings.raise)

    since = min(before.since + turn.dt, 60.0)
    asked = before.waits or press?(turn)
    turn = %{turn | state: %{before | up: up, since: since, held: input.punching}}

    raised = up?(up, settings.raise)
    turn = turn |> guard(guards(both, raised)) |> show()
    # The shield can go down in the step of a press.
    ready = down == 0 and turn.knocked == 0
    answer(turn, asked, ready and (raised or (free and up?(before.up, settings.raise))))
  end

  # The weapon takes a press unless a gadget used the arms in the last step; see `Wyram.Ability.Blow.free?/2`.
  defp press?(%{state: state, input: input, creature: creature}),
    do: input.punching and not state.held and creature.combat.arms == :gadget

  defp answer(%{state: %{up: up} = state} = turn, asked, ready) do
    {bash, waits} = bash(asked, ready, up > 0)
    turn = %{turn | state: %{state | waits: waits}}
    if bash, do: strike(turn), else: turn
  end

  @impl true
  def move(%{state: %{up: up}} = turn) when up == 0, do: turn
  def move(turn), do: Blow.aim(turn)

  @doc false
  # For how long it has been coming up after this step, and how long it still stays down.
  # `verification/lean/Blocks.lean` proves this, `up?/2`, `left/2`, `covered?/2` and `behind/1`.
  def next(wants, up, down, dt, raise) do
    cond do
      down > dt -> {0.0, down - dt}
      wants -> {min(up + dt, raise), 0.0}
      true -> {0.0, 0.0}
    end
  end

  @doc false
  # Whether a press gives a bash in this step, and whether it goes on waiting. `ready` says that the shield is up, and
  # `rises` that it is up or on its way. `verification/lean/Blocks.lean` proves it.
  def bash(asked, ready, rises) do
    cond do
      not asked -> {false, false}
      ready -> {true, false}
      true -> {false, rises}
    end
  end

  @doc false
  # Where the shield stops hits now. It is never in two places. `verification/lean/Blocks.lean` proves it.
  def guards(both, raised) do
    cond do
      both -> :back
      raised -> :front
      true -> nil
    end
  end

  @doc false
  # On the back it covers nothing ahead of the body, however wide it is. The number is the cosine of the angle
  # to its edge, and 0 is right beside.
  def behind(least), do: max(least, 0.0)

  @doc false
  # For how long the hits so far knock it open, with one more. A covered heavy one does so for as long as it says or
  # as the shield says, whichever is longer, and no hit makes it shorter. `verification/lean/Blocks.lean` proves it.
  def knocked(longest, covered, heavy, opens, opened) do
    if covered and heavy, do: max(longest, max(opens, opened)), else: longest
  end

  @doc false
  def up?(up, raise), do: up >= raise - @moment

  @doc false
  # What is left of a hit.
  def left(covered, share), do: if(covered, do: 1.0 - share, else: 1.0)

  # A creature with a string or a grip for its other hand has none for a shield.
  defp both_hands?(%{creature: %{combat: %{weapon: weapon}}}), do: Weapon.both_hands?(weapon)

  defp guard(%{hits: []} = turn, _place), do: turn
  defp guard(turn, nil), do: turn

  defp guard(%{settings: settings, creature: creature} = turn, :back) do
    way = Vector.look((creature.combat.front || creature.yaw) + :math.pi(), 0.0)
    {turn, _covered} = stop(turn, way, behind(edge(settings)), settings.back)
    turn
  end

  defp guard(%{settings: settings, input: input} = turn, :front) do
    {turn, covered} =
      stop(turn, Vector.look(input.yaw, input.pitch), edge(settings), settings.share)

    knocked =
      turn.hits
      |> Enum.zip(covered)
      |> Enum.reduce(-1.0, fn {hit, covered}, longest ->
        knocked(longest, covered, hit.heavy, hit.opens, settings.opened)
      end)

    if knocked < 0, do: turn, else: knock_open(turn, knocked)
  end

  defp edge(settings), do: :math.cos(settings.width * :math.pi() / 360)

  # Lowers what meets a shield that is held along `look`, and says which hits do.
  defp stop(%{hits: hits} = turn, look, least, share) do
    covered = Enum.map(hits, &covers?(look, &1.way, least))

    hits =
      Enum.zip_with(hits, covered, fn hit, covered ->
        left = left(covered, share)
        Hit.lower(hit, harm: left, push: left)
      end)

    {%{turn | hits: hits}, covered}
  end

  @doc false
  # Whether something that comes along `way` meets a shield held towards `look`. `least` is the cosine of the
  # angle to its edge.
  def covers?(_look, nil, _least), do: false
  def covers?(look, way, least), do: covered?(-Vector.dot(look, way), least)

  @doc false
  def covered?(ahead, least), do: ahead >= least

  defp knock_open(turn, seconds) do
    {right, left} = {:block_open, :block_open_left}

    %{turn | state: %{turn.state | up: 0.0}}
    |> Turn.knock(seconds)
    |> Turn.pose(side(turn, right, left), seconds: @open)
  end

  defp strike(%{state: state, settings: settings} = turn) do
    movement = Blow.moving(turn, nil)
    {right, left} = @bashes[movement]

    shape =
      Enum.reduce([@bash, settings.bash], %{}, fn bash, shape ->
        shape |> Map.merge(Map.get(bash, :stand, %{})) |> Map.merge(Map.get(bash, movement, %{}))
      end)

    %{turn | state: %{state | since: 0.0}}
    |> Blow.shaped(
      shape,
      Strike.strength(state.since, settings.cooldown, settings.weakest),
      false
    )
    |> Turn.pose(side(turn, right, left), seconds: @bashing)
  end

  defp show(%{state: %{up: up}} = turn) when up == 0, do: turn
  # The pose of a bash plays to its end.
  defp show(%{state: %{since: since}} = turn) when since < @bashing - @moment, do: turn

  defp show(%{state: %{up: up}, settings: settings} = turn) do
    {right, left} = @poses[Blow.moving(turn, nil)]
    Turn.pose(turn, side(turn, right, left), part: min(up / settings.raise, 1.0))
  end

  defp side(turn, right, left), do: if(Blow.main(turn) == :left, do: left, else: right)
end
