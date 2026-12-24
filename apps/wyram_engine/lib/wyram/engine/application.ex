defmodule Wyram.Engine.Application do
  @moduledoc false
  use Application

  alias Wyram.Engine.{
    Characters,
    ClientPort,
    Control,
    LiquidSimulation,
    Paths,
    PluginManager,
    Sky,
    World
  }

  @impl true
  def start(_type, _args) do
    data_dir = Paths.data_dir()
    File.mkdir_p!(Path.join(data_dir, "plugins"))
    File.mkdir_p!(Path.join(data_dir, "worlds"))

    children = [
      {PluginManager, directory: Path.join(data_dir, "plugins")},
      {Registry, keys: :unique, name: Wyram.Engine.RegionRegistry},
      {Task.Supervisor, name: Wyram.Engine.StreamSupervisor},
      {World, []},
      {Sky, []},
      # Regions save while they stop, so everything they need starts before them.
      {DynamicSupervisor, strategy: :one_for_one, name: Wyram.Engine.RegionSupervisor},
      {LiquidSimulation, []},
      {Characters, []},
      ClientPort
    ]

    children =
      case System.get_env("WYRAM_CONTROL_PORT") do
        nil -> children
        port -> children ++ [{Control, directory: data_dir, port: String.to_integer(port)}]
      end

    Supervisor.start_link(children, strategy: :one_for_one, name: Wyram.Engine.Supervisor)
  end
end
