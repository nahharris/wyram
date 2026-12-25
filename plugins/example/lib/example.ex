defmodule Example do
  @moduledoc "An independently packaged content plugin."
  use Wyram.Plugin, tags: ["amber"]
  catalog Example.Blocks
  catalog Example.Biomes
  catalog Example.WorldGen
end
