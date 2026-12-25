defmodule Wyram.Web.Official do
  @moduledoc false
  alias Wyram.Engine.{Paths, WorldSave}

  def open do
    {:ok, registry} =
      Application.app_dir(:wyram_web, "priv/official.term")
      |> File.read!()
      |> :erlang.binary_to_term()
      |> Wyram.Plugin.SharedParts.unpack()

    world = %{
      name: "default",
      directory: Paths.data_dir(),
      metadata: WorldSave.new(registry, registry.worldgen.seed),
      saved: nil,
      refused: []
    }

    :persistent_term.put({__MODULE__, :world}, world)
    {:ok, Map.put(registry, :world, :persistent_term.get({__MODULE__, :world}))}
  end
end
