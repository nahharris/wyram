defmodule Wyram.Engine.ConnectingTest do
  use ExUnit.Case, async: true

  alias Wyram.Ability.{Hang, Jump, Scramble, Walk}
  alias Wyram.Character.{Body, Input, State, Step}
  alias Wyram.Engine.{BlockRegistry, Collision}
  alias Wyram.TestTerrain

  defp tables(width, holds \\ ["test:rail", "test:post"]) do
    solid = %{material: %{mode: :opaque}, collision: %{primitive: :cube}}
    rail = %{primitive: :connecting, width: width, holds: holds}

    blocks = [
      %{id: "test:rock", descriptor: solid},
      %{
        id: "test:rail",
        descriptor:
          Map.merge(solid, %{
            tags: ["test:rail"],
            geometry: rail,
            collision: %{primitive: :connecting}
          })
      },
      %{id: "addon:post", descriptor: Map.put(solid, :tags, ["test:post"])}
    ]

    BlockRegistry.tables(blocks, %{"test:rock" => 1, "test:rail" => 2, "addon:post" => 3})
  end

  test "a hook and a body see the new corner immediately across a border, including plain chunks" do
    [{_, data}] =
      TestTerrain.chunks(
        fn
          {-1, 2, 3} -> 2
          {-1, 3, 3} -> 3
          _ -> 0
        end,
        {-1..-1, 0..0, 0..0}
      )

    center = {{-1, 0, 0}, data}

    queries = [
      {:ray, {-0.125, 2.875, 3.0}, {0.0, 0.0, 1.0}},
      {{-0.125, 2.8, 3.0}, {0.0, 0.0, 0.5}, 0.1, 0.1}
    ]

    query = fn border -> Collision.sweep([center | border], queries, tables(4)) end
    assert {:ok, [{_, nil, true}, {_, _, true, _}]} = query.([])

    assert {:ok,
            [
              {{_, _, 3.25}, {%{side: :north}, {-1, 2, 3}}, false},
              {{_, _, 3.15}, {false, false, true}, false, _}
            ]} = query.([{{0, 0, 0}, <<3, 0>>}])

    assert {:ok, [{_, nil, false}, {{_, _, 3.5}, _, false, _}]} = query.([{{0, 0, 0}, <<1, 0>>}])
  end

  test "a dwarf walks a narrow beam and through the channel between parallel beams" do
    terrain =
      terrain(fn
        {_, 0, z} when z in [0, 2] -> 2
        {_, -1, _} -> 1
        _ -> 0
      end)

    steps = trace(terrain, [{0.5, 1.0, 0.5}, {0.5, 0.0, 1.5}], false)
    %{0 => on, 1 => between} = List.last(steps)
    assert on.grounded and between.grounded
    assert {x, 0.75, _} = on.position
    assert {other, +0.0, _} = between.position
    assert x > 2 and other > 2
  end

  test "a dwarf fits through a seven pixel gap but stops at a five pixel gap" do
    for width <- [1, 3] do
      path =
        terrain(
          fn
            {3, 0, z} when z in [0, 1] -> 2
            {_, -1, _} -> 1
            _ -> 0
          end,
          tables(width, ["test:post"])
        )

      assert %{0 => %{position: {x, +0.0, _}}} = List.last(trace(path, [{0.5, 0.0, 1.0}], false))

      if width == 1 do
        assert x > 4
      else
        assert_in_delta x, 3.3125 - 0.375, 1.0e-6
      end
    end
  end

  test "a connecting post stops a body but gives neither handholds nor scramble kicks" do
    for height <- [2, 4] do
      terrain =
        terrain(fn
          {1, y, _} when y >= 0 and y < height -> 2
          {_, y, _} when y < 0 -> 1
          _ -> 0
        end)

      steps = trace(terrain, [{0.5, 0.0, 0.5}], true)

      refute Enum.any?(steps, fn %{0 => state} ->
               state.action && state.action.kind in [:hang, :scramble]
             end)

      assert %{0 => %{position: {x, +0.0, _}}} = List.last(steps)
      assert_in_delta x, 0.875, 1.0e-6
    end
  end

  test "the hook drops when the arm under its tip retracts" do
    rail = fn anchor ->
      terrain(fn
        {0, 1, -4} -> 2
        {1, 1, -4} -> anchor
        {_, -1, _} -> 1
        _ -> 0
      end)
    end

    body = State.new(%Body{}, [%Wyram.Ability.Hook{}, %Walk{}], {0.875, 0.0, 0.5})
    input = %{Input.idle() | gadget_request: 1}

    step = fn body, terrain ->
      {:ok, %{one: next}} = Step.advance([{:one, body, input}], terrain)
      next
    end

    before = rail.(3)
    held = Enum.reduce(1..8, body, fn _, body -> step.(body, before) end)

    assert [%{shown: {:rope, %{state: :attached, hook: {0.875, 1.62, -3.25}}}} | _] =
             held.abilities

    after_edit = step.(held, rail.(0))
    assert [%{shown: {:rope, %{state: :ready}}} | _] = after_edit.abilities
  end

  defp terrain(block, tables \\ tables(4)) do
    chunks = TestTerrain.chunks(block)
    &Collision.sweep(chunks, &1, tables)
  end

  defp trace(terrain, positions, jump) do
    dwarf = %Body{
      radius: 0.375,
      postures: %{stand: {1.375, 1.125}, crouch: {1.25, 0.875}, prone: {0.875, 0.5}}
    }

    states =
      positions
      |> Enum.with_index()
      |> Map.new(fn {at, id} ->
        {id, %{State.new(dwarf, [%Hang{}, %Scramble{}, %Jump{}, %Walk{}], at) | grounded: true}}
      end)

    input = %{Input.idle() | yaw: :math.pi() / 2, forward: 1.0, jump: jump, jump_held: jump}

    Enum.scan(1..60, states, fn tick, states ->
      input = %{input | jump: jump and tick == 1}
      {:ok, next} = Step.advance(for({id, state} <- states, do: {id, state, input}), terrain)
      next
    end)
  end
end
