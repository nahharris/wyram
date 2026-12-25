defmodule TestProfileAddon do
  @moduledoc "Test-only package that depends on one whose builds differ by profile."
  use Wyram.Plugin
  catalog TestProfileAddon.BlockCatalog
end

defmodule TestProfileAddon.BlockCatalog do
  @moduledoc false
  use Wyram.Plugin.Catalog, kind: :block
  alias Wyram.Capability.Material

  defblock Stamp, id: "stamp" do
    template TestProfile.Blocks.Ledger
    capability %Material{color: {61, 92, 118}}, override: true
  end
end
