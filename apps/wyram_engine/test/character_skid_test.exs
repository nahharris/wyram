defmodule Wyram.Engine.CharacterSkidTest do
  use ExUnit.Case, async: true
  alias Wyram.Ability.{Jump, Sneak, Walk}
  alias Wyram.Character.{Body, Definition, Input, State, Step}
  alias Wyram.Engine.Native

  @walk %{Input.idle() | forward: 1.0}
  @run %{@walk | running: true}
  @half_turn :math.pi()

  test "letting go or pulling back at a run skids until the creature stands, and a walk never does" do
    for input <- [Input.idle(), %{@run | forward: -1.0}] do
      stopping = trace(running(), input, 60)
      skid = Enum.take_while(Enum.drop_while(stopping, &(pose(&1) == nil)), &(pose(&1) != nil))
      assert Enum.uniq(Enum.map(skid, &pose/1)) == ["skid"]
      # It answers at once, lasts while it brakes and is over soon after.
      assert skidding?(Enum.at(stopping, 4))
      assert Enum.all?(Enum.drop(stopping, 4), &(skidding?(&1) or elem(&1.velocity, 2) > -5.0))
      assert length(skid) * 0.02 > 0.15 and length(skid) * 0.02 < 0.6
      refute skidding?(List.last(stopping))
    end

    walking = List.last(trace(creature(), @walk, 50))

    for input <- [Input.idle(), %{@walk | forward: -1.0}, %{@walk | yaw: @half_turn}],
        do: refute(Enum.any?(trace(walking, input, 40), &skidding?/1))
  end

  test "it knows which way the creature slides, as seen by the creature" do
    # Looking around and running on in the new direction.
    for {yaw, name} <- [
          {@half_turn, "skid_back"},
          {@half_turn / 2, "skid_left"},
          {-@half_turn / 2, "skid_right"}
        ] do
      turning = trace(running(), %{@run | yaw: yaw}, 60)
      assert first_pose(turning) == name
      refute skidding?(List.last(turning))
    end

    # Stopping a run to the side.
    sideways = List.last(trace(creature(), %{@run | forward: 0.0, right: 1.0}, 50))
    assert first_pose(trace(sideways, Input.idle(), 40)) == "skid_right"
  end

  test "gentle turns and short taps show nothing, and a longer tap shows one skid" do
    curve =
      Enum.scan(1..50, running(), fn step, creature ->
        step(creature, %{@run | yaw: step / 50 * @half_turn / 2})
      end)

    refute Enum.any?(curve, &skidding?/1)

    for released <- 1..15 do
      steps = trace(running(), Input.idle(), released)
      steps = steps ++ trace(List.last(steps), @run, 60)
      lengths = steps |> Enum.chunk_by(&skidding?/1) |> Enum.filter(&skidding?(hd(&1)))
      if released <= 2, do: assert(lengths == []), else: assert(length(lengths) <= 1)
      if released >= 6, do: assert(length(lengths) == 1)
      for skid <- lengths, do: assert(length(skid) * 0.02 >= 0.15)
    end
  end

  test "leaving the ground or crouching ends it" do
    skidding = List.last(trace(running(), Input.idle(), 6))
    assert skidding?(skidding)
    refute skidding?(step(skidding, %{Input.idle() | jump: true}))
    refute skidding?(List.last(trace(skidding, %{Input.idle() | sneaking: true}, 2)))
    refute skidding?(step(skidding, %{Input.idle() | cancel_actions: true}))
  end

  defp first_pose(steps), do: Enum.find_value(steps, &pose/1)
  defp skidding?(creature), do: pose(creature) != nil
  defp pose(creature), do: State.snapshot(creature).pose[:id]

  # A creature that has been running straight ahead for a second.
  defp running, do: List.last(trace(creature(), @run, 50))

  defp creature do
    names = ["skid", "skid_back", "skid_left", "skid_right"]

    definition = %Definition{
      body: %Body{},
      abilities: [%Jump{}, %Sneak{}, %Walk{}],
      poses: Map.new(names, &{&1, &1}),
      position: {0.5, 0.0, 0.5}
    }

    %{State.new(definition) | grounded: true}
  end

  defp trace(creature, input, steps),
    do: Enum.scan(1..steps, creature, fn _, creature -> step(creature, input) end)

  defp step(creature, input) do
    {:ok, %{"it" => next}} = Step.advance([{"it", creature, input}], &ground/1)
    next
  end

  defp ground(queries) do
    chunks =
      for x <- -3..2, y <- -1..0, z <- -3..2 do
        {{x, y, z}, :binary.copy(<<if(y < 0, do: 1, else: 0)::little-16>>, 4096)}
      end

    Native.sweep_bodies(chunks, queries)
  end
end
