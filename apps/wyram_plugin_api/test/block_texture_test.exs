defmodule Wyram.Block.TextureTest do
  use ExUnit.Case, async: true

  alias Wyram.Block.Texture
  alias Wyram.Capability.Material
  alias Wyram.Plugin.Descriptor
  alias Wyram.Plugin.Providers.Material, as: Provider

  @context %{source: %Wyram.Plugin.SourceLocation{file: "blocks.ex", line: 3}}
  @palette %{a: {10, 20, 30}, b: {200, 100, 50}}
  @plain """
  aaaaaaaa
  aaaaaaaa
  aaaaaaaa
  aaaaaaaa
  aaaaaaaa
  aaaaaaaa
  aaaaaaaa
  aaaaaaaa
  """
  @corner String.replace(@plain, ~r/^a/, "b")
  @full String.replace(@plain, "a", "b")

  defp texture(fields \\ []),
    do: struct!(%Texture{palette: @palette, side: @plain}, fields)

  defp lower(texture, fields \\ []) do
    with {:ok, %{material: material}} <-
           Provider.lower(struct!(%Material{texture: texture}, fields), @context),
         do: material
  end

  test "a drawing becomes rows of pixels from the top left" do
    assert [{1, <<200, 100, 50, 10, 20, 30, rest::binary>>}] =
             lower(texture(side: @corner)).texture.side

    assert rest == :binary.copy(<<10, 20, 30>>, 62)
  end

  test "faces without a drawing use the nearest one that has any" do
    assert %{side: side, top: side, bottom: side} = lower(texture()).texture

    assert %{side: side, top: top, bottom: top} = lower(texture(top: @full)).texture
    assert top != side
  end

  test "drawings keep their weights and order" do
    drawings = lower(texture(side: [{5, @plain}, {2, @corner}])).texture.side
    assert [{5, <<10, 20, 30, _::binary>>}, {2, <<200, 100, 50, _::binary>>}] = drawings
  end

  test "the color of a textured block is the average light of its top" do
    assert lower(texture(top: @full)).color == {200, 100, 50}

    # Half black and half white reflect half of the light, which looks brighter than 128.
    palette = %{a: {0, 0, 0}, b: {255, 255, 255}}
    half = [{3, @plain}, {3, @full}]
    assert lower(texture(palette: palette, side: half)).color == {188, 188, 188}
    assert lower(texture(), color: {1, 2, 3}).color == {1, 2, 3}
  end

  test "lowered textures are valid descriptors in every mode" do
    for fields <- [[], [mode: :emissive], [mode: :blended, opacity: 90]] do
      material = lower(texture(upright: true, motion: 0.5), fields)
      assert %{upright: true, motion: 0.5} = material.texture
      assert Descriptor.valid_field?(:material, material)
      refute Descriptor.valid_field?(:material, Map.put(material, :extra, 1))

      damaged = put_in(material.texture.side, [{1, <<1, 2, 3>>}])
      refute Descriptor.valid_field?(:material, damaged)
      refute Descriptor.valid_field?(:material, put_in(material.texture.top, [{17, @plain}]))
      refute Descriptor.valid_field?(:material, put_in(material.texture.bottom, []))
      refute Descriptor.valid_field?(:material, put_in(material.texture.motion, 4))
    end
  end

  test "letters that hold sunlight become their colors" do
    palette = Map.put(@palette, :c, @palette.b)
    material = lower(texture(palette: palette, afterglow: [:b, :c]))
    assert material.texture.afterglow == [{200, 100, 50}]
    assert Descriptor.valid_field?(:material, material)

    for damaged <- [[], [{1, 2}], [{1, 2, 256}], [:b], :b] do
      refute Descriptor.valid_field?(:material, put_in(material.texture.afterglow, damaged))
    end
  end

  test "textures from before afterglow existed still work" do
    old = Map.delete(texture(), :afterglow)
    assert lower(old) == lower(texture())
    # Catalogs hold the same five fields as before, so engines and packages agree on them.
    assert map_size(lower(old).texture) == 5
  end

  test "mistakes in a texture are explained" do
    for {fields, message} <- [
          {[side: nil], "side"},
          {[side: "aaaaaaaa"], "8 lines"},
          {[side: String.replace(@plain, "aaaaaaaa\n", "aaaaaaaaa\n")], "8 letters"},
          {[side: String.replace(@plain, "a", "z")], "\"z\""},
          {[top: [{0, @plain}]], "weights"},
          {[top: [{9, @plain}, {8, @full}]], "weights"},
          {[top: []], "top"},
          {[palette: %{ab: {1, 2, 3}}], "palette"},
          {[palette: %{"a" => {1, 2, 3}}], "palette"},
          {[palette: %{a: {1, 2, 256}}], "palette"},
          {[palette: nil], "palette"},
          {[upright: 1], "upright"},
          {[motion: -1], "motion"},
          {[motion: 4], "motion"},
          {[afterglow: [:z]], "afterglow"},
          {[afterglow: ["a"]], "afterglow"},
          {[afterglow: :a], "afterglow"},
          {[afterglow: nil], "afterglow"}
        ] do
      material = %Material{texture: texture(fields)}
      assert {:error, [diagnostic]} = Provider.validate(material, @context)
      assert diagnostic.message =~ message
    end

    assert {:error, [_]} = Provider.validate(%Material{texture: :stone}, @context)
  end

  test "a block without a texture still needs a color" do
    assert {:error, [%{code: :invalid_material_color}]} =
             Provider.validate(%Material{}, @context)

    refute Map.has_key?(lower(nil, color: {1, 2, 3}), :texture)
  end
end
