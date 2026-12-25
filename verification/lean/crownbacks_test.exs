# The API's own suite must work without a game installed. Load this game's
# actual builders only for the hosted audit, alongside the API tests.
lib = Path.expand("../../plugins/wyram/lib", __DIR__)
files = [Path.join(lib, "crownbacks.ex") | Path.wildcard(Path.join(lib, "crownbacks/*.ex"))]
{:ok, _, _} = Kernel.ParallelCompiler.compile(files, return_diagnostics: true)

defmodule Wyram.CrownbacksTest do
  use ExUnit.Case
  alias Wyram.{Blocks, Crownbacks}
  alias Wyram.Crownbacks.{Furrowhorn, Sixpeak, Windcomb}
  alias Wyram.WorldGen.Structure

  test "each surface population keeps equal breed slots and the reach of its first third" do
    [pieces, old, young] = Crownbacks.desert()

    assert Crownbacks.woodland() === [
             %{pieces | preference: 0.30, soil_cover: 0.56, sprout: Blocks.MantleOakLeaves},
             %{old | preference: 0.30, soil_cover: 0.37, sprout: Blocks.MantleOakLeaves},
             %{young | preference: 0.30}
           ]

    check(pieces, 500, 3000, {0.4, 2.0}, 0.65, 1.0, {0.72, 14}, Blocks.WeatheredBone, [
      [skull: 710, arches: 700, thigh: 1486, shield: 875],
      [arm: 960, claws: 1590, skull: 950, shield: 1180],
      [neck: 620, joint: 1710, skull: 915, shield: 980]
    ])

    check(old, 501, 1300, {0.75, 1.5}, 0.25, 0.32, {0.66, 7}, Blocks.Bone, [
      [skull_and_neck: 200, ribcage: 200, foreleg: 200],
      [skull_and_neck: 200, upturned: 200, hindquarters: 200],
      [skull_and_neck: 200, rolled: 200, foreleg: 200]
    ])

    check(young, 502, 500, {0.75, 1.0}, 0.35, 0.0, {0.60, 3}, Blocks.BrightBone, [
      [kneeling: 60, side: 52, curled: 40, picked_over: 52],
      [furrow: 55, braced: 52, banked: 40, picked_over: 52],
      [stretch: 53, loop: 50, reclined: 40, picked_over: 52]
    ])
  end

  defp check(pop, salt, distance, scale, slope, wear, burial, block, forms) do
    assert %{pop | parts: [], alternatives: []} === %Structure{
             salt: salt,
             distance: distance,
             scale: scale,
             max_slope: slope,
             follow_ground: true,
             offset: -1,
             wear: wear,
             burial: burial,
             soil_cover: %{500 => 0.38, 501 => 0.23, 502 => 0.0}[salt],
             sprout: if(salt != 502, do: Blocks.Cactus)
           }

    choices = Structure.choices(pop)
    width = if salt == 501, do: 3, else: 4
    assert length(choices) == 3 * width
    assert length(Enum.uniq(choices)) == length(choices)
    packed = Structure.compact(pop)
    [first | rest] = Enum.take(choices, width)
    old_reach = Structure.reach(%{pop | parts: first, alternatives: rest})
    assert Structure.reach(packed) === old_reach

    breeds = Enum.zip([Sixpeak, Furrowhorn, Windcomb], forms)

    for {{breed, recipes}, group} <- Enum.with_index(breeds),
        {{pose, size}, index} <- Enum.with_index(recipes) do
      parts = Crownbacks.skeleton(breed.body(), pose, block, size)
      slot = group * width + index
      assert Enum.at(choices, slot) === parts
      assert Structure.reach(%{pop | parts: parts, alternatives: []}) <= old_reach
      actual = Enum.at(Structure.choices(packed), slot)

      assert Structure.segments(%{pop | parts: actual}) ===
               Structure.segments(%{pop | parts: parts})
    end
  end
end
