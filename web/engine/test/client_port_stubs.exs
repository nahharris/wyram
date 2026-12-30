defmodule Popcorn.JS do
  @moduledoc false
  alias Wyram.Web.ClientPortTest.Stage
  def send(event), do: Stage.tell({:event, event})

  def run!(_code, %{packet: <<255, packet::binary>>}, timeout: :infinity),
    do: Stage.tell({:packet, JSON.decode!(packet)})
end

defmodule Jason do
  @moduledoc false
  defdelegate decode(bytes), to: JSON
  defdelegate encode!(term), to: JSON
end

defmodule Wyram.Engine.Native do
  @moduledoc "The one Wasm instance. A sample waits here for as long as the test keeps it."
  alias Wyram.Web.ClientPortTest.Stage

  def air_at(1, place) do
    Stage.tell({:air_at, self(), place})

    receive do
      :answer -> [1.0]
      :crash -> exit(:instance_lost)
    end
  end
end

defmodule Wyram.Engine.PluginManager do
  @moduledoc false
  for name <- ~w(blocks placeable world biome_names)a, do: def(unquote(name)(), do: %{})
  def collision, do: %{connecting: []}

  for name <-
        ~w(block_colors block_textures block_icons render_descriptors noncolliding
           refusing_hooks character_models character_poses weapons items tabs)a,
      do: def(unquote(name)(), do: [])
end

defmodule Wyram.Engine.WorldSave do
  @moduledoc false
  def notices(_world), do: []
  def read_time(_directory), do: nil
  def write_time(_directory, _time), do: :ok
end

defmodule Wyram.Engine.World do
  @moduledoc false
  def generation, do: %{resource: 1, bounds: {0, 511}}
  # Terrain that the instance has not made yet.
  def get_chunk_snapshots(_keys), do: Process.sleep(:infinity)
end

defmodule Wyram.Engine.Characters do
  @moduledoc false
  alias Wyram.Web.ClientPortTest.Stage
  def world_start, do: [0.5, 0.5]
  def latest, do: Stage.characters()
  def connect, do: :ok
  def acknowledge, do: :ok
  def input(packet), do: Stage.tell({:input, packet})
  def inventory(_seen), do: nil
  def use_hand(epoch, slot, aim), do: Stage.tell({:use_hand, epoch, slot, aim})
  def play_mode(mode), do: Stage.tell({:play_mode, mode})
end
