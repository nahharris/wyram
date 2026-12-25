defmodule Wyram.Remains do
  @moduledoc "What the past left on the land: the bones of the Crownbacks and the oldest trees."
  alias Wyram.{Crownbacks, StoneTrunks}

  def desert, do: Crownbacks.desert() ++ StoneTrunks.desert()
  def woodland, do: Crownbacks.woodland() ++ StoneTrunks.woodland()
end
