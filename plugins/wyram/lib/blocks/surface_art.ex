defmodule Wyram.Blocks.SurfaceArt do
  @moduledoc """
  Drawings shared by the outer Surface families. Each declaration expands into
  ordinary collectible blocks at compile time. Index letters are tone steps
  within one material, from shadow to light. Upper case picks out inclusions,
  new growth or cut heartwood.
  """

  @soil ~w(cccbbccc cbbcccdc bbcddccb cccccbcc ddccbbcc cccbacdd bbcccbcc ccdccccc)
  @grass ~w(CCCBBCCD DCCCBCCD CCDCCBCC BCDDCBCC BCCCCCDD CCBBCCCD CCCCBCCC DCCCDCBC)

  # Two quiet faces for each bed, then a rarer interruption in its own grain.
  # A lens of ice, a fan of crystals and a line of rock should read differently.
  @beds %{
    soil: [
      @soil,
      Enum.reverse(@soil),
      ~w(cccbbccc cbbcccdc bbccdccb cccDcbcc ddCCbbcc cCcbacdd bbcccbcc ccdccccc)
    ],
    rock: [
      ~w(ccbbbccc bcccccdd ccddcccc ddccccbb ccccbbbc cbbbaccc bbccccdd ccccddcc),
      ~w(cdcccccc cccccbbb bbbccccc cccdddcc ddcccccc cccbbccc cbbaabbb bccccccc),
      ~w(ccbbbccc bcccccdd ccdddccc ddcccbbC ccbbCCCc bbDCbccc CCccccdd ccccddcc)
    ],
    marble: [
      ~w(ccdcccbc cddccbcc ddccbbcc cccbcccd ccbccddd cbccddcc cbbccccc cccbbccc),
      ~w(ccccbbcc ccccccbb bcdccccc cbbddccc cccbbbcc dcccccbb bddccccc cbcccccc),
      ~w(ccdcccDc cddccDcc ddccbCcc cccCbccd ccDccddd cDccddcc cCbccccc cccbbccc)
    ],
    slate: [
      ~w(ccccccbb ccbbbccc bbbcccdd ccddcccc cccbbbbb aaabbbcc cccccddd dddccccc),
      ~w(ccccbbbc bbbbcccc cccddddd ddcccccc cbbccccc baaaaabb bccccccc ccccddcc),
      ~w(ccccccbb ccbbbccc bbbccddd cddccccc ccbbcccc abbbBCCC BCCccddd dddccccc)
    ],
    salt: [
      ~w(cccbccdc ccbbcccc ccbcccdd cbbccccc bbccddcc cccccccb dccccbbc cddbbccc),
      ~w(ccccddcc cbcccccc dcbccccc ccbccddc cccbbccc cccbcbbb bbbccccc cccccddc),
      ~w(cdccbbcc ccbbcccd cbccccdd cbccdDcc cbccDDcc cbbccccc dccbbccc ccccbbbc)
    ],
    pumice: [
      ~w(ccdccbcd cabccabc cbdccbcd dccccccc bccabccd abcbcbbc bcccdabc cddccbcc),
      ~w(cbcccdcc dabcdccb cbccbcba ccddabcc ccccbcdc babccccc cbcccdab ccabccbc),
      ~w(ccccbccd cabcCbcc cbdcbccd dccccccc bccabccd abcbcbCb bcccdbcc cddccbcc)
    ],
    sand: [
      ~w(ccdcccbb ddcccccc ccccccdc cccddccc bccccccc cccbbccc cddcccbc cccccdcd),
      ~w(ccbccccc ccccddcc ddcccccc cccccbbb ccbccccc cccccddd cddccccc cccccbcc),
      ~w(ccccccdd ccbcddcc cccccccc cdcbbccc ccbbccdc cccCdccc Dccccccb ccccdccc)
    ],
    gravel: [
      ~w(ccbbeccb bcdccbbc cccbabcd bbccbccb dacddcbb ccbcccab bccbbecc cddbccbc),
      ~w(bcedccbb cccbbccd bbaaccdc dcccbccc ccbdccbb bcccbace cdbbccdc ccbcdccb),
      ~w(ccbbdccb bcdccbbc cccbabcd bbcCCbcc dacDccbb ccbccbba bccbcdcc cddbccbc)
    ],
    snow: [
      ~w(cccccccd cccddddd dddccccc cccccbcc cccccccc cccbcccc bccccddd dddddccc),
      ~w(cccccddc cccddccc dccccccc ccccbbcc ccbccccc cccccccc dddccccc ccccccdd),
      ~w(bccccccc cccbcccd dccccddc cccdDDcc ccddcccc cccccbcc cbbccccc ccccccdd)
    ],
    cracked_ice: [
      ~w(cccdCccc cbCCcccd cCcccdcc ccCCcbbc cdcCCccC cccbcCCc ccdbCcCc ccCCdccC),
      ~w(dccdCcbc cccCccbc bCCCcccc cbcCCdcb cccdcCcc cccccCCC cccbcCbc ddccCccb),
      ~w(cCcbcccd cCccbccb ccCCbcCC ccccCCcc ccdCcccb cCCccdcc cCcCCccb CcccdCcc)
    ],
    ice: [
      ~w(ccccdccc cccedccc ccdccccb cccccbbc ccccbbcc cccbcccd ccccceec ccccdccc),
      ~w(cccccbbc dccbbccc ccbbcccd ccccccdd ccccCccc ccCddccc bcdccccb ccccccbb),
      ~w(ccccdccc cccddccc ccdDcccb cdCccbbc cDccbbcc cccbcccd ccccccdc ccccdccc)
    ],
    crystal: [
      ~w(bcccdccb bccddcbb ccddcbbc cddcbbcc ddccbcdd dccbcdcc cbbcdccb bbccdccb),
      ~w(ccbbcccd ccbcccdd cbcccddc bbccddcb bccddcbb ccddcbbc cddcbbcc ddccbccc),
      ~w(bcccdccb bccddcbb ccdDcbbc cdDcbbcc DDccbcdd dccbcdcc cbbcdccb bbccdccb)
    ]
  }

  @flowers %{
    flower: ~w(xxxxxxxx xxDFxxxx xDDEExxx xxBAxxDD xxxbxxEB xdxbxdbx xcdccbcx xxbbabxx),
    grass: ~w(xxxxxxxx xxxxExxx xDxxDxDx xCxxCxBx xbxbBxbx dccdxbcd xbdccbcx xxbabaxx),
    fern: ~w(xxxdxxxx xdxcxxdx xcdcddcx xxxcxxxx dbcbdcbx xxdccxxx dccbbcdx xxxabxxx),
    shrub: ~w(xxxxxxxx xxxdxxcx xDccddcx cccbccdx bdcdbbbD xbcbbcax xxabaxxx xxaaaaxx),
    spike: ~w(xxxxFxxx xxxxDxxx xxExCxxx xxDxCxEx xxbxcxDx xxbbccbx xxxbcxxx xxxaaxxx),
    carpet: ~w(xxdccxxx xdcbxxxD xcbxxDDC xxDxxBxx xDEFxxcc xBExxccb xxxxxbxx xxbccxxx),
    fringe: ~w(ccdbbbcc dbcbcdcd bacccccb xabccxbb xxbxaxbc xxcxxxcb xxxxxxbx xxxxxxxx)
  }
  @bark ~w(cdbbccab cdabccbb ccbcdcbc bbbcdcbc abccdcbb bbcccbac cbccbbab cdbbccab)
  @scales ~w(cdbbccab ccbbccbb bccdbcbb bcdcbbbc ccbbabcd cbbabccd dbbbcdcb cdbbccab)
  @rings ~w(abbbbbba bBEDDDBb bECBBBDb bDBEDBCb bDBDCBCb bDCBBBDb bBDDCCBb abbbabba)
  @leaves ~w(ccdbbccb cdcabccd ccbccddc bbccdccb cddccbbb dccbbcdd cbbabccc bccdccbc)
  @cube ~w(......aa........ ....aaddaa...... ..aaddcccdaa.... aaddccccccdbaa.. addccddcccccbbaa abbdccccccbbbaaa acbbbbccbbbaabaa accccbbbbabaacba acdcddcccbbbbbba acdcccdbcbbbabba acbbbccccbaaabba abbcccdbcbbbbbaa ..abbccccbaaaa.. ....abbcbbaa.... ......abba...... ........a.......)
  @root ~w(................ ......aaa....... .....acdda...... .....acdca...... .....abcba...... ....abcdbba..... ...abbcdccba.... ...acdbbbcbba... ..acdbbaabcbba.. ..acbba..abcba.. .acbba....abba.. .abba......abba. aba.........aba. aa...........aa. ................ ................)
  @branch ~w(................ ............aa.. ..aaa......aba.. ..acba....abba.. ...acba..acba... ...acdbabcba.... ....acdcaba..... .....acbba...... ......acba...... ......acba...... ......acba...... .....acbba...... .....abba....... .....aaa........ ................ ................)
  @log ~w(......aaaa...... ....aaDEEDaa.... ..aaDCCBBCDDaa.. .aDECBDDEDBCCAa. .aBCCCBCCBBCBBa. .acBBDCCCCDBaca. .accaaBBCCaacba. .abcdcaaaaccbba. .accdbacbabcaba. .abcdbacbabccba. .abccbaacbacbba. .acdbbaacbacaba. ..aabcaacbbbaa.. ....aabcbbaa.... ......aaaa...... ................)

  defp rgb({:{}, _, [r, g, b]}), do: {r, g, b}

  defp tint(rgb, n) do
    rgb |> Tuple.to_list() |> Enum.map(&min(255, max(0, round(&1 * n)))) |> List.to_tuple()
  end

  # Keep the deeper outlines in small icons and isolated flowers. On a wall
  # or a hillside the same outlines would repeat every eight pixels.
  defp solid_colors(base, accent) do
    {palette(base, accent),
     palette(base, accent, [0.82, 0.93, 1.0, 1.055, 1.12], [0.74, 0.87, 0.95, 1.0, 1.07, 1.14])}
  end

  defp palette(base, accent) do
    palette(base, accent, [0.64, 0.86, 1.0, 1.09, 1.18], [0.56, 0.75, 0.93, 1.0, 1.12, 1.26])
  end

  defp palette(base, accent, shades, lights) do
    Map.new(
      Enum.zip(
        [:a, :b, :c, :d, :e, :A, :B, :C, :D, :E, :F],
        for(
          {color, steps} <- [{base, shades}, {accent, lights}],
          step <- steps,
          do: tint(color, step)
        )
      )
    )
  end

  defp drawing(rows), do: Enum.join(rows, "\n")

  defp faces(rows) do
    [{9, drawing(rows)}, {5, drawing(Enum.map(rows, &String.reverse/1) |> Enum.reverse())}]
  end

  defp solid(name, {icon_colors, colors}, side, top, bottom, icon, extra) do
    material =
      quote do
        capability(
          %Wyram.Capability.Material{
            icon: %Wyram.Block.Icon{
              palette: unquote(Macro.escape(icon_colors)),
              drawing: unquote(drawing(icon))
            },
            texture: %Wyram.Block.Texture{
              palette: unquote(Macro.escape(colors)),
              side: unquote(Macro.escape(side)),
              top: unquote(Macro.escape(top)),
              bottom: unquote(Macro.escape(bottom)),
              upright: unquote(top != nil)
            }
          },
          override: true
        )
      end

    quote do
      defblock unquote(name) do
        template Wyram.Blocks.Solid
        unquote_splicing(extra)
        unquote(material)
      end
    end
  end

  defp soil_tag, do: quote(do: capability(%Wyram.Capability.Tags{names: ["wyram:soil"]}))

  defmacro terrain(name, kind, base, accent) do
    colors = solid_colors(rgb(base), rgb(accent))
    [first, second, detail] = Map.fetch!(@beds, kind)
    side = [{9, drawing(first)}, {4, drawing(second)}, {2, drawing(detail)}]

    extra =
      case kind do
        k when k in [:ice, :cracked_ice] ->
          [quote(do: capability(%Wyram.Capability.Surface{slipperiness: 0.8}))]

        _ ->
          [soil_tag()]
      end

    icon = List.replace_at(@cube, 9, "adcDCCcccbbbCaba")
    solid(name, colors, side, nil, nil, icon, extra)
  end

  defmacro turf(name, base, green) do
    side = ~w(CCDCCBCC BCCDCBCC BBbACCbb cbdccAbc) ++ Enum.drop(@soil, 4)
    icon = Enum.take(@cube, 6) |> Enum.map(&String.upcase/1) |> Enum.concat(Enum.drop(@cube, 6))

    solid(
      name,
      solid_colors(rgb(base), rgb(green)),
      drawing(side),
      faces(@grass),
      faces(@soil),
      icon,
      [soil_tag()]
    )
  end

  defmacro flora(name, kind, base, accent) do
    spray(name, kind, rgb(base), rgb(accent))
  end

  defp spray(name, kind, base, accent) do
    colors = palette(base, accent)
    face = Map.fetch!(@flowers, kind)

    icon =
      for row <- face, _ <- 1..2 do
        row |> String.replace("x", ".") |> String.graphemes() |> Enum.map_join(&(&1 <> &1))
      end

    shape =
      if kind == :carpet do
        quote do
          capability %Wyram.Capability.Geometry{shape: %Wyram.Shape.GroundCover{}}
          capability %Wyram.Capability.Collision{shape: :none}
          capability %Wyram.Capability.Surface{hooks: false}
        end
      else
        quote(do: template(Wyram.Blocks.LooseSpray))
      end

    quote do
      defblock unquote(name) do
        unquote_splicing(
          case shape do
            {:__block__, _, entries} -> entries
            single -> [single]
          end
        )

        capability %Wyram.Capability.Material{
          color: unquote(Macro.escape(base)),
          icon: %Wyram.Block.Icon{
            palette: unquote(Macro.escape(colors)),
            drawing: unquote(drawing(icon))
          },
          texture: %Wyram.Block.Texture{
            upright: true,
            palette: unquote(Macro.escape(Map.put(colors, :x, {255, 0, 255}))),
            side: unquote(drawing(face))
          }
        }
      end
    end
  end

  defmacro wood({:__aliases__, _, [species]}, bark, heart, leaves, light) do
    name = fn part -> {:__aliases__, [], [String.to_atom(Atom.to_string(species) <> part)]} end
    colors = solid_colors(rgb(bark), rgb(heart))
    greens = solid_colors(rgb(leaves), rgb(light))
    new_growth = @leaves |> List.replace_at(2, "ccbCCddc") |> Enum.reverse()
    side = [{9, drawing(@bark)}, {4, drawing(@scales)}]
    log = [quote(do: capability(%Wyram.Capability.Tags{names: ["wyram:log"]}))]
    leaf = [quote(do: capability(%Wyram.Capability.Tags{names: ["wyram:leaves"]}))]

    limb = fn tag, holds ->
      [
        quote(do: capability(%Wyram.Capability.Tags{names: [unquote(tag)]})),
        quote(
          do:
            capability(%Wyram.Capability.Geometry{
              shape: %Wyram.Shape.Connecting{holds: unquote(holds)}
            })
        )
      ]
    end

    root = limb.("wyram:root", ~w(wyram:log wyram:root wyram:soil wyram:bone))
    branch = limb.("wyram:branch", ~w(wyram:log wyram:branch wyram:leaves))

    pieces = [
      solid(name.("Log"), colors, side, drawing(@rings), nil, @log, log),
      solid(name.("Bark"), colors, side, side, nil, @cube, log),
      solid(name.("Root"), colors, side, side, nil, @root, root),
      solid(name.("Branch"), colors, side, nil, nil, @branch, branch),
      solid(
        name.("Leaves"),
        greens,
        [{9, drawing(@leaves)}, {5, drawing(new_growth)}],
        nil,
        nil,
        @cube,
        leaf
      ),
      spray(name.("Fringe"), :fringe, rgb(leaves), rgb(light))
    ]

    quote do
      (unquote_splicing(pieces))
    end
  end
end
