defmodule Wyram.Engine.Application do
  @moduledoc false
  use Application

  alias Wyram.Engine.{Characters, ClientPort, LiquidSimulation, PluginManager, Sky, World}
  alias Wyram.Web.{Core, SessionStore}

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

    # A new store in a running world would silently lose edits. End that session instead.
    with {:ok, pid} = result <-
           Supervisor.start_link(children, strategy: :one_for_one, max_restarts: 0) do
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
