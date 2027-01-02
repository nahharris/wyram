defmodule Wyram.Blocks.Weather do
  @moduledoc "Distinct deposited and laid covers let the weather leave a dwarf's work alone."
  use Wyram.Plugin.Catalog, kind: :block
  import Wyram.Blocks.SurfaceArt
  alias Wyram.Capability.{Collision, Geometry, Material, Surface}

  flora(SnowCover, :carpet, {213, 228, 244}, {246, 249, 255})
  flora(ThawingSnow, :carpet, {178, 201, 218}, {225, 239, 251})
  flora(LaidSnow, :carpet, {213, 228, 244}, {246, 249, 255})
  flora(BlownAsh, :carpet, {70, 62, 68}, {154, 135, 131})
  flora(LaidAsh, :carpet, {70, 62, 68}, {154, 135, 131})
  flora(BlownSand, :carpet, {194, 131, 78}, {250, 209, 133})
  flora(LaidSand, :carpet, {194, 131, 78}, {250, 209, 133})
  flora(Puddle, :carpet, {51, 100, 139}, {151, 210, 228})

  flora(FormingIce, :carpet, {133, 194, 214}, {223, 251, 255})
  flora(FrozenPuddle, :carpet, {124, 172, 202}, {231, 249, 255})
  terrain(LakeIce, :ice, {117, 175, 208}, {235, 250, 255})
  terrain(CrackedIce, :cracked_ice, {111, 155, 179}, {26, 51, 74})

  defblock StormFire do
    capability %Geometry{shape: %Wyram.Shape.GroundCover{}}
    capability %Collision{shape: :none}
    capability %Surface{hooks: false}
    capability %Material{color: {255, 114, 25}, mode: :emissive}
  end

  defblock RainCatcher do
    template Wyram.Blocks.Solid
    capability %Material{color: {112, 79, 55}}, override: true
  end

  defblock FilledCatcher do
    template Wyram.Blocks.Solid
    capability %Material{color: {65, 129, 166}}, override: true
  end
end
