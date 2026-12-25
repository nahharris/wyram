defmodule Wyram.Remains do
  @moduledoc "What the past left in every realm: the bones of the Crownbacks and the oldest trees."
  alias Wyram.{Crownbacks, GiantTrees, StoneTrunks}

  def desert, do: Crownbacks.desert() ++ StoneTrunks.desert()
  def woodland, do: Crownbacks.woodland() ++ StoneTrunks.woodland() ++ GiantTrees.woodland()
  def underworld, do: Crownbacks.underworld()
  def ocean, do: Crownbacks.ocean()
  def skies, do: Crownbacks.skies()
end
