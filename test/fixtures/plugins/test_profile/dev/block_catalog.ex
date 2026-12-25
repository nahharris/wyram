defmodule TestProfile.BlockCatalog do
  @moduledoc false
  use Wyram.Plugin.Catalog, kind: :block
  include TestProfile.ShippedBlocks
  include TestProfile.Dev.Blocks
end

defmodule TestProfile.Dev.Blocks do
  @moduledoc false
  use Wyram.Plugin.Catalog, kind: :block
  alias Wyram.Capability.Material

  defblock DevScaffold do
    capability %Material{color: {255, 0, 255}}
  end
end

defmodule TestProfile.Dev.Console do
  @moduledoc "Developer-only helper."

  def describe, do: "wyram-developer-only-marker"
end
