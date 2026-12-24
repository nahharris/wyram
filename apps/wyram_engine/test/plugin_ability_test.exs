defmodule Wyram.Engine.PluginAbilityTest do
  # Installs a packaged plugin whose creatures have their own abilities, and moves them. Its
  # modules are loaded into this VM, as in the game.
  use ExUnit.Case, async: false
  import ExUnit.CaptureLog
  alias Wyram.Ability.{Jump, Walk}
  alias Wyram.Character.{Input, State, Step}
  alias Wyram.Engine.{Native, PluginCatalog, PluginManager}

  @package Path.expand("../../../dist/test_creature.wyrplug", __DIR__)
  @drawn Path.expand("../../../native/crates/wyram_client/src/fixtures/gecko.json", __DIR__)

  setup do
    assert File.exists?(@package),
           "run scripts/pack-plugin.ps1 -Name test_creature first, as `mise run test` does"

    Process.flag(:trap_exit, true)
    on_exit(&unload/0)
  end

  test "a packaged plugin with its own abilities installs and loads" do
    creatures = creatures()

    assert [%{__struct__: TestCreature.Cling, speed: 2.0}, %Jump{}, %Walk{}] =
             creatures["player"].abilities

    assert [%{__struct__: TestCreature.Cling, speed: 4.0} | _] = creatures["squirrel"].abilities
  end

  test "a package can use every built-in ability, also one the game has not used yet" do
    {:ok, modules} = :application.get_key(:wyram_plugin_api, :modules)
    built_in = Enum.filter(modules, &Wyram.Ability.ability?/1)
    assert Wyram.Ability.Hang in built_in

    for ability <- built_in do
      :code.purge(ability)
      :code.delete(ability)
    end

    assert :ok = PluginManager.ensure_catalog_schema_modules()
    assert Enum.reject(built_in, &:code.is_loaded/1) == []
  end

  describe "a creature with an ability of its plugin" do
    # Solid ground up to x = 2, a pit behind it, and a roof two blocks above the ground.
    @hold %{Input.idle() | right: 1.0, jump: true}

    test "crosses a pit along the ceiling, where built-in abilities let it fall" do
      gecko = creatures()["player"]
      cave = terrain(fn {x, y, _} -> (y < 0 and x < 2) or y == 2 or x == 8 end)

      crossing = gecko |> trace(@hold, cave, 250) |> Enum.drop_while(&(&1.action == nil))
      assert %{kind: :cling} = State.snapshot(hd(crossing)).action
      assert elem(hd(crossing).position, 0) < 2.0
      assert Enum.all?(crossing, &(&1.mode == :cling))
      # The body is 0.6 blocks tall and hangs from the roof at 2.0. It takes hold up to 0.1 blocks
      # below and pulls itself up in at most five steps.
      heights = crossing |> Enum.drop(5) |> Enum.map(&elem(&1.position, 1))
      assert {low, high} = Enum.min_max(heights)
      assert_in_delta low, 1.4, 1.0e-6
      assert_in_delta high, 1.4, 1.0e-6
      # The wall at x = 8 stops it, half its width away.
      assert_in_delta elem(List.last(crossing).position, 0), 7.7, 1.0e-6

      plain = %{gecko | abilities: tl(gecko.abilities)}
      assert elem(List.last(trace(plain, @hold, cave, 60)).position, 1) < -1.0
    end

    test "walks and jumps with built-in abilities as well" do
      ground = terrain(fn {_, y, _} -> y < 0 end)
      gecko = creatures()["player"]

      walking = List.last(trace(gecko, %{@hold | jump: false}, ground, 25))
      assert walking.mode == :walk
      assert_in_delta elem(walking.velocity, 0), 5.0, 1.0e-9

      jumping = trace(gecko, @hold, ground, 50)
      assert Enum.max(Enum.map(jumping, &elem(&1.position, 1))) > 1.0
      assert Enum.all?(jumping, &(&1.action == nil))
    end

    test "shows the pose of its plugin while it clings, and a standard one otherwise" do
      {:ok, manager} = @package |> File.read!() |> install()
      creatures = Map.new(PluginManager.character_definitions(manager), &{&1.id, &1})
      assert [%{id: "test_creature:cling"} = pose] = PluginManager.character_poses(manager)

      cave = terrain(fn {_, y, _} -> y < 0 or y == 2 end)
      steps = trace(creatures["player"], @hold, cave, 50)
      {before, clinging} = Enum.split_while(steps, &(&1.action == nil))
      assert Enum.all?(before, &(State.snapshot(&1).pose == nil))
      assert %{id: id, elapsed: elapsed} = State.snapshot(List.last(clinging)).pose
      assert id == pose.id
      assert_in_delta elapsed, 0.02 * (length(clinging) - 1), 1.0e-9

      # The squirrel uses the same ability, but its plugin gave it no pose.
      squirrel = List.last(trace(creatures["squirrel"], @hold, cave, 50))
      assert squirrel.action.kind == :cling
      assert State.snapshot(squirrel).pose == nil

      # The client tests draw exactly this. After a change, export it as docs/testing.md says.
      sent = %{models: PluginManager.character_models(manager), poses: [pose]}

      assert sent |> Jason.encode!() |> Jason.decode!() ==
               @drawn |> File.read!() |> Jason.decode!()
    end

    test "follows its settings where the ceiling ends" do
      creatures = creatures()
      ledge = terrain(fn {x, y, _} -> (y < 0 and x < 2) or (y == 2 and x < 5) end)

      stopped = List.last(trace(creatures["player"], @hold, ledge, 250))
      assert_in_delta elem(stopped.position, 1), 1.4, 1.0e-6
      # Some part of the body is still below the roof, which ends at x = 5.
      assert_in_delta elem(stopped.position, 0), 5.3, 0.05

      fallen = List.last(trace(creatures["squirrel"], @hold, ledge, 120))
      assert elem(fallen.position, 0) > 5.3
      assert elem(fallen.position, 1) < 0.0
    end

    test "falls when it lets go, and when the ceiling is gone" do
      cave = terrain(fn {_, y, _} -> y < 0 or y == 2 end)
      open = terrain(fn {_, y, _} -> y < 0 end)
      clinging = List.last(trace(creatures()["player"], @hold, cave, 50))
      assert clinging.action.kind == :cling

      for {input, terrain} <- [{%{@hold | jump: false}, cave}, {@hold, open}] do
        landed = clinging |> trace(input, terrain, 40) |> Enum.find(& &1.grounded)
        assert_in_delta elem(landed.position, 1), 0.0, 1.0e-6
        assert landed.action == nil
      end
    end
  end

  test "an ability that fails ends its own action, while the others keep moving" do
    creatures = creatures()
    cave = terrain(fn {_, y, _} -> y < 0 or y == 2 end)
    input = %{@hold | rolling: true}
    alone = trace(creatures["player"], input, cave, 60)

    for {id, problem} <- [{"glitch", "slipped"}, {"muddle", "invalid"}] do
      start = Map.new(["player", id], &{&1, stand(creatures[&1])})

      {steps, log} =
        with_log(fn ->
          Enum.scan(1..60, start, fn _, bodies ->
            entries = for {id, body} <- bodies, do: {id, body, input}
            {:ok, bodies} = Step.advance(entries, cave)
            bodies
          end)
        end)

      assert log =~ "TestCreature.Glitch.move/1 failed"
      assert log =~ problem

      failing = Enum.map(steps, & &1[id])
      assert %{kind: :rise} = hd(failing).action
      ended = failing |> Enum.drop_while(&(&1.action != nil)) |> hd()
      assert ended.action == nil
      # Walk takes over in the same step.
      assert elem(ended.velocity, 0) > 0.0

      assert Enum.map(steps, &State.snapshot(&1["player"])) == Enum.map(alone, &State.snapshot/1)
    end
  end

  describe "an installed package" do
    test "a crash in check/1 names the ability and leaves the running game alone" do
      manager = Process.whereis(PluginManager)
      versions = PluginManager.plugin_versions()
      blocks = PluginManager.blocks()
      package = change_cling(fn _ -> %{__struct__: TestCreature.Glitch, bug: :check} end)

      assert {:error, {:invalid_ability, reason}} = install(package)
      assert reason =~ "TestCreature.Glitch.check/1"
      assert reason =~ "slipped during validation"
      assert loaded() == []
      assert Process.whereis(PluginManager) == manager
      assert PluginManager.plugin_versions() == versions
      assert PluginManager.blocks() == blocks
      assert Map.has_key?(creatures(), "player")
    end

    test "whose own ability has wrong settings is refused, and its code is unloaded" do
      for {change, message} <- [
            {&%{&1 | speed: 500.0},
             "TestCreature.Cling: speed must be a number from 0.1 to 10.0"},
            {&%{&1 | at_edge: :stand}, "TestCreature.Cling: at_edge must be one of"},
            {&Map.put(&1, :extra, 1), "its settings don't match this version of the module"},
            {&%{&1 | __struct__: TestCreature.Models}, "TestCreature.Models is not an ability"}
          ] do
        package = change_cling(change)
        assert {:error, {:invalid_ability, reason}} = install(package)
        assert reason =~ message
        assert loaded() == []
      end
    end

    test "with a wrong catalog is refused before its code is loaded" do
      for change <- [
            # An ability that neither Wyram nor the plugin has.
            &%{&1 | __struct__: Enum},
            fn _ -> %Walk{walk_speed: -1.0} end,
            fn _ -> :cling end
          ] do
        assert {:error, reason} = change |> change_cling() |> install()
        assert reason == :invalid_content_catalog
        assert loaded() == []
      end
    end
  end

  # The creatures of the installed plugin by their ID in the game.
  defp creatures do
    {:ok, manager} = @package |> File.read!() |> install()
    Map.new(PluginManager.character_definitions(manager), &{&1.id, &1})
  end

  defp install(package) do
    directory =
      Path.join(System.tmp_dir!(), "wyram-ability-#{System.unique_integer([:positive])}")

    plugins = Path.join(directory, "plugins")
    File.mkdir_p!(plugins)
    File.write!(Path.join(plugins, "test_creature.wyrplug"), package)
    on_exit(fn -> File.rm_rf(directory) end)
    PluginManager.start_link(directory: plugins, name: nil)
  end

  defp unload do
    for module <- loaded() do
      :code.delete(module)
      :code.purge(module)
    end
  end

  defp loaded do
    for {module, _} <- :code.all_loaded(),
        String.starts_with?(Atom.to_string(module), "Elixir.TestCreature"),
        do: module
  end

  # A package that is consistent in itself, but whose creatures have another ability than the
  # compiler accepted.
  defp change_cling(change) do
    {:ok, files} = :zip.extract(@package |> File.read!(), [:memory])
    files = Map.new(files)
    artifact = :erlang.binary_to_term(files[~c"catalog.term"])

    creature = fn creature ->
      abilities =
        Enum.map(creature.abilities, fn
          %{__struct__: TestCreature.Cling} = cling -> change.(cling)
          other -> other
        end)

      %{creature | abilities: abilities}
    end

    content =
      Enum.map(artifact.catalog.content, fn
        %{kind: :character} = record -> %{record | data: creature.(record.data)}
        record -> record
      end)

    game = Map.update!(artifact.catalog.game, :characters, &Enum.map(&1, creature))
    interface = %{artifact.interface | compiled_content: content, compiled_game: game}

    bytes =
      :erlang.term_to_binary(%{
        artifact
        | catalog: %{artifact.catalog | content: content, game: game},
          interface: interface,
          interface_fingerprint: PluginCatalog.interface_fingerprint(interface)
      })

    hash = :crypto.hash(:sha256, bytes) |> Base.encode16(case: :lower)

    manifest =
      files[~c"manifest.json"] |> Jason.decode!() |> Map.put("catalog_sha256", hash)

    files =
      Map.merge(files, %{~c"catalog.term" => bytes, ~c"manifest.json" => Jason.encode!(manifest)})

    {:ok, {_, package}} = :zip.create(~c"test_creature.wyrplug", Map.to_list(files), [:memory])
    package
  end

  defp stand(definition),
    do: %{State.new(%{definition | position: {0.5, 0.0, 0.5}}) | grounded: true}

  defp trace(%State{} = body, input, terrain, steps) do
    Enum.scan(1..steps, body, fn _, body ->
      {:ok, %{"it" => next}} = Step.advance([{"it", body, input}], terrain)
      next
    end)
  end

  defp trace(definition, input, terrain, steps),
    do: definition |> stand() |> trace(input, terrain, steps)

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
