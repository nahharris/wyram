defmodule Wyram.Engine.CharacterSurfaceTest do
  use ExUnit.Case, async: true
  alias Wyram.Character.{Body, Contact, Input, State, Step}
  alias Wyram.Engine.{Native, Surfaces}
  alias Wyram.TestCreature

  # Asks about the wall to its right before it moves.
  defmodule Feel do
    use Wyram.Ability

    @impl true
    def queries(turn), do: %{wall: Query.sweep(turn, {0.2, 0.0, 0.0})}

    @impl true
    def update(turn) do
      wall = Contact.wall(turn.answers.wall)

      Turn.show(turn, :wall,
        block: wall.block || "",
        side: wall.side || :none,
        slipperiness: wall.slipperiness
      )
    end
  end

  @stone 1
  @ice 2
  @walk %{Input.idle() | forward: 1.0}
  @run %{@walk | running: true}

  test "a contact says which block and side was touched, and how slippery it is" do
    ice = %{top: 0.8, bottom: 0.1, north: 0.2, south: 0.3, east: 0.4, west: 0.5}

    room =
      terrain(fn {x, y, z} -> if x in 0..2 and y in 0..2 and z in 0..2, do: 0, else: @ice end)

    collision = &Native.sweep_bodies(room, &1, [], surfaces(ice))

    for {velocity, axis, side} <- [
          {{0.0, -40.0, 0.0}, 1, :top},
          {{0.0, 30.0, 0.0}, 1, :bottom},
          {{30.0, 0.0, 0.0}, 0, :west},
          {{-30.0, 0.0, 0.0}, 0, :east},
          {{0.0, 0.0, 30.0}, 2, :north},
          {{0.0, 0.0, -30.0}, 2, :south}
        ] do
      # In the middle of a room of 3 blocks, close enough to every side to reach it in one step.
      body = %{TestCreature.new({1.5, 0.7, 1.5}) | velocity: velocity, radius: 1.2}
      touched = step(body, Input.idle(), collision).contact.touched
      assert %{block: "test:ice", side: ^side} = touch = elem(touched, axis)
      assert touch.slipperiness == ice[side]
      assert Enum.reject(Tuple.to_list(touched), &(&1 in [nil, touch])) == []
    end
  end

  test "the block a body covers the most of decides, and the lowest cell when they are equal" do
    ground = fn west, east ->
      chunks =
        terrain(fn
          {x, y, _} when y < 0 -> if x < 1, do: west, else: east
          _ -> 0
        end)

      fn x ->
        body = %{TestCreature.new({x, 0.0, 0.5}) | grounded: true}

        contact =
          step(body, Input.idle(), &Native.sweep_bodies(chunks, &1, [], surfaces(0.8))).contact

        Contact.ground(contact).block
      end
    end

    for {west, east} <- [{@ice, @stone}, {@stone, @ice}] do
      at = ground.(west, east)
      names = %{@ice => "test:ice", @stone => "test:stone"}
      assert at.(0.5) == names[west]
      assert at.(0.9) == names[west]
      assert at.(1.0) == names[west]
      assert at.(1.1) == names[east]
      assert at.(1.5) == names[east]
    end
  end

  test "ordinary blocks feel exactly like blocks without a surface" do
    for input <- [@walk, @run, %{@run | sneaking: true}, %{@walk | right: 1.0}] do
      known = floor(@stone, surfaces(0.8))
      unknown = floor(@stone, %{})

      path =
        &Enum.map(trace(creature(), input, 60, &1), fn body -> {body.position, body.velocity} end)

      assert path.(known) == path.(unknown)
    end
  end

  test "ice takes longer to start, stop and turn on, but walking on it stays playable" do
    ice = floor(@ice, surfaces(0.8))
    stone = floor(@stone, surfaces(0.8))

    start = fn ground -> seconds(trace(creature(), @walk, 200, ground), &(speed(&1) > 4.99)) end
    assert start.(stone) < 0.2
    assert start.(ice) > 0.4 and start.(ice) < 0.8

    stop = fn ground, speed ->
      trace(moving(speed), Input.idle(), 200, ground) |> List.last() |> travelled()
    end

    assert stop.(stone, 5.0) < 0.4
    assert stop.(ice, 5.0) > 0.8 and stop.(ice, 5.0) < 1.6
    assert stop.(stone, 9.0) < 2.0
    assert stop.(ice, 9.0) > 5.0 and stop.(ice, 9.0) < 9.0

    # A quarter turn to the right.
    turn = fn ground -> trace(moving(9.0), %{@run | yaw: :math.pi() / 2}, 200, ground) end
    turned = fn trace -> seconds(trace, &(elem(&1.velocity, 0) > 8.9)) end
    assert turned.(turn.(ice)) > turned.(turn.(stone)) * 2
    # It drifts on the way it was going meanwhile.
    drift = &(&1 |> List.last() |> travelled())
    assert drift.(turn.(ice)) > drift.(turn.(stone)) * 3
  end

  test "sneaking on ice slows down like everything else, and still stops at a ledge" do
    ice = floor(@ice, surfaces(0.8))
    sneak = %{@walk | sneaking: true}
    slowing = trace(moving(5.0), sneak, 60, ice)
    assert speed(hd(slowing)) > 4.5
    assert_in_delta speed(List.last(slowing)), 2.0, 1.0e-6
    assert Enum.all?(slowing, &(speed(&1) >= 2.0 - 1.0e-6))

    # The ice ends at z = 0.
    edge =
      terrain(fn {_, y, z} -> if y < 0 and z >= 0, do: @ice, else: 0 end)

    held = trace(moving(5.0, 1.5), sneak, 60, &Native.sweep_bodies(edge, &1, [], surfaces(0.8)))
    assert Enum.all?(held, & &1.grounded)
    assert elem(List.last(held).position, 1) == 0.0
    # It still stands on ice there, and can walk away from the edge as slowly as it came.
    assert Contact.ground(List.last(held).contact).block == "test:ice"
  end

  test "a slide goes much further on ice, and ends there too when its speed runs out" do
    slide = %{@run | sneaking: true}

    [on_stone, on_ice] =
      for block <- [@stone, @ice] do
        slid = trace(moving(9.0), slide, 500, floor(block, surfaces(0.8)))
        assert %{kind: :slide} = hd(slid).action
        ended = Enum.find(slid, &(&1.action == nil))
        assert_in_delta speed(ended), 2.0, 0.1
        travelled(ended)
      end

    assert_in_delta on_stone, 6.4, 0.3
    assert_in_delta on_ice, 32.0, 1.0
  end

  test "an icy wall lets a creature slide down faster, but still slower than a fall" do
    fall = fn block, slipperiness ->
      wall = terrain(fn {x, y, _} -> if x >= 1 or y < -14, do: block, else: 0 end)
      collision = &Native.sweep_bodies(wall, &1, [], surfaces(slipperiness))
      body = %{TestCreature.new({0.72, 12.0, 0.5}) | velocity: {0.0, -1.0, 0.0}}
      trace(body, %{Input.idle() | right: 1.0, sneaking: true}, 40, collision)
    end

    assert %{mode: :wall_slide, velocity: {_, -2.0, _}} = List.last(fall.(@stone, 0.8))
    icy = List.last(fall.(@ice, 0.8))
    assert %{mode: :wall_slide, velocity: {_, down, _}} = icy
    assert_in_delta down, -10.0, 1.0e-9
    # A wall without any grip holds nothing.
    assert %{velocity: {_, down, _}} = List.last(fall.(@ice, 1.0))
    assert down < -20.0

    # Not even at the highest speed of a fall.
    wall = terrain(fn {x, y, _} -> if x >= 1 or y < -14, do: @ice, else: 0 end)
    body = %{TestCreature.new({0.72, 12.0, 0.5}) | velocity: {0.0, -39.9, 0.0}}
    press = %{Input.idle() | right: 1.0, sneaking: true}
    fast = trace(body, press, 10, &Native.sweep_bodies(wall, &1, [], surfaces(1.0)))
    assert Enum.all?(fast, &(elem(&1.velocity, 1) < -39.0))
  end

  test "sliding down a wall of ice and stone follows each block without a stop" do
    wall =
      terrain(fn {x, y, _} ->
        cond do
          y < -14 -> @stone
          x < 1 -> 0
          rem(y + 32, 4) < 2 -> @ice
          true -> @stone
        end
      end)

    body = %{TestCreature.new({0.72, 12.0, 0.5}) | velocity: {0.0, -2.0, 0.0}}
    collision = &Native.sweep_bodies(wall, &1, [], surfaces(0.8))
    slid = trace(body, %{Input.idle() | right: 1.0, sneaking: true}, 150, collision)
    falling = Enum.take_while(slid, &(not &1.grounded))
    speeds = Enum.map(falling, &elem(&1.velocity, 1))
    assert Enum.all?(falling, &(&1.mode == :wall_slide))
    assert Enum.all?(speeds, &(&1 <= -2.0))
    assert Enum.min(speeds) < -4.0
  end

  test "an ability can ask how slippery a wall is before it uses it" do
    wall =
      terrain(fn {x, y, _} ->
        if x >= 1 or y < 0, do: if(x >= 1, do: @ice, else: @stone), else: 0
      end)

    body = State.new(%Body{}, [%Feel{}], {0.6, 0.0, 0.5})

    for {surfaces, slipperiness} <- [{surfaces(%{west: 0.7}), 0.7}, {surfaces(%{top: 0.7}), 0.0}] do
      felt = step(body, Input.idle(), &Native.sweep_bodies(wall, &1, [], surfaces))
      assert [%{shown: {:wall, shown}}] = felt.abilities
      assert shown == %{block: "test:ice", side: :west, slipperiness: slipperiness}
    end

    # Without a wall there is nothing special to feel.
    felt = step(body, Input.idle(), floor(@ice, surfaces(0.8)))
    assert [%{shown: {:wall, shown}}] = felt.abilities
    assert shown == %{block: "", side: :none, slipperiness: 0.0}
  end

  defp step(body, input, collision) do
    {:ok, bodies} = Step.advance([{"player", body, input}], collision)
    bodies["player"]
  end

  defp trace(body, input, steps, collision),
    do:
      Enum.scan(1..steps, stand(body, collision), fn _, body -> step(body, input, collision) end)

  # It has to feel the ground once to know what it is.
  defp stand(body, collision),
    do: %{
      step(%{body | velocity: {0.0, 0.0, 0.0}}, Input.idle(), collision)
      | velocity: body.velocity
    }

  defp creature(at \\ 0.5), do: %{TestCreature.new({0.5, 0.0, at}) | grounded: true}

  # Moving forward, toward -z.
  defp moving(speed, at \\ 0.5), do: %{creature(at) | velocity: {0.0, 0.0, -speed}, mode: :run}

  defp speed(%{velocity: {x, _, z}}), do: :math.sqrt(x * x + z * z)
  # How far it got ahead from where creature/1 stands.
  defp travelled(%{position: {_, _, z}}), do: 0.5 - z
  defp seconds(trace, reached?), do: (Enum.find_index(trace, reached?) + 1) * 0.02

  # A floor of one block, 160 blocks long.
  defp floor(block, surfaces) do
    solid = :binary.copy(<<block::little-16>>, 4096)
    air = :binary.copy(<<0>>, 8192)

    chunks =
      for x <- -1..3, y <- -1..0, z <- -9..0, do: {{x, y, z}, if(y < 0, do: solid, else: air)}

    &Native.sweep_bodies(chunks, &1, [], surfaces)
  end

  # The surfaces of the test blocks, built like those of an installed plugin.
  defp surfaces(slipperiness) do
    config = %Wyram.Capability.Surface{slipperiness: slipperiness}
    {:ok, lowered} = Wyram.Plugin.Providers.Surface.lower(config, %{})

    Surfaces.table(
      [%{id: "test:stone", descriptor: %{}}, %{id: "test:ice", descriptor: lowered}],
      %{"test:stone" => @stone, "test:ice" => @ice}
    )
  end

  defp terrain(block) do
    for x <- -1..1, y <- -1..0, z <- -4..1, do: {{x, y, z}, chunk({x, y, z}, block)}
  end

  defp chunk({x, y, z}, block) do
    for by <- 0..15, bz <- 0..15, bx <- 0..15, into: <<>> do
      <<block.({x * 16 + bx, y * 16 + by, z * 16 + bz})::little-16>>
    end
  end
end
