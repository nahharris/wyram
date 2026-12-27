defmodule Wyram.ArcherTest do
  # Creatures that decide for themselves, and the archer of the playground as one of them.
  use ExUnit.Case, async: true
  import ExUnit.CaptureLog

  Code.require_file("../../../test/fixtures/plugins/test_playground/lib/archer.ex", __DIR__)

  alias TestPlayground.Archer
  alias Wyram.Ability.{Draw, Vector}
  alias Wyram.Character.{Body, Input, State, Step, Weapon}
  alias Wyram.{Entities, TestTerrain}
  alias Wyram.Entity.Projectile

  # Presses what its settings say, and remembers what it saw.
  defmodule Mind do
    use Wyram.Ability, settings: [does: {nil, :any}], state: %{saw: []}
    @impl true
    def check(_), do: :ok

    @impl true
    def decide(%{settings: %{does: does}} = turn),
      do: does.(put_in(turn.state.saw, Enum.map(turn.others, &{&1.id, &1.played})))
  end

  # Remembers the input it got.
  defmodule Hands do
    use Wyram.Ability, state: %{input: nil}
    @impl true
    def update(turn), do: put_in(turn.state.input, turn.input)
  end

  @box %{center: [0.0, 0.0, 0.0], size: [0.1, 0.5, 0.1], color: [200, 200, 200]}
  @arrow %Projectile{id: "test:arrow", boxes: [@box], gravity: 14.0, drag: 0.1}
  @archer {0.5, 0.0, 0.5}

  @area {-2..1, -1..0, -2..1}

  defp ground, do: TestTerrain.solid(fn {_, y, _} -> y < 0 end, @area)

  # A wall of three blocks between the archer and somebody ahead of it.
  defp walled do
    TestTerrain.solid(fn {x, y, z} -> y < 0 or (z == -5 and x in -2..2 and y < 3) end, @area)
  end

  defp body(position, abilities),
    do: %{State.new(%Body{}, abilities, position) | grounded: true, pitch: 0.0, yaw: 0.0}

  defp archer(settings \\ []) do
    bow = %Draw{seconds: 1.0, least_speed: 22.0, speed: 55.0, harm: 0.45}

    put_in(
      body(@archer, [struct!(Archer, settings), bow]).combat.weapon,
      %Weapon{id: "test:bow", projectile: @arrow}
    )
  end

  defp state(body, ability), do: Enum.find(body.abilities, &(&1.ability == ability)).state

  # One step of the world. The player gets this input, and the others none.
  defp step({entities, bodies}, terrain, input \\ Input.idle()) do
    entries = for {id, body} <- bodies, do: {id, body, if(id == "player", do: input)}
    {:ok, next} = Step.advance(entries, terrain)
    {entities, next} = Entities.advance(entities, bodies, next, terrain)
    Entities.launch(entities, next)
  end

  # The steps in which something was shot, and the world after that.
  defp shots(world, terrain, count, change \\ & &1) do
    Enum.flat_map_reduce(1..count, world, fn at, {before, bodies} ->
      {entities, _} = next = step({before, Map.update!(bodies, "player", change)}, terrain)
      {if(entities.next > before.next, do: [at], else: []), next}
    end)
  end

  defp world(archer, player),
    do: {Entities.new(1), %{"archer" => archer, "player" => body(player, [])}}

  describe "a creature that decides for itself" do
    defp decides(does, floor \\ ground()) do
      me = body(@archer, [%Mind{does: does}, %Hands{}])
      near = body({3.5, 0.0, 0.5}, [])
      far = body({-200.0, 0.0, 0.5}, [])
      bodies = %{"me" => me, "player" => near, "far" => far, "near" => body({2.0, 0, 0.5}, [])}
      {_, bodies} = step({Entities.new(1), bodies}, floor)
      bodies["me"]
    end

    test "sees who is near, the nearest first, and presses keys for its own abilities" do
      me = decides(&%{&1 | input: %{&1.input | kicking: true, yaw: 1.5, pitch: 0.25}})
      assert state(me, Mind).saw == [{"near", false}, {"player", true}]
      assert %{kicking: true, yaw: 1.5, pitch: 0.25, punching: false} = state(me, Hands).input
      assert {me.yaw, me.pitch} == {1.5, 0.25}
    end

    test "can't want what a player couldn't, or change anything else" do
      floor = ground()

      for wrong <- [
            &%{&1 | input: %{&1.input | forward: 5.0}},
            &%{&1 | input: %{&1.input | pitch: 3.0}},
            &%{&1 | input: %{&1.input | kicking: :yes}},
            &%{&1 | input: %{&1.input | jump_held: nil}},
            &%{&1 | input: nil},
            &Map.put(&1, :posture, :prone),
            &Map.put(&1, :creature, nil),
            fn _ -> :nothing end,
            fn _ -> raise "confused" end
          ] do
        log = capture_log(fn -> send(self(), {:me, decides(wrong, floor)}) end)
        assert log =~ "decide/1 failed"
        assert_received {:me, me}
        assert state(me, Hands).input == Input.idle()
      end
    end

    test "the first ability that wants something decides, and a player is never asked" do
      first = %Mind{does: & &1}
      runs = body(@archer, [first, %Archer{}, %Hands{}])
      {_, bodies} = step(world(runs, {0.5, 0.0, 6.5}), ground())
      assert state(bodies["archer"], Hands).input.yaw != 0.0

      asked = body(@archer, [%Mind{does: fn _ -> raise "asked" end}, %Hands{}])
      {_, bodies} = step({Entities.new(1), %{"player" => asked}}, ground())
      assert state(bodies["player"], Hands).input == Input.idle()
    end
  end

  describe "the archer" do
    test "turns to a player who comes near, draws and hits, over and over" do
      player = {10.5, 0.0, 8.5}
      {at, {_, bodies}} = shots(world(archer(), player), ground(), 300)
      assert [first | _] = at
      # A turn of about two radians, and then a whole draw.
      assert first > 55 + 20
      assert length(at) in 2..3
      assert Enum.all?(Enum.zip(at, tl(at)), fn {a, b} -> b - a >= 55 + 60 end)
      {yaw, _} = Vector.facing(Vector.sub(player, @archer))
      assert_in_delta bodies["archer"].yaw, yaw, 0.06
      assert {x, _, z} = bodies["player"].position
      assert x > 10.5 and z > 8.5
    end

    test "every distance up to its sight is hit" do
      floor = ground()

      for distance <- [2.0, 6.0, 12.0, 19.5] do
        world = world(archer(), {0.5, 0.0, 0.5 - distance})
        {at, {_, bodies}} = shots(world, floor, 110)
        assert [_ | _] = at, "no shot at #{distance}"
        {_, _, z} = bodies["player"].position
        assert z < 0.5 - distance - 0.01, "missed at #{distance}"
      end
    end

    test "a wall, a distance and moving on are cover" do
      assert {[], _} = shots(world(archer(), {0.5, 0.0, -9.5}), walled(), 200)
      assert {[], {_, bodies}} = shots(world(archer(), {0.5, 0.0, -20.0}), ground(), 200)
      assert bodies["archer"].yaw == 0.0

      # Walks to the side at 6 blocks a second.
      aside = fn body -> update_in(body.position, fn {x, y, z} -> {x + 0.12, y, z} end) end
      world = world(archer(), {-12.0, 0.0, -10.5})
      {[_ | _], {_, bodies}} = shots(world, ground(), 180, aside)
      assert elem(bodies["player"].position, 2) == -10.5
    end

    # Whether the line to somebody passes the wall, worked out apart from the archer.
    defp open?({x, y, z} = at) do
      crosses = if z < -5.0, do: 0.5 + (x - 0.5) * 5.5 / (0.5 - z), else: 100.0
      near = Vector.size(Vector.sub(at, @archer)) <= 20.0
      near and y < 1.0 and (crosses < -1.9 or crosses > 2.9)
    end

    test "never shoots without a whole draw at somebody it sees" do
      :rand.seed(:exsss, {3, 1, 4})
      terrain = walled()
      # Behind the wall, in the open, and out of sight.
      places = [{0.5, 0.0, -9.5}, {9.5, 0.0, -9.5}, {0.5, 0.0, 9.5}, {24.5, 0.0, 24.5}]

      {_, _, shots} =
        Enum.reduce(1..3000, {world(archer(rest: 0.2), hd(places)), 0, 0}, fn _,
                                                                              {{entities, bodies},
                                                                               seen, shots} ->
          bodies =
            if :rand.uniform(50) == 1,
              do: put_in(bodies["player"].position, Enum.random(places)),
              else: bodies

          open = open?(bodies["player"].position)
          {next, _} = after_step = step({entities, bodies}, terrain)
          shot = next.next - entities.next
          # What it sees counts from the next step on.
          assert shot == 0 or seen >= 55,
                 "#{seen} steps with #{inspect(bodies["player"].position)}"

          {after_step, if(open and shot == 0, do: seen + 1, else: 0), shots + shot}
        end)

      assert shots > 5
    end
  end
end
