# Run from web/engine with `elixir test/specs_test.exs`. It needs neither Mix nor Popcorn.
ExUnit.start()

defmodule Wyram.Web.SpecsTest do
  use ExUnit.Case, async: false

  @engine Path.expand("..", __DIR__)
  @sources Path.expand("../../../apps/wyram_engine/lib/wyram/engine", __DIR__)
  @desktop Path.join(@sources, "native.ex")
  # The browser starts a session and keeps its edits in its own way.
  @replaced ~w(application.ex paths.ex region_save.ex world_save.ex)
  # Windows process and timer calls. The browser has no counterpart to type.
  @desktop_only [prefer_process: 1, watch_process: 1, process_status: 1]

  setup_all do
    Code.put_compiler_option(:ignore_module_conflict, true)
    Code.require_file("prepare.exs", @engine)
    session = Path.wildcard(Path.join(@engine, "../session/lib/*.ex"))
    native = Path.join(@engine, "_build/engine/native.ex")
    core = Path.join(@engine, "lib/core.ex")

    compiled =
      ExUnit.CaptureIO.capture_io(:stderr, fn ->
        send(self(), {:compiled, Enum.flat_map([core, native | session], &Code.compile_file/1)})
      end)

    assert_received {:compiled, modules}
    # Only calls into modules this test leaves out may be unknown.
    refute compiled =~ ~r/undefined|unused|deprecated/ and
             not (compiled =~ ~r/Popcorn\.JS|Wyram\.Engine\.(Surfaces|ChunkData|WorldGenerator)/)

    {:ok, modules: Map.new(modules)}
  end

  defp specs(modules, module) do
    {:ok, specs} = Code.Typespec.fetch_specs(Map.fetch!(modules, module))

    for {{name, arity}, clauses} <- specs, into: %{} do
      text =
        Enum.map_join(clauses, " | ", &Macro.to_string(Code.Typespec.spec_to_quoted(name, &1)))

      {{name, arity}, text}
    end
  end

  defp sources(directory) do
    for path <- Path.wildcard(Path.join(directory, "**/*.ex")),
        do: Path.relative_to(path, directory)
  end

  test "every desktop module that the browser does not replace is built, in its own folder" do
    built = Path.join(@engine, "_build/engine")
    assert Enum.sort(sources(built)) == Enum.sort(sources(@sources) -- @replaced)

    # The adapters only know the modules on top.
    nested = Enum.filter(sources(@sources), &(Path.dirname(&1) != "."))
    assert "world_generator/earlier.ex" in nested

    for path <- nested,
        do: assert(File.read!(Path.join(built, path)) == File.read!(Path.join(@sources, path)))
  end

  # The modules exist only once setup has compiled them.
  defp functions(module), do: apply(module, :__info__, [:functions])

  # Read the desktop declarations as text. Compiling them would need the NIF toolchain.
  defp desktop_specs do
    {:defmodule, _, [_, [do: {:__block__, _, forms}]]} =
      Code.string_to_quoted!(File.read!(@desktop))

    for {:@, _, [{:spec, _, [{:"::", _, [{name, _, args}, _]}]}]} <- forms,
        do: {name, length(args)}
  end

  test "the shared bridge accepts a named operation and its positional arguments", %{
    modules: modules
  } do
    assert specs(modules, Wyram.Web.Core)[{:invoke, 2}] ==
             "invoke(String.t(), [term()]) :: term()"
  end

  test "the browser's voxel calls carry the desktop typespecs", %{modules: modules} do
    specs = specs(modules, Wyram.Engine.Native)

    expected = (desktop_specs() -- @desktop_only) |> Enum.sort()
    assert Enum.sort(Map.keys(specs)) == expected
    # The desktop module declares at least these today.
    assert {:generate_chunk, 7} in expected and {:sweep_bodies, 5} in expected

    assert specs[{:read_block, 4}] ==
             "read_block(binary(), non_neg_integer(), non_neg_integer(), non_neg_integer()) ::\n" <>
               "  {:ok, non_neg_integer()} | {:error, String.t()}"

    assert specs[{:immerse_bodies, 3}] =~ "[{{integer(), integer(), integer()}, binary()}]"
    assert specs[{:sweep_bodies, 5}] =~ "Surfaces.table()"
  end

  test "a generator is a number in the page's Wasm instance, never a reference", %{
    modules: modules
  } do
    specs = specs(modules, Wyram.Engine.Native)

    assert specs[{:air_at, 2}] ==
             "air_at(pos_integer(), {integer(), integer(), integer()}) :: [float()]"

    assert specs[{:raise_timer_resolution, 0}] == "raise_timer_resolution() :: nil"
    refute Enum.any?(Map.values(specs), &(&1 =~ "reference()"))
  end

  test "every function of the session adapters has a typespec", %{modules: modules} do
    for module <- [
          Wyram.Engine.Paths,
          Wyram.Engine.RegionSave,
          Wyram.Engine.WorldSave,
          Wyram.Web.SessionStore
        ] do
      # What `use GenServer` adds for the store.
      generated = [child_spec: 1, code_change: 3, handle_cast: 2, handle_info: 2, terminate: 2]
      public = (functions(module) -- generated) -- [init: 1, handle_call: 3]
      assert Enum.sort(Map.keys(specs(modules, module))) == Enum.sort(public), inspect(module)
    end
  end

  test "the temporary world offers no world selection or seed entry", %{modules: modules} do
    assert Enum.sort(functions(Wyram.Engine.WorldSave)) ==
             [
               new: 2,
               notices: 1,
               read_play_mode: 1,
               read_survival: 1,
               read_time: 1,
               write: 2,
               write_play_mode: 2,
               write_player: 3,
               write_time: 2
             ]

    assert specs(modules, Wyram.Engine.WorldSave)[{:read_time, 1}] ==
             "read_time(String.t()) :: number() | nil"
  end
end
