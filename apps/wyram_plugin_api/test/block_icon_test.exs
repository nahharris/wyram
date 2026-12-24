defmodule Wyram.Block.IconTest do
  use ExUnit.Case, async: true

  alias Wyram.Block.Icon
  alias Wyram.Capability.Material
  alias Wyram.Plugin.Descriptor
  alias Wyram.Plugin.Providers.Material, as: Provider

  @context %{source: %Wyram.Plugin.SourceLocation{file: "blocks.ex", line: 3}}
  @empty String.duplicate("................\n", 15)
  @icon %Icon{palette: %{a: {10, 20, 30}}, drawing: "a..............a\n" <> @empty}

  defp material(icon), do: %Material{color: {1, 2, 3}, icon: icon}

  test "an icon becomes pixels that are opaque or empty" do
    assert {:ok, %{material: material}} = Provider.lower(material(@icon), @context)
    assert <<10, 20, 30, 255, rest::binary>> = material.icon
    assert <<0::size(14 * 32), 10, 20, 30, 255, 0::size(240 * 32)>> = rest
    assert Descriptor.valid_field?(:material, material)
    refute Descriptor.valid_field?(:material, %{material | icon: <<1, 2, 3, 255>>})

    assert {:ok, %{material: plain}} = Provider.lower(material(nil), @context)
    refute Map.has_key?(plain, :icon)
  end

  test "mistakes in an icon are explained" do
    for {icon, message} <- [
          {%{@icon | drawing: @empty}, "16 lines"},
          {%{@icon | drawing: "a\n" <> @empty}, "16 letters"},
          {%{@icon | drawing: "z...............\n" <> @empty}, "\"z\""},
          {%{@icon | drawing: nil}, "icon needs a drawing"},
          {%{@icon | palette: %{a: 1}}, "icon palette"},
          {:bucket, "Wyram.Block.Icon"}
        ] do
      assert {:error, [%{code: :invalid_material_icon} = diagnostic]} =
               Provider.validate(material(icon), @context)

      assert diagnostic.message =~ message
    end
  end
end
