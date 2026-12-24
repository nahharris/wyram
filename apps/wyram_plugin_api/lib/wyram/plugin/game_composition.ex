defmodule Wyram.Plugin.GameComposition do
  @moduledoc false
  alias Wyram.Character.Profile
  alias Wyram.Game.Config
  alias Wyram.Plugin.{ContentCompiler, Diagnostic}

  def compile(plugin, catalog, dependencies) do
    composition = plugin.game.__wyram_game__()

    unless composition.plugin == plugin.entry,
      do:
        throw(
          {:content_error,
           Diagnostic.new!(
             :game_ownership_mismatch,
             "game composition belongs to another plugin",
             composition.source
           )}
        )

    index = ContentCompiler.index(catalog, dependencies)
    entries = Enum.reject(composition.entries, &(&1.kind == :spawn)) |> Map.new(&{&1.kind, &1})
    player = selected(entries, :player, :character, plugin, index)
    spawns = Enum.filter(composition.entries, &(&1.kind == :spawn))

    characters = [
      %{player.data | id: "player"} | Enum.map(spawns, &instantiate_spawn(&1, plugin, index))
    ]

    models = characters |> Enum.map(& &1.model) |> selected_data(:model, index)
    poses = characters |> Enum.flat_map(&Map.values(&1.poses)) |> selected_data(:pose, index)
    palette = if Map.has_key?(entries, :palette), do: palette(entries.palette, plugin, index)

    worldgen =
      if Map.has_key?(entries, :worldgen),
        do: selected(entries, :worldgen, :worldgen, plugin, index).data

    {:ok,
     Config.new!(%{
       palette: palette,
       profile: player.data.profile || Profile.default(),
       models: models,
       poses: poses,
       characters: characters,
       worldgen: worldgen,
       spawn: Map.get(entries, :spawn_policy, %{value: :configured}).value
     })}
  rescue
    error ->
      {:error, Diagnostic.new!(:invalid_game_config, Exception.message(error), source(plugin))}
  catch
    {:content_error, diagnostic} -> {:error, diagnostic}
  end

  defp selected(entries, key, kind, plugin, index) do
    entry = Map.fetch!(entries, key)
    ContentCompiler.select(entry.value, kind, plugin, index, entry.source)
  end

  defp palette(entry, plugin, index) do
    Map.new(entry.value, fn {key, {:__wyram_module__, module}} ->
      {key, ContentCompiler.select(module, :block, plugin, index, entry.source).data}
    end)
  end

  defp instantiate_spawn(entry, plugin, index) do
    {module, options} = entry.value

    if not Keyword.keyword?(options) or
         length(options) != length(Enum.uniq(Keyword.keys(options))) or
         Keyword.keys(options) -- [:id, :position, :yaw, :pitch] != [],
       do: raise(ArgumentError, "spawn accepts only :id, :position, :yaw, and :pitch")

    character = ContentCompiler.select(module, :character, plugin, index, entry.source).data
    struct!(character, options)
  end

  # The data of these declarations, each once.
  defp selected_data(ids, kind, index) do
    records = for {_, %{kind: ^kind} = record} <- index, into: %{}, do: {record.id, record.data}
    ids |> Enum.uniq() |> Enum.map(&Map.fetch!(records, &1))
  end

  defp source(plugin),
    do: %Wyram.Plugin.SourceLocation{file: "mix.exs", line: 1, module: plugin.entry}
end
