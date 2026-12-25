# Run the desktop's own checks of the official world on the browser's engine and voxel operations.
# Everything but Popcorn is what the page runs. A port to Node carries the same bytes instead.
# From web/engine, after building the engine and the files for Node:
#   mix run --no-start --no-compile ../core/tests/world.exs open-sea kelp
# Each run has a world of its own, so several can run at once.
defmodule Wyram.Web.NodeCore do
  use GenServer

  def start_link(_), do: GenServer.start_link(__MODULE__, nil, name: Wyram.Web.Core)

  @impl true
  def init(nil) do
    {:ok,
     Port.open({:spawn_executable, System.find_executable("node")}, [
       :binary,
       :exit_status,
       {:packet, 4},
       args: [Path.join(__DIR__, "invoke.mjs")]
     ])}
  end

  @impl true
  def handle_call({op, args}, _from, port) do
    Port.command(port, [op, 0, args])

    receive do
      {^port, {:data, bytes}} -> {:reply, bytes, port}
      {^port, {:exit_status, status}} -> raise "Wasm exited during #{op} with status #{status}"
    end
  end
end

alias Wyram.Engine.{Characters, LiquidSimulation, PluginManager, Sky, World}

# The children of the page's session in their order, without the port to its client.
{:ok, _} =
  Supervisor.start_link(
    [
      Wyram.Web.SessionStore,
      PluginManager,
      Wyram.Web.NodeCore,
      {Registry, keys: :unique, name: Wyram.Engine.RegionRegistry},
      {Task.Supervisor, name: Wyram.Engine.StreamSupervisor},
      {World, []},
      {Sky, []},
      {DynamicSupervisor, strategy: :one_for_one, name: Wyram.Engine.RegionSupervisor},
      {LiquidSimulation, []},
      {Characters, []}
    ],
    strategy: :one_for_one
  )

names = System.argv()
if names == [], do: raise("Name at least one of scripts/test-*.exs")
scripts = Path.expand("../../../scripts", __DIR__)
for name <- names, do: Code.require_file("test-#{name}.exs", scripts)
