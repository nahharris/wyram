defmodule Wyram.Engine.Application do
  @moduledoc false
  use Application

  alias Wyram.Engine.{Characters, ClientPort, LiquidSimulation, PluginManager, Sky, World}
  alias Wyram.Web.{Core, Lifetime, SessionStore}

  @impl true
  def start(_type, _args) do
    children = [
      SessionStore,
      PluginManager,
      Core,
      {Registry, keys: :unique, name: Wyram.Engine.RegionRegistry},
      {Task.Supervisor, name: Wyram.Engine.StreamSupervisor},
      {World, []},
      {Sky, []},
      {DynamicSupervisor, strategy: :one_for_one, name: Wyram.Engine.RegionSupervisor},
      {LiquidSimulation, []},
      {Characters, []},
      ClientPort
    ]

    # A new store or Wasm instance in a running world would silently lose edits, and the
    # page's client cannot take a second catalog. End the session with any of them. The
    # other processes restart as on desktop.
    with {:ok, pid} = result <- Lifetime.start_link(children, [SessionStore, Core, ClientPort]) do
      spawn(fn ->
        ref = Process.monitor(pid)

        receive do
          {:DOWN, ^ref, :process, ^pid, _} -> Popcorn.JS.send(:engine_stopped)
        end
      end)

      result
    end
  end
end
