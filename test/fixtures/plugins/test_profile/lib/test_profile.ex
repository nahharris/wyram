defmodule TestProfile do
  @moduledoc "Test-only package whose development build carries code a production build must leave out."
  use Wyram.Plugin
  catalog TestProfile.BlockCatalog
end

defmodule TestProfile.ShippedBlocks do
  @moduledoc false
  use Wyram.Plugin.Catalog, kind: :block
  alias Wyram.Capability.Material

  defblock Ledger, id: "ledger" do
    capability %Material{color: {118, 92, 61}}
  end
end

defmodule TestProfile.Tuning do
  @moduledoc "Ships in both builds. Only the development build has the probe."

  def shipped, do: :ledger

  if Mix.env() != :prod do
    def development_probe, do: "wyram-developer-only-marker"
  end
end
