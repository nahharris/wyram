defmodule Wyram.Blocks.SurfaceArt do
  @moduledoc """
  Drawings shared by the outer Surface families. Each declaration expands into
  ordinary collectible blocks at compile time. Index letters are tone steps
  within one material, from shadow to light. Upper case picks out inclusions,
  new growth or cut heartwood.
  """

  @soil ~w(bbcddcbb ccdbbccd dbbaccdd cbdcccbc bccddbab abcddccb bcdabccd ddcbccdb)
  @grass ~w(CCDCCBCC BCCDCBCB DCBCCCDD CCBDDDCC CCBCCBCC DDDCCBDC CCBCCBCC BCCDDDCC)
  @rock ~w(bbbccccc cccddccd ddcddddd bcccdccc abbcccbb cbaaabcc dcccbabc ccccddcc)
  @sand ~w(ccdcccbb ddcbbccc ccbbccdc cccdccdc bdcccdcc cccbbccc cddcccbc cccccdcd)
  @snow ~w(cccccccd cccddddd dddccccc cccccbbc cccccccc cccbcccc bccccddd dddddccc)
  @ice ~w(cccdEccc ccdDcccb cdDcccbb cDcccbcc ccccbccd cccbccdc ccbccdcc cbccdccc)
  @gravel ~w(acbaBcba bdcaDDcb acbaccba cabbcabc dbddbaDD caaccbCC aBcabcba cDdaccab)
  @crystal ~w(abccDccb bcddEcba bcdEcbaB cdEdbaBC dDccbaDD DcbbacDc cbbacdEb bbabcDcc)

  @flowers %{
    flower: ~w(xxxxxxxx xxDFxxxx xDDEExxx xxBAxxDD xxxbxxEB xdxbxdbx xcdccbcx xxbbabxx),
    grass: ~w(xxxxxxxx xxxxExxx xDxxDxDx xCxxCxBx xbxbBxbx dccdxbcd xbdccbcx xxbabaxx),
    fern: ~w(xxxdxxxx xdxcxxdx xcdcddcx xxxcxxxx dbcbdcbx xxdccxxx dccbbcdx xxxabxxx),
    shrub: ~w(xxxxxxxx xxxdxxcx xDccddcx cccbccdx bdcdbbbD xbcbbcax xxabaxxx xxaaaaxx),
    spike: ~w(xxxxFxxx xxxxDxxx xxExCxxx xxDxCxEx xxbxcxDx xxbbccbx xxxbcxxx xxxaaxxx),
    carpet: ~w(xxdccxxx xdcbxxxD xcbxxDDC xxDxxBxx xDEFxxcc xBExxccb xxxxxbxx xxbccxxx),
    fringe: ~w(ccdbbbcc dbcbcdcd bacccccb xabccxbb xxbxaxbc xxcxxxcb xxxxxxbx xxxxxxxx)
  }
  @bark ~w(cdabcdcb cdabcddb bcabbdcc bccabcdb bddabcdb bdcabccb cdbabbcc cdbbcdcb)
  @scales ~w(bcdabccb ccbbcdab dbacbaac cabcdabc bbcdabdc cabbabdc dbaccbbc cbbcdabc)
  @rings ~w(abbbbbba bBEDDDBb bECBBBDb bDBEDBCb bDBDCBCb bDCBBBDb bBDDCCBb abbbabba)
  @leaves ~w(bcdabccc dcbaddbc acbcdabc cbdcbbde dbacdcab cabbcdcb bdcbbacd ccdbabcc)
  @cube ~w(......aa........ ....aaddaa...... ..aaddcccdaa.... aaddccccccdbaa.. addccddcccccbbaa abbdccccccbbbaaa acbbbbccbbbaabaa accccbbbbabaacba acdcddcccbbbbbba acdcccdbcbbbabba acbbbccccbaaabba abbcccdbcbbbbbaa ..abbccccbaaaa.. ....abbcbbaa.... ......abba...... ........a.......)
  @root ~w(................ ......aaa....... .....acdda...... .....acdca...... .....abcba...... ....abcdbba..... ...abbcdccba.... ...acdbbbcbba... ..acdbbaabcbba.. ..acbba..abcba.. .acbba....abba.. .abba......abba. aba.........aba. aa...........aa. ................ ................)
  @branch ~w(................ ............aa.. ..aaa......aba.. ..acba....abba.. ...acba..acba... ...acdbabcba.... ....acdcaba..... .....acbba...... ......acba...... ......acba...... ......acba...... .....acbba...... .....abba....... .....aaa........ ................ ................)
  @log ~w(......aaaa...... ....aaDEEDaa.... ..aaDCCBBCDDaa.. .aDECBDDEDBCCAa. .aBCCCBCCBBCBBa. .acBBDCCCCDBaca. .accaaBBCCaacba. .abcdcaaaaccbba. .accdbacbabcaba. .abcdbacbabccba. .abccbaacbacbba. .acdbbaacbacaba. ..aabcaacbbbaa.. ....aabcbbaa.... ......aaaa...... ................)

  defp rgb({:{}, _, [r, g, b]}), do: {r, g, b}

  defp tint(rgb, n) do
    rgb |> Tuple.to_list() |> Enum.map(&min(255, max(0, round(&1 * n)))) |> List.to_tuple()
  end

  defp palette(base, accent) do
    Map.new(
      Enum.zip(
        [:a, :b, :c, :d, :e, :A, :B, :C, :D, :E, :F],
        for(
          {color, steps} <- [
            {base, [0.64, 0.86, 1.0, 1.09, 1.18]},
            {accent, [0.56, 0.75, 0.93, 1.0, 1.12, 1.26]}
          ],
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

  defp solid(name, colors, side, top, bottom, icon, extra) do
    material =
      quote do
        capability(
          %Wyram.Capability.Material{
            icon: %Wyram.Block.Icon{
              palette: unquote(Macro.escape(colors)),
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
    colors = palette(rgb(base), rgb(accent))

    pattern =
      Map.fetch!(
        %{
          rock: @rock,
          soil: @soil,
          sand: @sand,
          gravel: @gravel,
          snow: @snow,
          ice: @ice,
          crystal: @crystal
        },
        kind
      )

    vein = List.replace_at(pattern, 3, "ccDCCbcc") |> List.replace_at(4, "bCBbcddc")
    side = [{9, drawing(pattern)}, {4, drawing(Enum.reverse(pattern))}, {2, drawing(vein)}]

    extra =
      case kind do
        :ice -> [quote(do: capability(%Wyram.Capability.Surface{slipperiness: 0.8}))]
        _ -> [soil_tag()]
      end

    icon = List.replace_at(@cube, 9, "adcDCCcccbbbCaba")
    solid(name, colors, side, nil, nil, icon, extra)
  end

  defmacro turf(name, base, green) do
    side = ~w(CCDCCBCC BCCDCBCB BBbACCbb cbdccAbc) ++ Enum.drop(@soil, 4)
    icon = Enum.take(@cube, 6) |> Enum.map(&String.upcase/1) |> Enum.concat(Enum.drop(@cube, 6))

    solid(
      name,
      palette(rgb(base), rgb(green)),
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
    colors = palette(rgb(bark), rgb(heart))
    greens = palette(rgb(leaves), rgb(light))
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
        faces(List.replace_at(@leaves, 2, "aCbcDabc")),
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
