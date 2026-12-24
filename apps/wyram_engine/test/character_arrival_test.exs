defmodule Wyram.Engine.CharacterArrivalTest do
  use ExUnit.Case, async: true
  import ExUnit.CaptureLog
  alias Wyram.Ability.{Jump, Walk}
  alias Wyram.Character.{Body, Input, State, Step}
  alias Wyram.Engine.Native

  # The abilities below use only the public contract, as a plugin would.

  # Never leaves a ledge while crouched. It refuses only a step from ground to no ground, so it
  # falls when its ground disappears.
  defmodule Careful do
    use Wyram.Ability

    @impl true
    def update(turn), do: if(turn.input.sneaking, do: Turn.posture(turn, :crouch), else: turn)

    @impl true
    def arrival_queries(turn) do
      if careful?(turn),
        do: %{here: Query.support(turn), there: Query.support(turn, from: turn.arrival.position)},
        else: %{}
    end

    @impl true
    def arrive(turn) do
      if careful?(turn) and turn.answers.here.grounded and not turn.answers.there.grounded,
        do: Turn.stay(turn),
        else: turn
    end

    defp careful?(%{creature: creature}),
      do: creature.posture == :crouch and creature.grounded and elem(creature.velocity, 1) <= 0
  end

  # Refuses every place without ground as long as it stands, also when it has lost its own ground.
  defmodule Timid do
    use Wyram.Ability

    @impl true
    def arrival_queries(turn), do: %{floor: Query.support(turn, from: turn.arrival.position)}

    @impl true
    def arrive(%{creature: creature, answers: answers} = turn) do
      if creature.grounded and not answers.floor.grounded, do: Turn.stay(turn), else: turn
    end
  end

  # A rope that never gets longer than its length. A wall may already decide some axes, so the
  # correction only uses the others.
  defmodule Rope do
    use Wyram.Ability,
      settings: [
        x: {0.5, {:number, -100.0, 100.0}},
        y: {10.0, {:number, -100.0, 100.0}},
        z: {0.5, {:number, -100.0, 100.0}},
        length: {5.0, {:number, 0.1, 32.0}}
      ]

    @impl true
    def arrive(%{settings: rope, arrival: arrival} = turn) do
      anchor = [rope.x, rope.y, rope.z]
      offset = Enum.zip_with(Tuple.to_list(arrival.position), anchor, &(&1 - &2))
      parts = Enum.zip(offset, Tuple.to_list(arrival.blocked))
      fixed = for {part, true} <- parts, reduce: 0.0, do: (sum -> sum + part * part)
      free = for {part, false} <- parts, reduce: 0.0, do: (sum -> sum + part * part)

      cond do
        fixed + free <= rope.length * rope.length + 1.0e-9 ->
          turn

        fixed > rope.length * rope.length ->
          Turn.stay(turn)

        true ->
          scale = :math.sqrt((rope.length * rope.length - fixed) / free)
          place = Enum.zip_with(parts, anchor, &(shorten(&1, scale) + &2))
          Turn.redirect(turn, List.to_tuple(place))
      end
    end

    defp shorten({part, true}, _scale), do: part
    defp shorten({part, false}, scale), do: part * scale
  end

  # Always wants to be somewhere else.
  defmodule Restless do
    use Wyram.Ability,
      settings: [x: {50.0, {:number, -1.0e5, 1.0e5}}, once: {false, :boolean}],
      state: %{looks: 0}

    @impl true
    def update(turn), do: %{turn | state: %{looks: 0}}

    @impl true
    def arrive(%{state: %{looks: looks}, settings: settings} = turn) do
      send(self(), :looked)
      turn = %{turn | state: %{looks: looks + 1}}
      {_, y, z} = turn.creature.position

      if settings.once and looks > 0,
        do: turn,
        else: Turn.redirect(turn, {settings.x, y, z + looks * 0.01})
    end
  end

  defmodule Dash do
    use Wyram.Ability

    @impl true
    def update(turn),
      do:
        if(turn.input.rolling, do: turn |> Turn.start(:dash) |> Turn.posture(:crouch), else: turn)

    @impl true
    def move(turn), do: Turn.move(turn, velocity: {10.0, 0.0, 0.0})
  end

  # Slides to the right as an action, and fails while it looks at the arrival.
  defmodule Slip do
    use Wyram.Ability,
      settings: [fails_in: {:arrive, {:one_of, [:arrival_queries, :arrive]}}]

    @impl true
    def update(turn), do: turn |> Turn.start(:slip) |> Turn.posture(:crouch)

    @impl true
    def move(turn), do: Turn.move(turn, velocity: {5.0, 0.0, 0.0})

    @impl true
    def arrival_queries(turn),
      do: if(fails?(turn, :arrival_queries), do: raise("slipped"), else: %{})

    @impl true
    def arrive(turn), do: if(fails?(turn, :arrive), do: raise("slipped"), else: turn)

    defp fails?(turn, phase), do: turn.settings.fails_in == phase
  end

  # Holds on wherever the creature arrives.
  defmodule Grab do
    use Wyram.Ability

    @impl true
    def arrive(turn), do: Turn.start(turn, :hang)
  end

  # Pulls the creature aside once it moves along z.
  defmodule Pull do
    use Wyram.Ability

    @impl true
    def arrive(%{arrival: %{position: {x, y, z}}} = turn),
      do: if(z > 0.51, do: Turn.redirect(turn, {x + 0.2, y, 0.5}), else: turn)
  end

  # Moves right as an action, which it ends when it reaches x = 0.55.
  defmodule Approach do
    use Wyram.Ability

    @impl true
    def update(turn), do: if(turn.contact == nil, do: Turn.start(turn, :approach), else: turn)

    @impl true
    def move(turn), do: Turn.move(turn, velocity: {5.0, 0.0, 0.0})

    @impl true
    def arrive(%{arrival: %{position: {x, y, z}}} = turn) do
      if x > 0.56, do: turn |> Turn.stop() |> Turn.redirect({0.55, y, z}), else: turn
    end
  end

  # Bounces off walls with most of its speed.
  defmodule Bouncy do
    use Wyram.Ability

    @impl true
    def settle(%{contact: %{blocked: {hit_x, _, hit_z}, impact: {ix, _, iz}}} = turn) do
      {x, y, z} = turn.motion.velocity
      velocity = {if(hit_x, do: -0.8 * ix, else: x), y, if(hit_z, do: -0.8 * iz, else: z)}
      Turn.move(turn, velocity: velocity)
    end
  end

  # Keeps the creature at or below a place on one axis.
  defmodule Fence do
    use Wyram.Ability,
      settings: [axis: {:z, {:one_of, [:x, :z]}}, at: {0.5, {:number, -100.0, 100.0}}]

    @impl true
    def arrive(%{settings: %{axis: axis, at: at}, arrival: %{position: {x, y, z}}} = turn) do
      cond do
        axis == :x and x > at -> Turn.redirect(turn, {at, y, z})
        axis == :z and z > at -> Turn.redirect(turn, {x, y, at})
        true -> turn
      end
    end
  end

  # Never lets the creature get past x = 2, also while another ability acts.
  defmodule Leash do
    use Wyram.Ability, guard: true, settings: [asks: {false, :boolean}]

    @impl true
    def arrival_queries(turn),
      do: if(turn.settings.asks, do: %{floor: Query.support(turn)}, else: %{})

    @impl true
    def arrive(%{arrival: %{position: {x, y, z}}} = turn) do
      true = turn.settings.asks == is_map_key(turn.answers, :floor)
      if x > 2, do: Turn.redirect(turn, {2.0, y, z}), else: turn
    end
  end

  defmodule Broken do
    use Wyram.Ability,
      settings: [
        phase: {:arrive, {:one_of, [:arrival_queries, :arrive]}},
        how: {:raise, {:one_of, [:any]}}
      ]

    @impl true
    def arrival_queries(turn), do: go(:arrival_queries, turn, %{})
    @impl true
    def arrive(turn), do: go(:arrive, turn, turn)

    defp go(phase, %{settings: %{phase: phase, how: how}} = turn, _), do: break(how, turn)
    defp go(_, _, ok), do: ok

    defp break(:raise, _), do: raise("broken")
    defp break(:nothing, _), do: nil
    defp break(:same, turn), do: turn
    defp break(:swapped, turn), do: turn |> Map.delete(:input) |> Map.put(:oops, 1)
    defp break(:set, turn), do: MapSet.new(1..300, &{&1, Query.support(turn)})
    defp break(:word, turn), do: Turn.redirect(turn, "there")
    defp break(:huge, turn), do: Turn.redirect(turn, {Integer.pow(10, 400), 0.0, 0.0})
    defp break(:lost, turn), do: Map.delete(turn, :destination)
  end

  describe "an ability that looks at the arrival" do
    test "never leaves a ledge while crouched, and does when upright" do
      platform = terrain(fn {x, y, z} -> y == -1 and x in -2..2 and z in -2..2 end)
      careful = creature([%Careful{}, %Jump{}, %Walk{}])

      for {forward, right} <- [{1.0, 0.0}, {-1.0, 0.0}, {0.0, 1.0}, {0.0, -1.0}, {1.0, 1.0}] do
        input = %{Input.idle() | forward: forward, right: right, sneaking: true}
        steps = trace(careful, input, platform, 100)
        last = List.last(steps)
        assert Enum.all?(steps, &(&1.grounded and elem(&1.position, 1) == 0.0))
        # It gets as far as its body can lean over the edge.
        assert Enum.max([abs(elem(last.position, 0) - 0.5), abs(elem(last.position, 2) - 0.5)]) >
                 2.5

        assert last.velocity == {0.0, 0.0, 0.0}
      end

      upright = %{Input.idle() | right: 1.0}
      assert elem(advance(careful, upright, platform, 100).position, 1) < -1.0
    end

    test "falls when the ground below it disappears" do
      sneak = %{Input.idle() | right: 1.0, sneaking: true}

      for guard <- [%Careful{}, %Timid{}] do
        held = advance(creature([guard, %Walk{}]), sneak, ledge(), 100)
        assert held.grounded
        assert elem(held.position, 0) > 1.2

        steps = trace(held, %{Input.idle() | sneaking: true}, terrain(fn _ -> false end), 20)
        refute hd(steps).grounded, inspect(guard)
        assert elem(List.last(steps).position, 1) < -1.0, inspect(guard)
      end
    end

    test "can keep a rope from getting longer, in the open and against a wall" do
      fall = %{creature([%Rope{}]) | position: {4.5, 8.0, 0.5}, grounded: false}

      for {terrain, reach} <- [
            {terrain(fn _ -> false end), -3.0},
            {terrain(fn {x, _, _} -> x < 0 end), 0.28},
            {terrain(fn {_, y, _} -> y < 6 end), -3.0}
          ] do
        steps = trace(fall, Input.idle(), terrain, 300)
        assert Enum.all?(steps, &(rope_length(&1) <= 5.0 + 1.0e-6))

        # It swings to the other side, or up to the wall, instead of stopping where the rope is tight.
        assert_in_delta Enum.min(Enum.map(steps, &elem(&1.position, 0))), reach, 1.0
      end
    end

    test "slides along a wall on a tight rope" do
      # The anchor is behind the wall, so every correction pulls the creature against it.
      rope = %Rope{x: -2.0, y: 8.0}
      hanging = %{creature([rope]) | position: {0.28, 7.0, 4.5}, grounded: false}
      wall = terrain(fn {x, _, _} -> x < 0 end)
      steps = trace(hanging, Input.idle(), wall, 200)
      assert Enum.all?(steps, &(rope_length(&1, {-2.0, 8.0, 0.5}) <= 5.0 + 1.0e-6))
      assert Enum.all?(steps, &(elem(&1.position, 0) >= 0.28 - 1.0e-9))
      assert Enum.min(Enum.map(steps, &elem(&1.position, 2))) < 1.0
    end

    test "keeps the creature on the ground while it corrects a walk" do
      # The rope is tight at x = 3.5 on the ground.
      walker = creature([%Rope{y: 4.0, length: 5.0}, %Jump{}, %Walk{}])
      steps = trace(walker, %{Input.idle() | right: 1.0}, ground(), 100)
      assert Enum.all?(steps, & &1.grounded)
      assert_in_delta elem(List.last(steps).position, 0), 3.5, 1.0e-3
      assert abs(elem(List.last(steps).velocity, 0)) < 0.1
    end
  end

  describe "the engine keeps authority over corrections" do
    test "they collide, and stay within the speed limits of the body" do
      wall = terrain(fn {x, y, _} -> y < 0 or x == 2 end)
      steps = trace(creature([%Restless{once: true}]), Input.idle(), wall, 20)
      places = Enum.map(steps, &elem(&1.position, 0))
      assert_in_delta hd(places), 0.5 + 30.0 * 0.02, 1.0e-9
      assert_in_delta List.last(places), 2 - 0.28, 1.0e-9
      assert Enum.all?(steps, &(elem(&1.velocity, 0) <= 30.0))
    end

    test "they keep the impact on the sides they don't change" do
      wall = terrain(fn {x, _, _} -> x < 0 end)

      flying = fn abilities, position, velocity ->
        thrown = %{creature(abilities) | position: position, velocity: velocity, grounded: false}
        advance(thrown, Input.idle(), wall)
      end

      free = flying.([%Bouncy{}], {0.35, 5.0, 0.5}, {-10.0, 0.0, 5.0})
      assert_in_delta elem(free.velocity, 0), 8.0, 1.0e-9

      fenced = flying.([%Fence{}, %Bouncy{}], {0.35, 5.0, 0.5}, {-10.0, 0.0, 5.0})
      assert_in_delta elem(fenced.position, 0), 0.28, 1.0e-9
      assert_in_delta elem(fenced.position, 2), 0.5, 1.0e-9
      assert_in_delta elem(fenced.velocity, 0), 8.0, 1.0e-9

      # The rope is tight, so it corrects the way along the wall.
      rope = %Rope{x: -2.0, y: 8.0}
      swinging = flying.([rope, %Bouncy{}], {0.3, 7.0, 4.8}, {-10.0, -5.0, 5.0})
      assert_in_delta rope_length(swinging, {-2.0, 8.0, 0.5}), 5.0, 1.0e-6
      assert_in_delta elem(swinging.velocity, 0), 8.0, 1.0e-9
    end

    test "they forget a side that no longer blocks" do
      # The corrected way passes beside the wall.
      wall = terrain(fn {x, _, z} -> z < 0 and x >= 1 end)
      passing = creature([%Fence{axis: :x, at: 0.7}, %Bouncy{}], %Body{max_speed: 50.0})
      passing = %{passing | position: {1.3, 5.0, 0.35}, velocity: {0.0, 0.0, -10.0}}
      passed = advance(%{passing | grounded: false}, Input.idle(), wall)
      assert_in_delta elem(passed.position, 0), 0.7, 1.0e-9
      assert_in_delta elem(passed.position, 2), 0.15, 1.0e-9
      assert_in_delta elem(passed.velocity, 2), -10.0, 1.0e-9
    end

    test "after two corrections that nobody keeps, the creature stays where it was" do
      restless = creature([%Restless{}, %Walk{}])
      stayed = advance(restless, %{Input.idle() | right: 1.0}, ground())
      assert stayed.position == {0.5, 0.0, 0.5}
      assert stayed.velocity == {0.0, 0.0, 0.0}
      assert stayed.grounded
      assert looks() == 3

      # Staying doesn't make ground.
      hanging = advance(restless, Input.idle(), terrain(fn _ -> false end))
      assert hanging.position == {0.5, 0.0, 0.5}
      refute hanging.grounded
    end

    test "a correction that every ability must accept can't push one off its ledge" do
      platform = terrain(fn {x, y, _} -> y == -1 and x < 1 end)
      input = %{Input.idle() | sneaking: true}

      for abilities <- [[%Careful{}, %Restless{once: true}], [%Restless{once: true}, %Careful{}]] do
        steps = trace(creature(abilities), input, platform, 50)
        assert Enum.all?(steps, &(elem(&1.position, 1) == 0.0)), inspect(abilities)
      end
    end

    test "missing terrain freezes the creature" do
      frozen = advance(creature([%Restless{}]), Input.idle(), &Native.sweep_bodies([], &1))
      assert frozen.unavailable
      assert frozen.position == {0.5, 0.0, 0.5}
      assert looks() == 0
    end

    test "only the owner of an action looks" do
      platform = terrain(fn {x, y, _} -> y == -1 and x < 1 end)
      input = %{Input.idle() | sneaking: true, rolling: true}
      dashing = advance(creature([%Careful{}, %Dash{}]), input, platform, 20)
      assert elem(dashing.position, 0) > 4.0
    end
  end

  describe "a guard" do
    test "looks during the action of another ability too, which goes on" do
      input = %{Input.idle() | rolling: true}

      for asks <- [true, false],
          leash = %Leash{asks: asks},
          abilities <- [[leash, %Dash{}], [%Dash{}, leash]] do
        held = advance(creature(abilities), input, ground(), 40)
        assert elem(held.position, 0) == 2.0
        assert held.grounded
        assert %{kind: :dash, owner: Dash} = held.action
      end
    end

    test "looks once more when the owner of the action wants another end" do
      # Approach goes back to 0.55 in its first step, and Leash has nothing against that.
      near = advance(creature([%Approach{}, %Leash{}]), Input.idle(), ground())
      assert_in_delta elem(near.position, 0), 0.55, 1.0e-9

      far = %{creature([%Leash{}, %Approach{}]) | position: {3.0, 0.0, 0.5}}
      # They never agree, so the creature stays.
      assert advance(far, Input.idle(), ground()).position == far.position
    end

    test "gets no say in how another ability moves" do
      assert elem(
               hd(
                 trace(
                   creature([%Leash{}, %Dash{}]),
                   %{Input.idle() | rolling: true},
                   ground(),
                   1
                 )
               ).position,
               0
             ) > 0.6
    end
  end

  describe "an action that changes at the arrival" do
    test "counts when every ability accepts the place" do
      grabbing = advance(creature([%Grab{}, %Careful{}, %Walk{}]), Input.idle(), ground())
      assert grabbing.action.kind == :hang
    end

    test "doesn't count when a correction follows, and can't get past a guard" do
      # The first place has ground below it, and the one that Pull wants has not.
      input = %{Input.idle() | sneaking: true}

      for abilities <- [[%Careful{}, %Pull{}, %Grab{}], [%Grab{}, %Pull{}, %Careful{}]] do
        edge = %{creature(abilities) | position: {1.25, 0.0, 0.5}, velocity: {0.0, 0.0, 5.0}}
        held = advance(edge, input, ledge())
        assert held.position == edge.position, inspect(abilities)
        assert held.grounded
        assert held.action == nil
      end
    end

    test "doesn't hide the place from the guards behind it, and doesn't count when they refuse" do
      input = %{Input.idle() | sneaking: true}
      edge = %{creature([%Grab{}, %Careful{}]) | position: {1.25, 0.0, 0.5}}
      held = advance(%{edge | velocity: {5.0, 0.0, 0.0}}, input, ledge())
      assert held.position == edge.position
      assert held.action == nil
    end

    test "goes on when the place it ended at was corrected" do
      near = advance(creature([%Approach{}]), Input.idle(), ground())
      assert_in_delta elem(near.position, 0), 0.55, 1.0e-9
      assert near.action.kind == :approach
    end
  end

  test "the others look at the arrival when the owner of the action fails there" do
    for phase <- [:arrival_queries, :arrive],
        abilities <- [[%Slip{fails_in: phase}, %Careful{}], [%Careful{}, %Slip{fails_in: phase}]] do
      edge = %{creature(abilities) | position: {1.25, 0.0, 0.5}}

      log =
        capture_log(fn ->
          held = advance(edge, %{Input.idle() | sneaking: true}, ledge())
          assert held.position == edge.position, inspect(abilities)
          assert held.grounded
          assert held.action == nil
        end)

      assert log =~ "Slip.#{phase}/1"
      refute log =~ "Careful"
    end
  end

  test "questions about the arrival are batched, and only for creatures that ask" do
    floor = ground()

    counted = fn queries ->
      send(self(), {:batch, length(queries)})
      floor.(queries)
    end

    crouched = %{Input.idle() | sneaking: true}
    careful = advance(creature([%Careful{}, %Walk{}]), crouched, floor)
    walker = creature([%Jump{}, %Walk{}])

    walkers = for id <- 1..10, do: {{:walker, id}, walker, Input.idle()}
    assert {:ok, _} = Step.advance(walkers, counted)
    assert batches() == [10]

    entries = walkers ++ for id <- 1..5, do: {{:careful, id}, careful, crouched}
    assert {:ok, _} = Step.advance(entries, counted)
    assert batches() == [15, 10]
  end

  test "an ability that fails there changes nothing, and the others keep moving" do
    for {phase, ways} <- [
          arrival_queries: [:raise, :nothing, :set, :same],
          arrive: [:raise, :nothing, :word, :huge, :lost, :swapped]
        ],
        how <- ways do
      log =
        capture_log(fn ->
          broken = creature([%Broken{phase: phase, how: how}, %Walk{}])
          healthy = creature([%Walk{}])
          input = %{Input.idle() | forward: 1.0}
          moved = advance(broken, input, ground(), 5)

          assert moved.position == advance(healthy, input, ground(), 5).position,
                 "#{phase} #{how}"
        end)

      assert log =~ "Broken.#{phase}/1"
    end
  end

  defp looks do
    receive do
      :looked -> 1 + looks()
    after
      0 -> 0
    end
  end

  defp batches do
    receive do
      {:batch, size} -> [size | batches()]
    after
      0 -> []
    end
  end

  defp rope_length(%{position: {x, y, z}}, {a, b, c} \\ {0.5, 10.0, 0.5}),
    do: :math.sqrt((x - a) ** 2 + (y - b) ** 2 + (z - c) ** 2)

  defp creature(abilities, body \\ %Body{}),
    do: %{State.new(body, abilities, {0.5, 0.0, 0.5}) | grounded: true}

  defp advance(creature, input, terrain, steps \\ 1),
    do: creature |> trace(input, terrain, steps) |> List.last()

  defp trace(creature, input, terrain, steps) do
    Enum.scan(1..steps, creature, fn _, creature ->
      {:ok, %{"it" => next}} = Step.advance([{"it", creature, input}], terrain)
      next
    end)
  end

  defp ground, do: terrain(fn {_, y, _} -> y < 0 end)

  # Ends at x = 1.
  defp ledge, do: terrain(fn {x, y, _} -> y == -1 and x < 1 end)

  defp terrain(solid) do
    chunks = for x <- -1..0, y <- -1..0, z <- -1..0, do: {{x, y, z}, chunk({x, y, z}, solid)}
    &Native.sweep_bodies(chunks, &1)
  end

  defp chunk({x, y, z}, solid) do
    for by <- 0..15, bz <- 0..15, bx <- 0..15, into: <<>> do
      id = if solid.({x * 16 + bx, y * 16 + by, z * 16 + bz}), do: 1, else: 0
      <<id::little-16>>
    end
  end
end
