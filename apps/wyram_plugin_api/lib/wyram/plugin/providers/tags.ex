defmodule Wyram.Plugin.Providers.Tags do
  @moduledoc "Block labels. The linker resolves the names against plugin declarations."
  @behaviour Wyram.Plugin.Provider
  alias Wyram.Capability.Tags
  alias Wyram.Plugin.{Diagnostic, SourceLocation}

  @impl true
  def config_module, do: Tags
  @impl true
  def kinds, do: [:block]
  @impl true
  def config_schema, do: %{names: {:list, :string}}
  @impl true
  def owned_fields, do: %{tags: :exclusive}

  @impl true
  def validate(config, context) do
    with {:ok, _} <- lower(config, context), do: :ok
  end

  @impl true
  def lower(%Tags{names: names} = tags, context) when map_size(tags) == 2 do
    if valid?(names), do: {:ok, %{tags: names}}, else: invalid(context)
  end

  def lower(_, context), do: invalid(context)

  def valid?(names), do: is_list(names) and Enum.all?(names, &is_binary/1)

  defp invalid(context) do
    source = context[:source] || %SourceLocation{file: "<plugin>", line: 1}
    {:error, [Diagnostic.new!(:invalid_tags, "tags require a list of plugin:tag names", source)]}
  end
end
