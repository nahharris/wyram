alias Wyram.Engine.{PluginManager, World}

Code.require_file("test-liquids.exs", __DIR__)
Code.require_file("test-worldgen.exs", __DIR__)
Code.require_file("test-kelp.exs", __DIR__)
Code.require_file("test-open-sea.exs", __DIR__)
Code.require_file("test-woodland.exs", __DIR__)
Code.require_file("test-red-desert.exs", __DIR__)
Code.require_file("test-flight.exs", __DIR__)
Code.require_file("test-near-chunks.exs", __DIR__)
Code.require_file("test-heights.exs", __DIR__)
Code.require_file("test-skies.exs", __DIR__)
Code.require_file("test-surfaces.exs", __DIR__)
Code.require_file("test-realms.exs", __DIR__)

package = Path.join(System.fetch_env!("WYRAM_DATA_DIR"), "plugins/wyram.wyrplug")
{:ok, files} = :zip.extract(String.to_charlist(package), [:memory])
{_, manifest_bytes} = Enum.find(files, fn {name, _} -> name == ~c"manifest.json" end)
manifest = Jason.decode!(manifest_bytes)
true = "Elixir.Wyram.Characters" in manifest["modules"]
true = "Elixir.Wyram.Blocks.Grass" in manifest["modules"]
false = Map.has_key?(manifest, "api")
{_, catalog_bytes} = Enum.find(files, fn {name, _} -> name == ~c"catalog.term" end)

true =
  manifest["catalog_sha256"] == Base.encode16(:crypto.hash(:sha256, catalog_bytes), case: :lower)

artifact = :erlang.binary_to_term(catalog_bytes, [:safe])

true =
  Enum.all?(
    artifact.catalog.content,
    &(&1.references == Enum.sort_by(&1.references, fn ref -> {ref.kind, ref.id} end))
  )

true = Enum.sort(artifact.plugin.owned_modules) == manifest["modules"]

# Every family in the atlas ships in the package.
land = for %{kind: :biome, data: %{realm: :surface, id: id}} <- artifact.catalog.content, do: id

expected = for %{realm: :surface, id: id} <- PluginManager.worldgen().biomes, do: id
20 = length(Enum.uniq(land))
true = "wyram:red_desert" in expected
true = Enum.sort(land) == Enum.sort(expected)

# The settings of the world are by far the largest thing that the engine holds, more than 13 MB.
# They are kept once, however many processes use them. This counts the heap in use: the room that
# a process has left over from loading comes and goes, and says nothing about what it holds.
for server <- [PluginManager, World] do
  pid = Process.whereis(server)
  :erlang.garbage_collect(pid)
  {:garbage_collection_info, heap} = Process.info(pid, :garbage_collection_info)
  bytes = (heap[:heap_size] + heap[:old_heap_size]) * :erlang.system_info(:wordsize)
  if bytes > 12_000_000, do: raise("#{inspect(server)} holds #{div(bytes, 1_000_000)} MB")
end

blocks = PluginManager.blocks()
true = PluginManager.plugin_versions() == %{"wyram" => "0.1.0"}

true = is_nil(PluginManager.palette())

true = World.get_block(0, -1024, 0) == blocks["wyram:dark_rock"]

true = PluginManager.character_definitions() == artifact.catalog.game.characters

models = PluginManager.character_models()
true = length(models) == 2
[player | _] = PluginManager.character_definitions()
"wyram:hookberry" = Wyram.Block.Ref.canonical_id(player.food)
"wyram:water" = Wyram.Block.Ref.canonical_id(player.drink)
"wyram:lava" = Wyram.Block.Ref.canonical_id(player.burn)
true = Map.has_key?(PluginManager.blocks(), "wyram:hookberry")
true = Enum.map(PluginManager.character_definitions(), & &1.id) == ["player", "companion"]
source_models = artifact.catalog.game.models
true = Enum.all?(source_models, &(Wyram.Character.Model.validate(&1) == :ok))
[first, second] = source_models
true = Wyram.Character.Model.compatible?(first, second)
File.mkdir_p!(".tools")
poses = PluginManager.character_poses()
File.write!(".tools/character-models.json", Jason.encode!(%{models: models, poses: poses}))

body = hd(PluginManager.character_definitions()).body
{height, eye_height} = body.postures.stand
true = height == Wyram.Units.blocks(1, 3)
true = Wyram.Units.blocks(1, 4) - height == Wyram.Units.pixels(1)
true = elem(body.postures.crouch, 0) == Wyram.Units.pixels(10)
true = elem(body.postures.prone, 0) == Wyram.Units.pixels(7)
true = Enum.all?(source_models, &(&1.base_height == height))

pixels = &Wyram.Units.pixels/1
y_min = fn box -> Enum.at(box.center, 1) - Enum.at(box.size, 1) / 2 end
y_max = fn box -> Enum.at(box.center, 1) + Enum.at(box.size, 1) / 2 end
near = fn a, b -> abs(a - b) < 1.0e-9 end

for model <- source_models do
  bone = fn role -> Enum.find(model.bones, &(&1.role == role)) end
  height = fn role -> Enum.at(bone.(role).pivot, 1) end
  [belt] = bone.("hips").boxes
  [shirt] = bone.("torso").boxes
  true = y_min.(shirt) >= y_max.(belt)

  # The approved body: 3.75 pixels of leg, 3.75 of body and 3.5 of head.
  [skull | face] = bone.("head").boxes
  true = near.(height.("hips"), pixels.(3.75))
  true = near.(height.("head"), pixels.(3.75))
  true = near.(Enum.at(skull.size, 1), pixels.(3.5))
  true = Enum.all?(face, &(Enum.at(&1.size, 2) < pixels.(0.1)))

  for side <- ["left", "right"] do
    [upper, lower, foot] =
      for part <- ["leg", "lower_leg", "foot"], do: bone.(side <> "_" <> part)

    true = lower.parent == upper.name and foot.parent == lower.name
    true = bone.(side <> "_lower_arm").parent == bone.(side <> "_arm").name

    # The boxes of a leg meet at every joint, so bending it opens no gap.
    [[thigh], [shin], [boot]] = Enum.map([upper, lower, foot], & &1.boxes)
    true = y_min.(thigh) < Enum.at(lower.pivot, 1) and y_max.(shin) > 0
    true = y_min.(shin) < Enum.at(foot.pivot, 1) and y_max.(boot) > 0

    sole = height.("hips") + Enum.sum(Enum.map([upper, lower, foot], &Enum.at(&1.pivot, 1)))
    true = near.(sole + y_min.(boot), 0.0)
  end

  true = Map.keys(model.attachments) == ["head", "left_hand", "right_hand"]
end

# The client tests animate these very models. After changing one, export it as docs/testing.md says.
fixture = File.read!("native/crates/wyram_client/src/fixtures/dwarves.json")
true = Jason.decode!(fixture) == Jason.decode!(File.read!(".tools/character-models.json"))

snapshot = Wyram.Engine.Characters.snapshot()
true = snapshot.height == height
true = snapshot.eye_height == eye_height
true = snapshot.radius == body.radius
true = Enum.all?(Wyram.Engine.Characters.latest(), &(&1.height == height))
