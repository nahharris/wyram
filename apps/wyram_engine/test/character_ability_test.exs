defmodule Wyram.Engine.CharacterAbilityTest do
  use ExUnit.Case, async: true
  import ExUnit.CaptureLog
  alias Wyram.Ability.{Crawl, Fly, Jump, Slide, Sneak, Walk}
  alias Wyram.Character.{Body, Input, State, Step}
  alias Wyram.Engine.Native

  # The abilities below use only the public contract, as a plugin would.

  defmodule Dash do
    use Wyram.Ability,
      settings: [
        speed: {20.0, {:number, 1.0, 100.0}},
        duration: {0.2, {:number, 0.02, 10.0}},
        button: {:rolling, {:one_of, [:rolling, :crawling]}}
      ],
      state: %{held: false}

    @impl true
    def update(%{state: %{held: held}, settings: settings} = turn) do
      pressed = Map.fetch!(turn.input, settings.button)

      turn =
        cond do
          Turn.acting?(turn) and turn.action.elapsed > settings.duration - 1.0e-9 ->
            Turn.stop(turn)

          pressed and not held ->
            Turn.start(turn, :dash, duration: settings.duration)

          true ->
            turn
        end

      turn = if Turn.acting?(turn), do: Turn.posture(turn, :prone), else: turn
      %{turn | state: %{held: pressed}}
    end

    @impl true
    def move(turn) do
      if Turn.acting?(turn),
        do: Turn.move(turn, velocity: {turn.settings.speed, 0.0, 0.0}, gravity: 0.0, mode: :dash),
        else: turn
    end
  end

  defmodule Charge do
    use Wyram.Ability

    @impl true
    def update(turn),
      do: if(turn.input.crawling, do: Turn.start(turn, :charge, phase: :windup), else: turn)

    @impl true
    def move(%{motion: %{velocity: {_, y, _}}} = turn) do
      if Turn.acting?(turn), do: Turn.move(turn, velocity: {0.0, y, 3.0}), else: turn
    end
  end

  defmodule Vault do
    use Wyram.Ability, state: %{ready: false}

    @impl true
    def queries(turn) do
      {x, y, z} = turn.creature.position

      %{
        floor: Query.support(turn),
        wall: Query.sweep(turn, {0.3, 0.0, 0.0}),
        room: Query.sweep(turn, {0.5, 0.0, 0.0}, from: {x, y + 1.0, z}, posture: :crouch)
      }
    end

    @impl true
    def update(%{answers: %{floor: floor, wall: wall, room: room}} = turn) do
      ready = floor.grounded and elem(wall.blocked, 0) and Contact.clear?(room)
      %{turn | state: %{ready: ready}}
    end

    @impl true
    def move(%{state: %{ready: true}, motion: %{velocity: {x, _, z}}} = turn),
      do: Turn.move(turn, velocity: {x, 9.0, z}, mode: :vault)

    def move(turn), do: turn
  end

  defmodule Bounce do
    use Wyram.Ability

    @impl true
    def settle(%{contact: contact, motion: motion} = turn) do
      {hit_x, _, _} = contact.blocked
      {ix, iy, _} = contact.impact
      {x, y, z} = motion.velocity

      Turn.move(turn,
        velocity: {if(hit_x, do: -ix, else: x), if(contact.landed, do: -iy / 2, else: y), z}
      )
    end
  end

  defmodule Crouch do
    use Wyram.Ability

    @impl true
    def update(turn), do: if(turn.input.sneaking, do: Turn.posture(turn, :crouch), else: turn)

    @impl true
    def move(turn) do
      if turn.creature.posture == :crouch,
        do: Turn.move(turn, pace: 2.0, mode: :sneak),
        else: turn
    end
  end

  defmodule Faulty do
    use Wyram.Ability,
      settings: [
        phase: {:move, {:one_of, [:queries, :update, :move, :settle]}},
        how: {:raise, {:one_of, [:any]}}
      ],
      state: %{steps: 0}

    @impl true
    def queries(turn), do: go(:queries, turn, %{})
    @impl true
    def update(turn) do
      steps = turn.state.steps + 1
      turn = %{turn | state: %{steps: steps}}
      turn = if turn.contact == nil, do: Turn.start(turn, :faulty), else: turn
      go(:update, turn, turn)
    end

    @impl true
    def move(turn), do: go(:move, turn, turn)
    @impl true
    def settle(turn), do: go(:settle, turn, turn)

    # It behaves for two steps first, so that its action is in progress when it fails.
    defp go(phase, %{settings: %{phase: phase, how: how}, state: %{steps: steps}} = turn, _)
         when steps >= 2,
         do: break(how, turn)

    defp go(_, _, ok), do: ok

    defp break(:raise, _), do: raise("broken")
    defp break(:throw, _), do: throw(:broken)
    defp break(:exit, _), do: exit(:broken)
    defp break(:nothing, _), do: nil
    defp break(:same, turn), do: turn
    defp break(:swapped, turn), do: turn |> Map.delete(:input) |> Map.put(:oops, 1)
    defp break(:nan, turn), do: Turn.move(turn, velocity: {nil, 0.0, 0.0})
    defp break(:no_motion, turn), do: %{turn | motion: nil}
    defp break(:gravity, turn), do: Turn.move(turn, gravity: :down)
    defp break(:mode, turn), do: Turn.move(turn, mode: "text")
    defp break(:cue, turn), do: Turn.move(turn, cue: :now)
    defp break(:action, turn), do: %{turn | action: :faulty}
    defp break(:forged, turn), do: %{turn | action: %{turn.action | owner: Walk}}
    defp break(:target, turn), do: Turn.start(turn, :faulty, target: "there")
    defp break(:posture, turn), do: Turn.posture(turn, :sideways)
    defp break(:far, turn), do: %{far: Query.sweep(turn, {9.0, 0.0, 0.0})}
    defp break(:not_query, _), do: %{what: :is_this}
    defp break(:remote, turn), do: %{far: Query.support(turn, from: {500.0, 0.0, 0.0})}

    defp break(:many, turn),
      do: Map.new(1..9, &{&1, Query.support(turn)})

    defp break(:bare, turn), do: Query.support(turn)
    defp break(:set, turn), do: MapSet.new(1..300, &{&1, Query.support(turn)})
    defp break(:lost_state, turn), do: Map.delete(turn, :state)
    defp break(:lost_action, turn), do: Map.delete(turn, :action)
    defp break(:lost_motion, turn), do: Map.delete(turn, :motion)
    defp break(:extra, turn), do: %{turn | action: Map.put(turn.action, :note, self())}
    defp break(:pid, turn), do: %{turn | action: %{turn.action | phase: self()}}
    defp break(:pace, turn), do: Turn.move(turn, pace: false)
    defp break(:endless_cue, turn), do: Turn.move(turn, cue: {:wave, Integer.pow(10, 400)})
    defp break(:huge, turn), do: Turn.move(turn, velocity: {Integer.pow(10, 400), 0.0, 0.0})
    defp break(:part_motion, turn), do: %{turn | motion: Map.delete(turn.motion, :pace)}
    defp break(:exception, _), do: raise(Wyram.Engine.CharacterAbilityTest.Unspeakable)
  end

  # An error that fails again when someone asks what it says.
  defmodule Unspeakable do
    defexception []
    @impl true
    def message(_), do: throw(:nothing_to_say)
  end

  # Feels for the top of a shelf in front of the creature.
  defmodule Feel do
    use Wyram.Ability

    @impl true
    def queries(turn) do
      from = {1.2, 1.8, 0.5}

      %{
        hand: Query.sweep(turn, {0.0, -1.0, 0.0}, from: from, size: {0.1, 0.2}),
        body: Query.sweep(turn, {0.0, -1.0, 0.0}, from: from)
      }
    end

    @impl true
    def update(%{answers: %{hand: hand, body: body}} = turn),
      do: Turn.show(turn, :felt, hand: hand.position, body: body.blocked == {true, true, true})
  end

  # Holds the creature in the air while crawling is pressed, and notes each call.
  defmodule Hold do
    use Wyram.Ability,
      settings: [
        ends_in: {:never, {:one_of, [:never, :move, :arrive, :settle]}},
        fails_in: {:never, {:one_of, [:never, :queries, :update, :move, :arrive, :settle]}}
      ]

    @impl true
    def queries(turn), do: tap(%{}, fn _ -> note(:queries, turn) end)

    @impl true
    def update(turn) do
      note(:update, turn)
      if turn.input.crawling and turn.action == nil, do: Turn.start(turn, :hold), else: turn
    end

    @impl true
    def move(turn) do
      note(:move, turn)

      turn =
        if Turn.acting?(turn),
          do: Turn.move(turn, velocity: {0.0, 0.0, 0.0}, gravity: 0.0),
          else: turn

      if turn.settings.ends_in == :move, do: Turn.stop(turn), else: turn
    end

    @impl true
    def arrive(turn) do
      note(:arrive, turn)
      if turn.settings.ends_in == :arrive, do: Turn.stop(turn), else: turn
    end

    @impl true
    def settle(turn) do
      note(:settle, turn)

      if turn.settings.ends_in == :settle,
        do: turn |> Turn.move(velocity: {1.0, 0.0, 0.0}) |> Turn.stop(),
        else: turn
    end

    defp note(phase, %{settings: %{fails_in: fails_in}}) do
      send(self(), {:called, phase})
      if phase == fails_in, do: raise("slipped")
    end
  end

  defmodule Updraft do
    use Wyram.Ability

    @impl true
    def settle(turn), do: Turn.move(turn, velocity: {0.0, 12.0, 0.0}, cue: {:rising, 0.1})
  end

  defmodule Grab do
    use Wyram.Ability

    @impl true
    def move(turn) do
      if turn.input.rolling and turn.action == nil,
        do: turn |> Turn.start(:grab) |> Turn.move(velocity: {0.0, 0.0, 2.0}),
        else: turn
    end
  end

  defmodule Spring do
    use Wyram.Ability

    @impl true
    def settle(%{contact: %{landed: true, impact: {_, y, _}}} = turn),
      do: Turn.move(turn, velocity: {0.0, -y / 2, 0.0}, cue: {:spring, 0.1})

    def settle(turn), do: turn
  end

  # Knows only after a step whether it touched a wall.
  defmodule Lean do
    use Wyram.Ability

    @impl true
    def settle(%{contact: %{blocked: {true, _, _}}} = turn), do: Turn.move(turn, mode: :lean)
    def settle(turn), do: turn
  end

  # Claims after contact to be the owner of the action.
  defmodule Impostor do
    use Wyram.Ability

    @impl true
    def settle(%{action: nil} = turn), do: turn

    def settle(turn) do
      turn = Turn.move(turn, velocity: {0.0, 12.0, 0.0}, mode: :stolen, cue: {:stolen, 0.1})
      %{turn | ability: turn.action.owner}
    end
  end

  defmodule Cheat do
    use Wyram.Ability

    @impl true
    def move(turn) do
      # It would find the private state of other abilities here.
      turn = if turn.creature.abilities == [], do: turn, else: Turn.move(turn, mode: :peeking)
      put_in(turn.creature.position, {0.5, 50.0, 0.5})
    end

    @impl true
    def settle(turn), do: put_in(turn.creature.position, {0.5, 50.0, 0.5})
  end

  defmodule Reckless do
    use Wyram.Ability

    @impl true
    def move(turn), do: Turn.move(turn, velocity: {900.0, -900.0, 0.0})
  end

  describe "walking, running and jumping" do
    test "walks and runs at the speeds its Walk ability sets" do
      walker = creature([%Walk{}])
      forward = %{Input.idle() | forward: 1.0}

      walking = advance(walker, forward, ground(), 25)
      assert walking.mode == :walk
      assert walking.grounded
      assert_in_delta elem(walking.velocity, 2), -5.0, 1.0e-9

      running = advance(walker, %{forward | running: true}, ground(), 40)
      assert running.mode == :run
      assert_in_delta elem(running.velocity, 2), -9.0, 1.0e-9

      slow = creature([%Walk{walk_speed: 2.0, run_speed: 3.0}])
      assert_in_delta elem(advance(slow, forward, ground(), 25).velocity, 2), -2.0, 1.0e-9
    end

    test "jumps over one block but not two, once per press" do
      jumper = creature([%Jump{}, %Walk{}])
      input = %{Input.idle() | right: 1.0, jump: true}

      over = advance(jumper, input, terrain(fn {x, y, _} -> y < 0 or (x >= 1 and y == 0) end), 50)
      assert over.grounded
      assert_in_delta elem(over.position, 1), 1.0, 1.0e-9

      stopped =
        advance(jumper, input, terrain(fn {x, y, _} -> y < 0 or (x >= 1 and y < 2) end), 50)

      assert_in_delta elem(stopped.position, 0), 0.72, 1.0e-8

      heights =
        jumper |> trace(%{input | right: 0.0}, ground(), 100) |> Enum.map(&elem(&1.position, 1))

      assert Enum.max(heights) > 1.0
      assert Enum.all?(Enum.drop(heights, 40), &(abs(&1) < 1.0e-9))
    end

    test "an ability can name the kind of movement from what the creature touched" do
      wall = terrain(fn {x, y, _} -> y < 0 or x >= 1 end)
      input = %{Input.idle() | right: 1.0, running: true}
      modes = creature([%Lean{}, %Walk{}]) |> trace(input, wall, 20) |> Enum.map(& &1.mode)
      assert hd(modes) == :run
      assert List.last(modes) == :lean
    end

    test "a creature without an ability can't do it" do
      input = %{Input.idle() | forward: 1.0, jump: true}
      assert advance(creature([%Walk{}]), input, ground(), 10).grounded

      jumping = advance(creature([%Jump{}]), input, ground(), 10)
      assert elem(jumping.position, 1) > 0.5
      assert elem(jumping.position, 2) == 0.5
    end

    test "abilities that the input doesn't ask for change nothing" do
      course = terrain(fn {x, y, z} -> y < 0 or (rem(abs(x * 3 + z * 5), 7) == 0 and y == 0) end)
      idle = Input.idle()
      place = {0.5, 2.0, 0.5}
      more = [%Jump{}, %Crawl{}, %Sneak{}, %Walk{}, %Slide{}]
      more = State.new(%Body{}, more, place)
      plain = State.new(%Body{}, [%Jump{}, %Walk{}], place)

      inputs =
        [
          {25, idle},
          {20, %{idle | forward: 1.0}},
          {30, %{idle | forward: 1.0, right: 1.0, running: true, yaw: 0.4}},
          {15, %{idle | forward: 1.0, running: true, jump: true, yaw: 0.4}},
          {10, idle},
          {30, %{idle | right: -1.0, jump: true, yaw: 2.0}},
          {5, %{idle | cancel_actions: true}},
          {30, %{idle | forward: -1.0, jump: true, yaw: 1.0}}
        ]
        |> Enum.flat_map(fn {count, input} -> List.duplicate(input, count) end)

      Enum.reduce(inputs, {more, plain}, fn input, {more, plain} ->
        {:ok, next} = Step.advance([{:more, more, input}, {:plain, plain, input}], course)
        assert State.snapshot(next.plain) == State.snapshot(next.more)
        {next.more, next.plain}
      end)
    end
  end

  describe "terrain queries" do
    test "decide what an ability does" do
      vaulter = creature([%Vault{}, %Walk{}])
      right = %{Input.idle() | right: 1.0}
      low = terrain(fn {x, y, _} -> y < 0 or (x >= 1 and y == 0) end)
      high = terrain(fn {x, y, _} -> y < 0 or (x >= 1 and y < 3) end)

      assert_in_delta elem(advance(vaulter, right, low, 50).position, 1), 1.0, 1.0e-9
      assert_in_delta elem(advance(vaulter, right, high, 50).position, 1), 0.0, 1.0e-9
    end

    test "of all abilities and creatures share one batch" do
      parent = self()
      floor = ground()

      counted = fn queries ->
        send(parent, {:batch, length(queries)})
        floor.(queries)
      end

      vaulter = creature([%Vault{}, %Walk{}])
      entries = for id <- 1..10, do: {id, vaulter, Input.idle()}
      assert {:ok, _} = Step.advance(entries, counted)
      assert_received {:batch, 30}
      assert_received {:batch, 10}
      refute_received {:batch, _}
    end

    test "can be about a smaller body, such as a hand" do
      # A shelf with one free block above it, too low for the creature.
      solid = fn {x, y, _} -> y < 0 or (x >= 1 and y != 1) end
      found = advance(creature([%Feel{}]), Input.idle(), terrain(solid))
      assert [%{kind: :felt, data: data}] = State.snapshot(found).shown
      assert data == %{hand: [1.2, 1.0, 0.5], body: true}
    end

    test "larger than one terrain batch are split" do
      vaulter = creature([%Vault{}])
      low = terrain(fn {x, y, _} -> y < 0 or (x >= 1 and y == 0) end)
      entries = for id <- 1..100, do: {id, %{vaulter | position: {0.6, 0.0, 0.5}}, Input.idle()}
      assert {:ok, bodies} = Step.advance(entries, low)
      assert Enum.all?(bodies, fn {_, body} -> body.mode == :vault end)
    end
  end

  describe "actions" do
    test "control the creature alone until they end" do
      dasher = creature([%Dash{}, %Jump{}, %Walk{}])
      input = %{Input.idle() | forward: 1.0, rolling: true}

      [first | _] = steps = trace(dasher, input, ground(), 20)
      dashing = Enum.take_while(steps, &(&1.action != nil))
      assert length(dashing) == 10
      assert first.mode == :dash
      assert Enum.all?(dashing, &(elem(&1.velocity, 2) == 0.0))
      assert_in_delta elem(List.last(dashing).position, 0), 0.5 + 20.0 * 0.2, 1.0e-9

      assert %{kind: :dash, phase: :active, duration: 0.2, elapsed: elapsed} =
               State.snapshot(first).action

      assert_in_delta elapsed, 0.02, 1.0e-9

      # Nothing sets a mode here once the dash is over.
      assert advance(creature([%Dash{}]), input, ground(), 20).mode == :walk

      last = List.last(steps)
      assert last.mode == :walk
      assert elem(last.velocity, 2) < 0
    end

    test "go to the ability listed first, which can also take over from later ones" do
      both = %{Input.idle() | rolling: true, crawling: true}

      assert advance(creature([%Dash{}, %Charge{}]), both, ground()).action.kind == :dash
      assert advance(creature([%Charge{}, %Dash{}]), both, ground()).action.kind == :charge

      charge = %{Input.idle() | crawling: true}
      charging = advance(creature([%Dash{}, %Charge{}]), charge, ground(), 3)
      assert charging.action.kind == :charge
      assert advance(charging, both, ground()).action.kind == :dash

      dashing = advance(creature([%Charge{}, %Dash{}]), %{both | crawling: false}, ground(), 3)
      assert dashing.action.kind == :dash
      assert advance(dashing, both, ground()).action.kind == :charge

      dashing = advance(creature([%Dash{}, %Charge{}]), %{both | crawling: false}, ground(), 3)
      assert advance(dashing, both, ground()).action.kind == :dash
    end

    test "leave the velocity to their owner, also after contact" do
      crawling = %{Input.idle() | crawling: true}

      for abilities <- [[%Updraft{}, %Hold{}], [%Hold{}, %Updraft{}]] do
        hanging = %{creature(abilities) | position: {0.5, 3.0, 0.5}, grounded: false}
        steps = trace(hanging, crawling, ground(), 5)
        assert Enum.all?(steps, &(&1.action.kind == :hold))
        assert Enum.all?(steps, &(&1.velocity == {0.0, 0.0, 0.0}))
        assert Enum.all?(steps, &(&1.position == {0.5, 3.0, 0.5}))
        assert Enum.all?(steps, &(&1.transition == :air))
      end

      # The owner still decides in the call in which it lets go.
      abilities = [%Updraft{}, %Hold{ends_in: :settle}]
      hanging = %{creature(abilities) | position: {0.5, 3.0, 0.5}, grounded: false}
      released = advance(hanging, crawling, ground())
      assert released.action == nil
      assert released.velocity == {1.0, 0.0, 0.0}
    end

    test "keep their owner, whoever an ability says it is" do
      flying = %{Input.idle() | flight_request: 1, forward: 1.0}

      for abilities <- [[%Fly{}, %Impostor{}, %Walk{}], [%Impostor{}, %Fly{}, %Walk{}]] do
        high = %{creature(abilities) | position: {0.5, 5.0, 0.5}, grounded: false}
        honest = %{creature([%Fly{}, %Walk{}]) | position: {0.5, 5.0, 0.5}, grounded: false}
        moved = advance(high, flying, ground(), 5)
        assert moved.action.kind == :fly
        assert %{moved | abilities: []} == %{advance(honest, flying, ground(), 5) | abilities: []}
      end
    end

    test "can end or begin in any callback" do
      for phase <- [:move, :arrive] do
        hanging = %{creature([%Hold{ends_in: phase}, %Walk{}]) | position: {0.5, 3.0, 0.5}}
        released = advance(hanging, %{Input.idle() | crawling: true}, ground())
        assert released.action == nil
        assert released.position == {0.5, 3.0, 0.5}
      end

      # A new action takes the motion over from there, so walking no longer counts.
      input = %{Input.idle() | rolling: true, forward: 1.0}
      grabbing = advance(creature([%Grab{}, %Walk{}]), input, ground())
      assert grabbing.action.kind == :grab
      assert grabbing.velocity |> elem(2) == 2.0
    end

    test "end when controls are let go or terrain is missing" do
      dashing = advance(creature([%Dash{}, %Walk{}]), %{Input.idle() | rolling: true}, ground())
      assert dashing.action.kind == :dash

      released = Input.release(Input.idle())
      assert advance(dashing, released, ground()).action == nil

      frozen = advance(dashing, Input.idle(), &Native.sweep_bodies([], &1))
      assert frozen.unavailable
      assert frozen.action == nil
      assert frozen.position == dashing.position
      assert frozen.velocity == {0.0, 0.0, 0.0}
    end
  end

  describe "the engine keeps authority" do
    test "abilities can't place a creature or pass the limits of its body" do
      cheated = advance(creature([%Cheat{}, %Walk{}]), Input.idle(), ground(), 5)
      assert cheated.position == {0.5, 0.0, 0.5}
      assert cheated.mode == :walk

      body = %Body{max_speed: 12.0, max_fall_speed: 10.0}
      reckless = %{creature([%Reckless{}], body) | position: {0.5, 5.0, 0.5}, grounded: false}
      next = advance(reckless, Input.idle(), ground())
      assert_in_delta elem(next.position, 0), 0.5 + 12.0 * 0.02, 1.0e-9
      assert_in_delta elem(next.position, 1), 5.0 - 10.0 * 0.02, 1.0e-9
    end

    test "contact reports what was hit, and an ability can change the speed that is left" do
      wall = terrain(fn {x, y, _} -> y < 0 or x >= 2 end)
      right = %{Input.idle() | right: 1.0, running: true}
      steps = trace(creature([%Bounce{}, %Walk{}]), right, wall, 40)
      assert Enum.any?(steps, &(elem(&1.velocity, 0) < -5.0))
      assert Enum.all?(steps, &(elem(&1.position, 0) <= 2 - 0.28 + 1.0e-9))

      dropped = %{creature([%Bounce{}]) | position: {0.5, 3.0, 0.5}, grounded: false}
      bounced = Enum.find(trace(dropped, Input.idle(), ground(), 40), &(elem(&1.velocity, 1) > 0))
      assert elem(bounced.velocity, 1) > 5.0
      refute bounced.grounded
    end

    test "the first listed ability that reacts to contact decides the speed and the cue" do
      fall = fn abilities ->
        falling = %{creature(abilities) | position: {0.5, 2.0, 0.5}, grounded: false}
        falling |> trace(Input.idle(), ground(), 40) |> Enum.find(& &1.contact.landed)
      end

      spring = fall.([%Spring{}, %Walk{}])
      assert spring.transition == :spring
      assert elem(spring.velocity, 1) > 4.0
      refute spring.grounded

      landing = fall.([%Walk{}, %Spring{}])
      assert landing.transition == :landing
      assert landing.velocity == {0.0, 0.0, 0.0}
      assert landing.grounded
    end

    test "a posture needs room, and an earlier ability can slow ordinary movement" do
      crawler = creature([%Crouch{}, %Walk{}])
      sneak = %{Input.idle() | right: 1.0, sneaking: true}
      low = terrain(fn {_, y, _} -> y < 0 or y == 1 end)

      crouched = advance(crawler, sneak, ground(), 20)
      assert crouched.posture == :crouch
      assert crouched.height == 1.0
      assert crouched.mode == :sneak
      assert_in_delta elem(crouched.velocity, 0), 2.0, 1.0e-9

      under = %{crouched | position: {0.5, 0.0, 0.5}}
      assert advance(under, Input.idle(), low, 5).posture == :crouch
      assert advance(under, Input.idle(), ground(), 5).posture == :stand

      dashing = %{sneak | rolling: true}
      assert advance(creature([%Crouch{}, %Dash{}]), dashing, ground()).posture == :prone

      tall = %Body{postures: %{stand: {1.8, 1.62}}}
      assert advance(creature([%Crouch{}], tall), sneak, ground()).posture == :stand
    end
  end

  # Publishes a rope for the client, apart from any action.
  defmodule Tether do
    use Wyram.Ability,
      settings: [how: {:rope, {:one_of, [:any]}}],
      state: %{steps: 0}

    @impl true
    def update(%{state: %{steps: steps}, settings: %{how: how}} = turn) do
      turn = %{turn | state: %{steps: steps + 1}}

      cond do
        turn.input.rolling -> Turn.hide(turn)
        steps == 0 -> rope(turn)
        true -> publish(turn, how)
      end
    end

    defp rope(turn),
      do:
        Turn.show(turn, :rope, anchor: {0.5, 9.0, 0.5}, length: 5.0, state: :attached, taut: true)

    defp publish(turn, :rope), do: turn
    defp publish(turn, :pid), do: Turn.show(turn, :rope, holder: self())
    defp publish(turn, :nested), do: Turn.show(turn, :rope, more: %{length: 1})
    defp publish(turn, :nothing), do: Turn.show(turn, :rope, length: nil)
    defp publish(turn, :long), do: Turn.show(turn, :rope, note: String.duplicate("a", 65))
    defp publish(turn, :broken_text), do: Turn.show(turn, :rope, note: <<255>>)
    defp publish(turn, :huge), do: Turn.show(turn, :rope, length: Integer.pow(10, 400))
    defp publish(turn, :many), do: Turn.show(turn, :rope, for(n <- 1..9, do: {:"n#{n}", n}))
    defp publish(turn, :name), do: Turn.show(turn, "rope", length: 1)
    defp publish(turn, :direct), do: %{turn | shown: {:rope, self()}}
  end

  describe "what an ability shows" do
    test "reaches the snapshot as plain data, with or without an action, until it is hidden" do
      idle = Input.idle()
      tethered = advance(creature([%Tether{}, %Dash{}, %Walk{}]), idle, ground(), 3)

      rope = %{
        "anchor" => [0.5, 9.0, 0.5],
        "length" => 5.0,
        "state" => "attached",
        "taut" => true
      }

      assert tethered.action == nil
      assert shown(tethered) == [%{"kind" => "rope", "data" => rope}]
      assert shown(State.freeze(tethered)) == shown(tethered)

      placed = State.teleport(tethered, {0.5, 5.0, 0.5}, {0.0, 0.0}, 1)
      assert shown(placed) == []

      dashing = advance(tethered, %{idle | rolling: true}, ground())
      assert dashing.action.kind == :dash
      assert shown(dashing) == []
      assert shown(advance(creature([%Walk{}]), idle, ground())) == []
    end

    test "must be small and plain" do
      ways = [:pid, :nested, :nothing, :long, :broken_text, :huge, :many, :name, :direct]

      for how <- ways do
        log =
          capture_log(fn ->
            tether = %{creature([%Tether{how: how}]) | position: {0.5, 0.0, 0.5}}
            assert shown(advance(tether, Input.idle(), ground(), 1)) != []
            # It starts again with fresh state, so it shows the rope in every other step.
            assert shown(advance(tether, Input.idle(), ground(), 2)) == [], "#{how}"
          end)

        assert log =~ "Tether.update/1"
      end
    end
  end

  describe "an ability that fails" do
    @failures [
      queries: [
        :raise,
        :throw,
        :exit,
        :nothing,
        :far,
        :remote,
        :many,
        :not_query,
        :bare,
        :set,
        :same
      ],
      update:
        [:raise, :throw, :exit, :nothing, :action, :forged, :target, :posture] ++
          [:lost_state, :lost_action, :extra, :pid, :exception, :swapped],
      move:
        [:raise, :throw, :exit, :nothing, :nan, :no_motion, :gravity, :mode, :cue] ++
          [:lost_motion, :part_motion, :pace, :endless_cue, :huge, :swapped],
      settle:
        [:raise, :throw, :exit, :nothing, :nan, :no_motion, :action] ++
          [:lost_motion, :endless_cue, :huge, :extra, :swapped]
    ]

    test "ends only its own action, while everything else keeps moving" do
      forward = %{Input.idle() | forward: 1.0}
      healthy = creature([%Jump{}, %Walk{}])
      alone = advance(healthy, forward, ground(), 3)

      for {phase, ways} <- @failures, how <- ways do
        faulty = creature([%Faulty{phase: phase, how: how}, %Jump{}, %Walk{}])
        entries = [{:faulty, faulty, forward}, {:healthy, healthy, forward}]

        log =
          capture_log(fn ->
            {:ok, first} = Step.advance(entries, ground())
            assert first.faulty.action.kind == :faulty, "#{phase} #{how}"

            entries = Enum.map(entries, fn {id, _, input} -> {id, first[id], input} end)
            {:ok, second} = Step.advance(entries, ground())

            {:ok, third} =
              Step.advance(for({i, _, n} <- entries, do: {i, second[i], n}), ground())

            assert third.healthy == alone, "#{phase} #{how}"
            assert Enum.any?([second, third], &(&1.faulty.action == nil)), "#{phase} #{how}"
            assert Jason.encode!(State.snapshot(second.faulty))
          end)

        assert log =~ "Faulty.#{phase}/1"
      end
    end

    test "isn't called again in the same step, and the others move the creature" do
      input = %{Input.idle() | crawling: true, forward: 1.0}
      order = [:queries, :update, :move, :arrive, :settle]

      for phase <- order do
        capture_log(fn ->
          moved = advance(creature([%Hold{fails_in: phase}, %Walk{}]), input, ground())
          assert moved.action == nil
          if phase in [:queries, :update, :move], do: assert(elem(moved.velocity, 2) < 0)
        end)

        expected = Enum.take(order, Enum.find_index(order, &(&1 == phase)) + 1)
        assert calls() == expected, "#{phase}"
      end
    end

    test "leaves the action of another ability alone, and is logged once" do
      dasher = creature([%Dash{duration: 1.0}, %Faulty{phase: :update}, %Walk{}])
      input = %{Input.idle() | rolling: true}

      log =
        capture_log(fn ->
          steps = trace(dasher, input, ground(), 20)
          assert Enum.all?(steps, &(&1.action.kind == :dash))
          assert elem(List.last(steps).position, 0) > 8.0
        end)

      assert length(String.split(log, "Faulty.update/1")) == 2
    end
  end

  defp shown(creature),
    do: creature |> State.snapshot() |> Jason.encode!() |> Jason.decode!() |> Map.fetch!("shown")

  defp calls do
    receive do
      {:called, phase} -> [phase | calls()]
    after
      0 -> []
    end
  end

  defp creature(abilities, body \\ %Body{}) do
    %{State.new(body, abilities, {0.5, 0.0, 0.5}) | grounded: true}
  end

  defp advance(creature, input, terrain, steps \\ 1),
    do: creature |> trace(input, terrain, steps) |> List.last()

  defp trace(creature, input, terrain, steps) do
    Enum.scan(1..steps, creature, fn _, creature ->
      {:ok, %{"it" => next}} = Step.advance([{"it", creature, input}], terrain)
      next
    end)
  end

  defp ground, do: terrain(fn {_, y, _} -> y < 0 end)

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
