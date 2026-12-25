defmodule TestProfile.BlockCatalog do
  @moduledoc false
  use Wyram.Plugin.Catalog, kind: :block
  include TestProfile.ShippedBlocks
end
