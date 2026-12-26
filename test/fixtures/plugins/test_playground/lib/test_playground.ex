defmodule TestPlayground do
  @moduledoc "Blocks and creatures that only the playground has, next to those of the Wyram game."
  use Wyram.Plugin
  catalog TestPlayground.BlockCatalog
  catalog TestPlayground.Models
  catalog TestPlayground.Poses
  catalog TestPlayground.Characters
end

defmodule TestPlayground.BlockCatalog do
  @moduledoc false
  use Wyram.Plugin.Catalog, kind: :block
  alias Wyram.Capability.{Material, Surface}

  # Grappling hooks don't hold on it.
  defblock Smooth, id: "smooth" do
    capability %Material{color: {88, 132, 168}}
    capability %Surface{hooks: false}
  end
end
