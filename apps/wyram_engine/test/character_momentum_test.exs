defmodule Wyram.Engine.CharacterMomentumTest do
  use ExUnit.Case, async: true
  alias Wyram.Ability.{Jump, Slide, Sneak, Walk}
  alias Wyram.Character.{Body, Input, State, Step}
  alias Wyram.Engine.Native

  # A strong wind from behind.
  defmodule Gust do
    use Wyram.Ability

    @impl true
    def move(%{motion: %{velocity: {x, y, z}}} = turn),
      do: Turn.move(turn, velocity: {x, y, z - 2.0})
  end

  @walk %{Input.idle() | forward: 1.0}
  @run %{@walk | running: true}
  @slide %{@run | sneaking: true}
  @slider [%Jump{}, %Sneak{}, %Walk{}, %Slide{}]

  test "running builds up to 9 blocks/s in about 0.6 s, while walking is at full speed at once" do
    running = trace(creature(), @run, 60)
    assert_in_delta seconds(running, &(speed(&1) > 8.99)), 0.6, 0.06
    assert_in_delta speed(List.last(running)), 9.0, 1.0e-9
    # It starts as quickly as a walk, and then speeds up all the way.
    assert seconds(running, &(speed(&1) >= 5.0)) <= 0.16
    assert Enum.all?(gains(Enum.take(running, 28)), &(&1 > 0.1))

    walking = trace(creature(), @walk, 60)
    assert seconds(walking, &(speed(&1) > 4.99)) <= 0.16
    assert_in_delta speed(List.last(walking)), 5.0, 1.0e-9
    stopping = trace(List.last(walking), Input.idle(), 20)
    assert seconds(stopping, &(speed(&1) < 0.01)) <= 0.12
  end

  test "stopping from a run takes a moment and a little way, but never long" do
    stopping = trace(running(), Input.idle(), 40)
    assert seconds(stopping, &(speed(&1) < 0.01)) > 0.2
    assert seconds(stopping, &(speed(&1) < 0.01)) < 0.35
    assert travelled(stopping) > 1.0 and travelled(stopping) < 2.0
    assert Enum.all?(gains(stopping), &(&1 <= 0.0))

    # Pulling back stops it as fast, and then goes the other way.
    back = trace(running(), %{@run | forward: -1.0}, 60)
    assert_in_delta seconds(back, &(elem(&1.velocity, 2) > 0.0)), 0.27, 0.07
    assert_in_delta elem(List.last(back).velocity, 2), 9.0, 1.0e-9
  end

  test "a sharp turn at speed costs speed, the more the sharper, and a gentle one costs nothing" do
    # Looking around in a wide curve: a quarter turn in a second.
    curve =
      Enum.scan(1..50, running(), fn step, creature ->
        step(creature, %{@run | yaw: step / 50 * :math.pi() / 2})
      end)

    assert Enum.min(Enum.map(curve, &speed/1)) > 8.99
    assert_in_delta heading(List.last(curve)), 90.0, 5.0

    lowest = fn degrees ->
      turned = trace(running(), %{@run | yaw: degrees / 180 * :math.pi()}, 60)
      assert_in_delta heading(List.last(turned)), degrees, 0.1
      assert_in_delta speed(List.last(turned)), 9.0, 1.0e-9
      # It answers at once: most of the turn is done after a third of a second.
      assert heading(Enum.at(turned, 16)) > degrees * 0.75
      turned |> Enum.map(&speed/1) |> Enum.min()
    end

    assert lowest.(20) > 8.99
    assert lowest.(45) > 8.0
    assert lowest.(90) > 4.0 and lowest.(90) < 7.0
    assert lowest.(135) < lowest.(90)
    assert lowest.(180) < 1.0
  end

  # Which way it moves, in degrees away from straight ahead.
  test "the ground takes extra speed away gradually, and faster when the creature brakes" do
    fast = creature([%Walk{}], %{velocity: {0.0, 0.0, -20.0}})

    for input <- [@run, @walk] do
      fading = trace(fast, input, 150)
      assert seconds(fading, &(speed(&1) < 9.01)) > 1.0
      assert seconds(fading, &(speed(&1) < 9.01)) < 2.0
      assert Enum.all?(gains(fading), &(&1 <= 1.0e-9 and &1 > -0.6))
      settled = if input.running, do: 9.0, else: 5.0
      assert_in_delta speed(List.last(fading)), settled, 1.0e-9
    end

    braking = trace(fast, Input.idle(), 100)
    assert seconds(braking, &(speed(&1) < 0.01)) > 0.5
    assert seconds(braking, &(speed(&1) < 0.01)) < 1.0

    # Turning works at that speed as well, in a wider curve.
    turned = trace(fast, %{@run | yaw: 0.4}, 30)
    assert speed(List.last(turned)) > 13.0
    assert_in_delta heading(List.last(turned)), 0.4 * 180 / :math.pi(), 0.1
  end

  test "nothing the player steers in the air takes speed above running speed away" do
    flying = %{grounded: false, position: {0.5, 30.0, 0.5}, velocity: {0.0, 8.0, -20.0}}
    creature = creature([%Sneak{}, %Walk{}], flying)

    for forward <- [-1.0, 0.0, 1.0],
        right <- [-1.0, 0.0, 1.0],
        held <- [:running, :sneaking, nil] do
      input = Map.merge(@walk, %{forward: forward, right: right})
      input = if held, do: Map.put(input, held, true), else: input
      flight = trace(creature, input, 50)
      refute Enum.any?(flight, & &1.grounded)
      assert Enum.all?(flight, &(abs(speed(&1) - 20.0) < 1.0e-6)), "#{inspect(input)}"
    end

    # It turns the flight to where the player wants to land.
    aimed = List.last(trace(creature, %{@run | forward: 0.0, right: 1.0}, 50))
    assert heading(aimed) > 25.0 and heading(aimed) < 60.0

    # An ordinary jump can still be cut short.
    jumping = %{flying | velocity: {0.0, 8.0, -9.0}}
    pulled = trace(creature([%Walk{}], jumping), %{@run | forward: -1.0}, 25)
    assert speed(List.last(pulled)) < 4.0
  end

  test "speed stops growing at 30 blocks/s sideways and 40 falling" do
    fast = %{grounded: false, position: {0.5, 40.0, 0.5}, velocity: {0.0, -35.0, -29.0}}

    # Pushes harder than any ability of the standard creature.
    flight = trace(creature([%Gust{}, %Walk{}], fast), @run, 60)
    assert_in_delta Enum.max(Enum.map(flight, &speed/1)), 30.0, 1.0e-9
    assert_in_delta Enum.min(Enum.map(flight, &elem(&1.velocity, 1))), -40.0, 1.0e-9
    assert %{grounded: true, position: {_, +0.0, _}} = List.last(flight)
  end

  test "running, turning, flying and stopping give the same path at every frame rate" do
    drop = %{grounded: false, position: {0.5, 6.0, 0.5}, velocity: {0.0, 0.0, -20.0}}

    # Input that changes with time, as a player would give it, for the step at each moment.
    input = fn ms ->
      cond do
        ms < 500 -> %{@run | right: 1.0}
        ms < 1000 -> %{@run | yaw: 1.2}
        ms < 1300 -> %{@walk | forward: -1.0}
        ms < 1700 -> @run
        true -> Input.idle()
      end
    end

    paths =
      for rate <- [30, 60, 144] do
        Enum.reduce(0..(2 * rate), {creature([%Walk{}], drop), 0}, fn frame, {creature, done} ->
          due = div(div(frame * 1000, rate), State.tick_ms())
          steps = Enum.drop(0..due, done + 1)
          {Enum.reduce(steps, creature, &step(&2, input.(&1 * State.tick_ms()))), due}
        end)
      end

    assert [{%{velocity: {vx, _, vz}}, 100}] = Enum.uniq(paths)
    assert vx == 0 and vz == 0
  end

  test "a slide lasts until its speed runs out, so a faster one goes further" do
    [slow, fast] =
      for speed <- [9.0, 18.0] do
        start = creature(@slider, %{velocity: {0.0, 0.0, -speed}, mode: :run})
        slide = start |> trace(@slide, 250) |> Enum.take_while(& &1.action)
        assert Enum.all?(slide, &(&1.mode == :slide and &1.posture == :crouch))
        assert Enum.all?(gains(slide), &(&1 < 0.0))
        # It is as slow as sneaking when it ends, so nothing jerks.
        assert_in_delta speed(List.last(slide)), 2.0, 0.2
        slide
      end

    assert travelled(slow) > 5.0
    assert travelled(fast) > 3.0 * travelled(slow)
    after_it = trace(List.last(fast), @slide, 20)
    assert %{action: nil, mode: :sneak, posture: :crouch} = List.last(after_it)
    assert_in_delta speed(List.last(after_it)), 2.0, 1.0e-9
  end

  test "sliding out of a landing keeps extra speed longer than running on, and a jump takes it along" do
    falling = %{grounded: false, position: {0.5, 2.0, 0.5}, velocity: {0.0, 0.0, -16.0}}
    sliding = trace(creature(@slider, falling), @slide, 60)
    running = trace(creature(@slider, falling), @run, 60)
    landed = Enum.find_index(sliding, & &1.grounded)
    assert_in_delta speed(Enum.at(sliding, landed)), 16.0, 1.0e-6
    assert %{kind: :slide} = Enum.at(sliding, landed + 1).action
    assert speed(List.last(sliding)) > speed(List.last(running)) + 1.0

    # Sliding never adds speed.
    assert Enum.all?(gains(Enum.drop(sliding, landed)), &(&1 <= 0.0))

    slider = Enum.at(sliding, landed + 10)
    leap = trace(slider, %{@run | jump: true}, 10)
    assert %{grounded: false, action: nil} = List.last(leap)
    assert speed(List.last(leap)) > speed(slider) - 0.8
  end

  test "sneaking slows a fast creature down over a moment, and a walking one at once" do
    sneak = %{@walk | sneaking: true}
    fast = creature([%Sneak{}, %Walk{}], %{velocity: {0.0, 0.0, -20.0}})
    slowing = trace(fast, sneak, 60)
    assert Enum.min(gains([fast | Enum.take_while(slowing, &(speed(&1) > 5.0))])) > -0.6
    assert seconds(slowing, &(speed(&1) < 2.01)) > 0.4
    assert seconds(slowing, &(speed(&1) < 2.01)) < 0.8
    walking = %{fast | velocity: {0.0, 0.0, -5.0}}
    assert speed(step(walking, sneak)) <= 2.0 + 1.0e-9
  end

  defp heading(%{velocity: {x, _, z}}), do: abs(:math.atan2(x, -z)) * 180 / :math.pi()

  defp seconds(steps, reached), do: (Enum.find_index(steps, reached) + 1) * State.tick_ms() / 1000

  defp speed(%{velocity: {x, _, z}}), do: :math.sqrt(x * x + z * z)

  defp gains(steps),
    do: Enum.zip_with(steps, tl(steps), fn before, next -> speed(next) - speed(before) end)

  defp travelled(steps) do
    [{x, _, z}, {to_x, _, to_z}] = for step <- [hd(steps), List.last(steps)], do: step.position
    :math.sqrt((to_x - x) ** 2 + (to_z - z) ** 2)
  end

  # A creature that has been running straight ahead for a second.
  defp running(abilities \\ [%Walk{}]), do: List.last(trace(creature(abilities), @run, 50))

  defp creature(abilities \\ [%Walk{}], changes \\ %{}) do
    %Body{}
    |> State.new(abilities, {0.5, 0.0, 0.5})
    |> Map.merge(%{grounded: true})
    |> Map.merge(changes)
  end

  defp trace(creature, input, steps) do
    Enum.scan(1..steps, creature, fn _, creature -> step(creature, input) end)
  end

  defp step(creature, input) do
    {:ok, %{"it" => next}} = Step.advance([{"it", creature, input}], &ground/1)
    next
  end

  # A flat world that is wide enough for a few seconds at any speed.
  defp ground(queries) do
    air = :binary.copy(<<0>>, 8192)
    stone = :binary.copy(<<1::little-16>>, 4096)

    chunks =
      for x <- -6..5,
          y <- -1..2,
          z <- -6..5,
          do: {{x, y, z}, if(y < 0, do: stone, else: air)}

    Native.sweep_bodies(chunks, queries)
  end
end
