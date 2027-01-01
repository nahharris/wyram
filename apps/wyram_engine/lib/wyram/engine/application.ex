defmodule Wyram.Engine.Application do
  @moduledoc false
  use Application

  alias Wyram.Engine.Control, warn: false

  # Erase the whole expression, including its module reference, in a release.
  defmacrop session_children(children, directory) do
    if Mix.env() == :prod do
      children
    else
      quote do
        Control.attach(unquote(children), unquote(directory))
      end
    end
  end

  alias Wyram.Engine.{
    Characters,
    ClientPort,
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
      ClientPort,
      Wyram.Engine.Weathering
    ]

    Supervisor.start_link(session_children(children, data_dir),
      strategy: :one_for_one,
      name: Wyram.Engine.Supervisor
    )
  end
end
