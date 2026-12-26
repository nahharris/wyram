# The thin rail of one plugin in the liquids of another, in the real engine. Each run opens the
# same world again. The middle of each channel is at the border of two regions, x = 64.
alias Wyram.Engine.{Collision, PluginManager, World}

blocks = PluginManager.blocks()
liquids = PluginManager.liquids()
stone = blocks["wyram:stone"]
rail = blocks["example:amber_rail"]
channels = [{blocks["wyram:water"], 500}, {blocks["wyram:lava"], 520}]
[stage] = System.argv()

wait = fn predicate ->
  true =
    Enum.reduce_while(1..200, false, fn _, _ ->
      if predicate.(), do: {:halt, true}, else: {:cont, Process.sleep(50) && false}
    end)
end

at = fn x, z -> World.get_block(x, 80, z) end

set = fn x, z, id ->
  {:ok, _} = World.set_block(x, 80, z, id)
  at.(x, z)
end

flows? = fn id, source -> match?(%{source: ^source, level: level} when level > 0, liquids[id]) end

submerged = fn source ->
  {name, _} = Enum.find(blocks, &(elem(&1, 1) == source))
  Map.fetch!(blocks, "example:amber_rail#in_" <> name)
end

# The root of Wyram's trees is thin too. Its number must survive the plugin that comes later.
wet_root = Map.fetch!(blocks, "wyram:root#in_wyram:water")

case stage do
  "before" ->
    false = Enum.any?(blocks, fn {name, _} -> name =~ "example:" end)
    {:ok, _} = World.set_block(63, 80, 540, blocks["wyram:water"])
    ^wet_root = set.(63, 540, blocks["wyram:root"])

    for {plant, z} <- Enum.with_index(~w(reed cushion_moss), 550) do
      water = Map.fetch!(blocks, "wyram:water")
      wet = Map.fetch!(blocks, "wyram:#{plant}#in_wyram:water")
      ^water = set.(63, z, water)
      ^wet = set.(63, z, Map.fetch!(blocks, "wyram:" <> plant))
      ^water = set.(63, z, 0)
    end

    for {source, z} <- channels do
      for x <- 60..67, side <- -1..1 do
        {:ok, _} = World.set_block(x, 79, z + side, stone)
        wall = side != 0 or x in [60, 67]

        for y <- 80..82,
            do: {:ok, _} = World.set_block(x, y, z + side, if(wall, do: stone, else: 0))
      end

      ^source = set.(63, z, source)
      wait.(fn -> flows?.(at.(64, z), source) and flows?.(at.(62, z), source) end)
    end

  "placed" ->
    ^wet_root = at.(63, 540)

    for {source, z} <- channels do
      wet = submerged.(source)
      # The number from before still means the same liquid.
      ^source = at.(63, z)

      # Both oak parts keep their thin collision top inside either source.
      {liquid, _} = Enum.find(blocks, &(elem(&1, 1) == source))
      body = hd(PluginManager.character_definitions()).body
      {height, _} = body.postures.stand

      for part <- ~w(wyram:mantle_oak_root wyram:mantle_oak_branch) do
        expected = Map.fetch!(blocks, part <> "#in_" <> liquid)
        ^expected = set.(63, z, Map.fetch!(blocks, part))
        center = z + 0.5

        {:ok, [{contact, %{liquid: ^liquid, depth: 0.25}}]} =
          Collision.sweep([{{63.5, 82.0, center}, {0.0, -2.0, 0.0}, body.radius, height}])

        {{63.5, 80.75, ^center}, {false, true, false}, false, {_, %{block: ^part}, _}} = contact
        ^source = set.(63, z, 0)
      end

      ^wet = set.(63, z, rail)

      # Only a source stays. In a stream the rail takes the whole place and stops it.
      ^rail = set.(64, z, rail)
      wait.(fn -> at.(65, z) == 0 end)
      0 = set.(64, z, 0)

      # The stream comes back from the submerged place, across the border, and is no source.
      wait.(fn -> flows?.(at.(64, z), source) and flows?.(at.(65, z), source) end)
      ^wet = at.(63, z)
      {:error, :unknown_block} = World.set_block(62, 80, z, wet)

      # What flows by never takes the place, not even with an outdated look at it.
      :ok = World.apply_liquid_edits([{{63, 80, z}, wet, Enum.at(liquids[source].variants, 1)}])
      ^wet = at.(63, z)
    end

  "reopened" ->
    ^wet_root = at.(63, 540)

    for {source, z} <- channels do
      ^rail = blocks["example:amber_rail"]
      true = at.(63, z) == submerged.(source)
      true = flows?.(at.(64, z), source)
      # Taking the rail out leaves the source, and the next edit takes that.
      ^source = set.(63, z, 0)
      0 = set.(63, z, 0)
      wait.(fn -> Enum.all?(61..66, &(at.(&1, z) == 0)) end)
      # A full block doesn't keep the liquid.
      ^source = set.(63, z, source)
      true = set.(63, z, rail) == submerged.(source)
      ^stone = set.(63, z, stone)
      0 = set.(63, z, 0)
    end
end

:ok = World.save()
IO.puts("Submerged blocks: #{stage} passed")
