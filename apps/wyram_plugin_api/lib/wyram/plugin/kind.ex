defmodule Wyram.Plugin.Kind do
  @moduledoc "Supported content kinds and their generated declaration namespaces."
  alias Wyram.Plugin.DSL.Entry

  @namespaces %{
    block: "Blocks",
    biome: "Biomes",
    shaping: "Shaping",
    model: "Models",
    pose: "Poses",
    style: "Styles",
    projectile: "Projectiles",
    weapon: "Weapons",
    gadget: "Gadgets",
    item: "Items",
    tab: "Tabs",
    character: "Characters",
    worldgen: "WorldGen"
  }

  def kinds, do: Map.keys(@namespaces)
  def namespace(kind), do: Map.fetch!(@namespaces, kind)

  @doc false
  # What to tell the author of an old plugin.
  def removed_profile do
    "profiles no longer exist: declare the creature in defcharacter with :body and :abilities " <>
      "(see \"Bodies and abilities\" in docs/plugins.md)"
  end

  def validate!(:profile, env), do: Entry.error!(env, removed_profile())

  def validate!(kind, env) do
    if kind in kinds(),
      do: kind,
      else: Entry.error!(env, "unsupported catalog kind #{inspect(kind)}")
  end
end
