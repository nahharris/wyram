defmodule Wyram.Plugin.ContentCompiler do
  @moduledoc false
  alias Wyram.Ability
  alias Wyram.Block.{Icon, Ref, Submerged}
  alias Wyram.Character.{Body, Definition, Gadget, Model, Pose, Style, Weapon}
  alias Wyram.Entity.Projectile
  alias Wyram.Item
  alias Wyram.Plugin.{Content, Diagnostic, Kind}
  alias Wyram.Plugin.DSL.StructLiteral
  alias Wyram.WorldGen.{Air, Biome, Carver, Caverns, Clouds, Config, Cover, Feature, Field}
  alias Wyram.WorldGen.{Grove, Hall, Islands, Part, Realms, Rooms, Sealed, Structure, Terrain}
  alias Wyram.WorldGen.Weather

  @schemas [Air, Body, Feature, Field, Carver, Caverns, Clouds, Cover, Grove, Hall, Islands] ++
             [Part, Realms, Rooms, Sealed, Structure, Terrain, Weather]
  # The settings of a grove that list blocks.
  @block_lists [:fringe, :floor, :beds, :local]
  @character_blocks [:food, :drink, :burn]
  @block_fields @character_blocks ++
                  [:surface, :soil, :rock, :water, :block, :accent, :root, :branch, :trail] ++
                  [:sprout, :lantern] ++ @block_lists

  def compile(plugin, declarations, catalog, dependencies) do
    with :ok <- unique(declarations), :ok <- validate_members(declarations, plugin) do
      state = %{
        plugin: plugin,
        index: index(catalog, dependencies),
        ability_modules: ability_modules(plugin, dependencies),
        compiled: %{},
        authored: %{}
      }

      authored =
        Map.new(declarations, &{Atom.to_string(&1.module), Map.put(&1, :plugin_id, plugin.id)})

      state = %{state | authored: authored}

      state =
        Enum.reduce(Enum.sort(Map.keys(authored)), state, fn name, state ->
          {_record, state} = lower(name, state, [])
          state
        end)

      records = state.compiled |> Map.values() |> Enum.sort_by(&{&1.kind, &1.id})
      check_items!(records, catalog.blocks, declarations)
      {:ok, records}
    end
  catch
    {:content_error, diagnostic} -> {:error, diagnostic}
  end

  # What a player can carry has one name each. Only declarations of one plugin can clash.
  defp check_items!(records, blocks, declarations) do
    declared = for %{kind: :item, data: item} <- records, do: item
    others = for %{kind: kind, id: id} <- records, kind in [:weapon, :gadget], do: {kind, id}
    blocks = Enum.map(blocks, &{:block, block_record(&1).id})

    with {:error, {id, message}} <- Item.complete(declared, blocks ++ others) do
      record = Enum.find(records, &(&1.id == id and &1.kind in [:item, :weapon, :gadget]))
      declaration = Enum.find(declarations, &(Atom.to_string(&1.module) == record.module))
      fail(:invalid_content_configuration, message, declaration.source)
    end
  end

  def index(catalog, dependencies) do
    dependencies =
      Enum.flat_map(dependencies, fn {_id, %{plugin: interface}} ->
        Enum.flat_map(interface.plugins, fn owner ->
          blocks = Enum.filter(owner.declarations, &(&1.role == :registered))
          Enum.map(blocks, &block_record/1) ++ Map.get(owner, :compiled_content, [])
        end)
      end)

    own = Enum.map(catalog.blocks, &block_record/1) ++ Map.get(catalog, :content, [])
    Map.new(dependencies ++ own, &{module_name(&1.module), &1})
  end

  def select(module, kind, plugin, index, source) do
    name = module_name(module)

    case Map.fetch(index, name) do
      {:ok, record} ->
        check_reference!(record, kind, plugin, source)

      :error ->
        fail(:unresolved_content_reference, "unresolved #{kind} reference #{name}", source)
    end
  end

  defp unique(declarations) do
    modules =
      Enum.frequencies_by(declarations, & &1.module)
      |> Enum.find(fn {_key, count} -> count > 1 end)

    repeated =
      declarations
      |> Enum.frequencies_by(&{&1.kind, &1.local_id})
      |> Enum.find(fn {_key, count} -> count > 1 end)

    case {modules, repeated} do
      {{module, _}, _} ->
        declaration = Enum.find(declarations, &(&1.module == module))

        {:error,
         Diagnostic.new!(
           :duplicate_content_module,
           "duplicate content module #{inspect(module)}",
           declaration.source
         )}

      {nil, {{kind, id}, _}} ->
        declaration = Enum.find(declarations, &(&1.kind == kind and &1.local_id == id))

        {:error,
         Diagnostic.new!(
           :duplicate_content_id,
           "duplicate #{kind} id #{inspect(id)}",
           declaration.source
         )}

      {nil, nil} ->
        :ok
    end
  end

  defp validate_members(declarations, plugin) do
    Enum.each(declarations, fn declaration ->
      unless declaration.module in plugin.modules,
        do:
          fail(
            :module_ownership_mismatch,
            "generated content module is outside this compiled application",
            declaration.source
          )

      expected = Map.take(declaration, [:plugin, :module, :kind, :local_id])

      unless Code.ensure_loaded?(declaration.module) and
               function_exported?(declaration.module, :__wyram_content__, 0) and
               declaration.module.__wyram_content__() == expected,
             do:
               fail(
                 :content_marker_mismatch,
                 "generated content module does not match its declaration",
                 declaration.source
               )
    end)

    :ok
  end

  defp lower(name, state, active) do
    cond do
      Map.has_key?(state.compiled, name) ->
        {state.compiled[name], state}

      Map.has_key?(state.index, name) ->
        {state.index[name], state}

      name in active ->
        fail(
          :content_reference_cycle,
          "content reference cycle at #{name}",
          state.authored[name].source
        )

      true ->
        lower_authored(name, state, active)
    end
  end

  defp lower_authored(name, state, active) do
    declaration = state.authored[name]

    if declaration.kind == :character and is_map_key(declaration.data, :profile),
      do: raise(ArgumentError, Kind.removed_profile())

    {fields, state, references} =
      materialize(declaration.data, state, [name | active], declaration.source)

    data = build(declaration, fields, state.plugin)

    record = %{
      id: state.plugin.id <> ":" <> declaration.local_id,
      plugin_id: state.plugin.id,
      local_id: declaration.local_id,
      module: name,
      kind: declaration.kind,
      data: data,
      # The game and an add-on may compile this interface in separate VMs.
      # Traversal order of a large map must not affect its fingerprint.
      references: references |> Enum.uniq() |> Enum.sort_by(&{&1.kind, &1.id})
    }

    unless Content.valid_record?(record),
      do:
        fail(
          :invalid_content_configuration,
          "invalid compiled #{declaration.kind} configuration",
          declaration.source
        )

    {record, %{state | compiled: Map.put(state.compiled, name, record)}}
  rescue
    error ->
      declaration = state.authored[name]

      fail(
        :invalid_content_configuration,
        "invalid #{declaration.kind} #{name}: #{Exception.message(error)}",
        declaration.source
      )
  end

  defp materialize(%StructLiteral{module: module, fields: fields}, state, active, source) do
    unless module in @schemas,
      do:
        fail(
          :invalid_content_configuration,
          "unsupported configuration struct #{inspect(module)}",
          source
        )

    {fields, state, references} = materialize(fields, state, active, source)
    {module.new!(fields), state, references}
  end

  defp materialize(value, state, active, source) when is_map(value) do
    Enum.reduce(value, {%{}, state, []}, fn {key, value}, {values, state, refs} ->
      {value, state, more} = field(key, value, state, active, source)
      {Map.put(values, key, value), state, refs ++ more}
    end)
  end

  defp materialize(values, state, active, source) when is_list(values) do
    Enum.reduce(values, {[], state, []}, fn value, {values, state, refs} ->
      {value, state, more} = materialize(value, state, active, source)
      {values ++ [value], state, refs ++ more}
    end)
  end

  defp materialize({:__wyram_module__, module}, _state, _active, source),
    do:
      fail(
        :content_reference_kind_mismatch,
        "module #{inspect(module)} is not valid in this field",
        source
      )

  defp materialize(value, state, _active, _source), do: {value, state, []}

  defp field(:structures, {{:__wyram_module__, module}, function}, state, active, source)
       when is_atom(function) do
    unless module in state.plugin.modules and Code.ensure_loaded?(module) and
             function_exported?(module, function, 0) do
      fail(
        :invalid_content_builder,
        "structure builder must be an owned module exporting #{function}/0",
        source
      )
    end

    {structures, state, refs} =
      module |> apply(function, []) |> structure_literals() |> materialize(state, active, source)

    {Enum.map(structures, &Structure.compact/1), state, refs}
  end

  defp field(key, {:__wyram_module__, module}, state, active, source) do
    reference(module, expected_kind(key, source), state, active, source)
  end

  # Two blocks, which may come from different plugins.
  defp field(key, %StructLiteral{module: Submerged, fields: fields}, state, active, source)
       when key in [:block, :accent] do
    {fields, state, references} =
      Enum.reduce(fields, {%{}, state, []}, fn {name, block}, {fields, state, refs} ->
        {block, state, more} = field(:block, block, state, active, source)
        {Map.put(fields, name, block), state, refs ++ more}
      end)

    {Submerged.new!(fields), state, references}
  end

  defp field(key, values, state, active, source) when key in @block_lists and is_list(values) do
    Enum.reduce(values, {[], state, []}, fn value, {values, state, refs} ->
      {value, state, more} = field(key, value, state, active, source)
      {values ++ [value], state, refs ++ more}
    end)
  end

  defp field(:biomes, values, state, active, source) when is_list(values) do
    Enum.reduce(values, {[], state, []}, fn
      {:__wyram_module__, module}, {values, state, refs} ->
        {value, state, more} = reference(module, :biome, state, active, source)
        {values ++ [value], state, refs ++ more}

      _value, _acc ->
        fail(:content_reference_kind_mismatch, "biomes require named biome references", source)
    end)
  end

  defp field(:poses, poses, state, active, source) when is_map(poses) do
    Enum.reduce(poses, {%{}, state, []}, fn
      {name, {:__wyram_module__, module}}, {values, state, refs} when is_atom(name) ->
        {value, state, more} = reference(module, :pose, state, active, source)
        {Map.put(values, Atom.to_string(name), value), state, refs ++ more}

      {name, _}, _acc ->
        fail(
          :content_reference_kind_mismatch,
          "poses require a named pose declaration for #{inspect(name)}",
          source
        )
    end)
  end

  defp field(:abilities, values, state, active, source) when is_list(values) do
    Enum.reduce(values, {[], state, []}, fn
      %StructLiteral{} = literal, {values, state, refs} ->
        {ability, state, more} = ability(literal, state, active, source)
        {values ++ [ability], state, refs ++ more}

      other, _acc ->
        raise ArgumentError, "#{inspect(other)} is not an ability"
    end)
  end

  defp field(:look, %StructLiteral{module: Icon, fields: fields}, state, _active, _source) do
    case Icon.pack(struct!(Icon, fields)) do
      {:ok, pixels} -> {pixels, state, []}
      {:error, message} -> raise ArgumentError, message
    end
  end

  defp field(:traits, values, state, active, source) when is_list(values) do
    Enum.reduce(values, {[], state, []}, fn value, {values, state, refs} ->
      {trait, state, more} = trait(value, state, active, source)
      {values ++ [trait], state, refs ++ more}
    end)
  end

  defp field(key, value, _state, _active, source)
       when key in [:model, :style, :projectile, :weapon, :gadget] or
              (key in @block_fields and not is_nil(value)),
       do:
         fail(
           :content_reference_kind_mismatch,
           "#{key} requires a named declaration reference",
           source
         )

  defp field(_key, value, state, active, source), do: materialize(value, state, active, source)

  # Feed generated data through the same ownership and schema checks as literal parts.
  defp structure_literals(values) when is_list(values),
    do: Enum.map(values, &structure_literals/1)

  defp structure_literals(%Structure{} = structure) do
    fields =
      structure
      |> Map.from_struct()
      |> Map.update!(:parts, &structure_literals/1)
      |> Map.update!(:alternatives, &structure_literals/1)
      |> Map.update!(:hall, &hall_literal/1)
      |> Map.update!(:sprout, &block_literal/1)

    %StructLiteral{module: Structure, fields: fields}
  end

  defp structure_literals(%Part{} = part) do
    fields = Map.from_struct(%{part | block: block_literal(part.block)})
    %StructLiteral{module: Part, fields: fields}
  end

  defp hall_literal(%Hall{} = hall),
    do: %StructLiteral{module: Hall, fields: Map.from_struct(hall)}

  defp hall_literal(other), do: other

  defp block_literal(nil), do: nil

  defp block_literal(%Submerged{block: block, liquid: liquid}) do
    fields = %{block: block_literal(block), liquid: block_literal(liquid)}
    %StructLiteral{module: Submerged, fields: fields}
  end

  defp block_literal(module), do: {:__wyram_module__, module}

  # An ability can use another one, which is then one of its settings.
  defp ability(%StructLiteral{module: module, fields: fields}, state, active, source) do
    check_ability_owner!(module, state, source)

    {fields, {state, refs}} =
      Enum.map_reduce(fields, {state, []}, fn
        {key, %StructLiteral{} = literal}, {state, refs} ->
          {ability, state, more} = ability(literal, state, active, source)
          {{key, ability}, {state, refs ++ more}}

        {key, value}, {state, refs} ->
          {value, state, more} = field(key, value, state, active, source)
          {{key, value}, {state, refs ++ more}}
      end)

    {Ability.new!(module, Map.new(fields)), state, refs}
  end

  # A trait names one declaration of one kind, and keeps its ID.
  defp trait(%StructLiteral{module: module, fields: fields}, state, active, source) do
    kind = Item.target_kind(module)
    if is_nil(kind), do: raise(ArgumentError, "#{inspect(module)} is not one of #{Item.names()}")

    case Map.to_list(fields) do
      [{^kind, {:__wyram_module__, target}}] ->
        {_data, state, [named] = references} = reference(target, kind, state, active, source)
        {struct!(module, [{kind, named.id}]), state, references}

      _ ->
        raise ArgumentError, "#{inspect(module)} takes only #{kind}: with the name of a #{kind}"
    end
  end

  defp trait(other, _state, _active, _source),
    do: raise(ArgumentError, "#{inspect(other)} is not one of #{Item.names()}")

  # An installed plugin only gets the modules of itself and its direct dependencies.
  defp ability_modules(plugin, dependencies) do
    theirs = Enum.flat_map(dependencies, fn {_id, %{plugin: interface}} -> interface.modules end)
    MapSet.new(plugin.modules ++ theirs, &module_name/1)
  end

  defp check_ability_owner!(module, state, source) do
    unless match?(["Wyram", "Ability" | _], Module.split(module)) or
             MapSet.member?(state.ability_modules, module_name(module)),
           do:
             fail(
               :undeclared_content_dependency,
               "ability #{inspect(module)} must belong to this plugin or a direct plugin dependency",
               source
             )
  end

  defp expected_kind(key, _source) when key in @block_fields, do: :block

  defp expected_kind(key, _source) when key in [:model, :style, :projectile, :weapon, :gadget],
    do: key

  defp expected_kind(:shaping, _source), do: :shaping

  defp expected_kind(key, source),
    do: fail(:content_reference_kind_mismatch, "unexpected reference in #{key}", source)

  defp reference(module, kind, state, active, source) do
    name = module_name(module)

    unless Map.has_key?(state.authored, name) or Map.has_key?(state.index, name),
      do: fail(:unresolved_content_reference, "unresolved #{kind} reference #{name}", source)

    {record, state} = lower(name, state, active)
    record = check_reference!(record, kind, state.plugin, source)
    value = if kind in [:model, :pose], do: record.data.id, else: record.data
    {value, state, [Map.take(record, [:id, :module, :kind, :plugin_id])]}
  end

  defp check_reference!(record, kind, plugin, source) do
    unless record.plugin_id == plugin.id or record.plugin_id in plugin.dependencies,
      do:
        fail(
          :undeclared_content_dependency,
          "reference requires direct plugin dependency #{record.plugin_id}",
          source
        )

    unless record.kind == kind,
      do:
        fail(
          :content_reference_kind_mismatch,
          "expected #{kind}, got #{record.kind} for #{record.module}",
          source
        )

    record
  end

  defp build(%{builder: {module, function}} = declaration, _fields, plugin) do
    unless module in plugin.modules and Code.ensure_loaded?(module) and
             function_exported?(module, function, 1),
           do:
             fail(
               :invalid_content_builder,
               "model builder must be an owned module exporting #{function}/1",
               declaration.source
             )

    id = plugin.id <> ":" <> declaration.local_id
    data = apply(module, function, [id])

    unless match?(%Model{id: ^id}, data) and Model.validate(data) == :ok,
      do:
        fail(
          :invalid_content_configuration,
          "model builder returned invalid data or identity",
          declaration.source
        )

    data
  end

  defp build(declaration, fields, plugin) do
    if Map.has_key?(fields, :id),
      do: raise(ArgumentError, "identity belongs in the declaration options")

    id = plugin.id <> ":" <> declaration.local_id

    case declaration.kind do
      :shaping ->
        Terrain.new!(fields)

      :biome ->
        Biome.new!(Map.put(fields, :id, id))

      :worldgen ->
        Config.new!(worldgen_fields!(fields))

      :model ->
        validated_struct(Model, Map.put(fields, :id, id))

      :pose ->
        Pose.new!(Map.put(fields, :id, id))

      kind ->
        build_creature(kind, fields, id)
    end
  end

  defp build_creature(:style, fields, id) do
    only!(fields, [:abilities, :poses], "styles")
    checked_struct(Style, Map.put(fields, :id, id))
  end

  defp build_creature(:projectile, fields, id) do
    only!(fields, Projectile.fields(), "projectiles")
    checked_struct(Projectile, Map.put(fields, :id, id))
  end

  defp build_creature(:weapon, fields, id) do
    only!(fields, [:style, :boxes, :second_grip, :carried, :string, :projectile], "weapons")
    checked_struct(Weapon, Map.put(fields, :id, id))
  end

  defp build_creature(:gadget, fields, id) do
    only!(fields, [:abilities, :poses, :boxes, :place], "gadgets")
    checked_struct(Gadget, Map.put(fields, :id, id))
  end

  defp build_creature(:item, fields, id) do
    only!(fields, [:name, :look, :stack, :traits], "items")
    stack = fields |> Map.get(:traits, []) |> Item.default_stack()
    checked_struct(Item, fields |> Map.put_new(:stack, stack) |> Map.put(:id, id))
  end

  # A name without a plugin is of the one that declares the tab.
  defp build_creature(:tab, fields, id) do
    only!(fields, [:title, :items, :shows, :order], "tabs")
    [plugin, _] = String.split(id, ":", parts: 2)
    own = &if(is_binary(&1) and not String.contains?(&1, ":"), do: plugin <> ":" <> &1, else: &1)

    fields =
      case fields do
        %{items: items} when is_list(items) -> %{fields | items: Enum.map(items, own)}
        _ -> fields
      end

    fields = if is_map_key(fields, :shows), do: Map.update!(fields, :shows, own), else: fields
    checked_struct(Item.Tab, Map.put(fields, :id, id))
  end

  defp build_creature(:character, fields, id), do: build_character(fields, id)

  defp worldgen_fields!(fields) do
    if Map.has_key?(fields, :terrain),
      do: raise(ArgumentError, "use :shaping for landscape tuning")

    if Map.has_key?(fields, :shaping),
      do: fields |> Map.put(:terrain, fields.shaping) |> Map.delete(:shaping),
      else: fields
  end

  defp build_character(fields, id) do
    required =
      Map.keys(fields) --
        [:poses, :style, :weapon, :gadget, :dies, :inventory | @character_blocks]

    if Enum.sort(required) != [:abilities, :body, :model],
      do:
        raise(
          ArgumentError,
          "characters require :model, :body and :abilities, and can have :poses, :style, :weapon, :gadget, :dies, :inventory, :food, :drink and :burn; " <>
            "instance settings belong in game spawns"
        )

    checked_struct(Definition, Map.put(fields, :id, id))
  end

  defp only!(fields, known, what) do
    if unknown = Enum.find(Map.keys(fields), &(&1 not in known)) do
      raise ArgumentError,
            "#{what} have no #{inspect(unknown)}, only #{Enum.map_join(known, " and ", &inspect/1)}"
    end
  end

  # For data that says what is wrong with it.
  defp checked_struct(module, fields) do
    data = struct!(module, fields)

    case module.validate(data) do
      :ok -> data
      {:error, message} -> raise ArgumentError, message
    end
  end

  defp validated_struct(module, fields) do
    data = struct!(module, fields)

    unless module.validate(data) == :ok,
      do: raise(ArgumentError, "invalid #{inspect(module)} data")

    data
  end

  defp block_record(block) do
    %{
      kind: :block,
      plugin_id: block.plugin_id,
      local_id: block.local_id,
      id: block.plugin_id <> ":" <> block.local_id,
      module: module_name(block.module),
      data: Ref.new!(block.plugin_id, block.local_id)
    }
  end

  defp module_name(module) when is_atom(module), do: Atom.to_string(module)
  defp module_name(module) when is_binary(module), do: module

  defp fail(code, message, source),
    do: throw({:content_error, Diagnostic.new!(code, message, source)})
end
