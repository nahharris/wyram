defmodule Wyram.Block.Texture do
  @moduledoc """
  Drawings for the faces of a block, eight by eight pixels each.

  A drawing is eight lines of eight letters, and `palette` names the color of each
  letter from `a` to `z` and `A` to `Z`. A face takes one drawing or a list of `{weight, drawing}` pairs. Every block
  then shows one of them, so a rare crack or a loose stone does not repeat on each
  block. The weights of one face add up to 16 at most.

  `top` uses the drawings of `side` and `bottom` those of `top` unless they have their
  own. Blocks also turn and mirror their drawings. Set `upright` when the sides have a
  top and a bottom, such as hanging grass or bark. All blocks of a column then show the
  same side of such a drawing.

  `motion` lets drawings move, as those of liquids do. It is their speed in blocks per
  second, up to 3.875 in steps of an eighth. They fall down the sides, and churn on the
  top and the bottom.

  `afterglow` lists letters of the palette that hold the last sunlight of the day, such as
  `[:h]`. Their pixels give it back for a while after dusk, on the faces that it reached.
  They light nothing around them. Any other letter of the same color does the same.
  """

  alias Wyram.Block.Drawing

  defstruct [:palette, :side, :top, :bottom, upright: false, motion: 0, afterglow: []]

  @type color :: {0..255, 0..255, 0..255}
  @type face :: String.t() | [{pos_integer(), String.t()}]
  @type t :: %__MODULE__{
          palette: %{atom() => color()},
          side: face(),
          top: face() | nil,
          bottom: face() | nil,
          upright: boolean(),
          motion: number(),
          afterglow: [atom()]
        }

  @typedoc "Weighted drawings as rows of RGB bytes."
  @type drawings :: [{pos_integer(), binary()}]
  @typedoc "Only a texture that holds sunlight has `afterglow`, the colors that do."
  @type packed :: %{
          required(:upright) => boolean(),
          required(:motion) => number(),
          required(:top) => drawings(),
          required(:side) => drawings(),
          required(:bottom) => drawings(),
          optional(:afterglow) => [color(), ...]
        }

  @side 8
  @bytes @side * @side * 3
  @max_weight 16
  @max_motion 3.875

  defguardp is_motion(motion)
            when is_number(motion) and motion >= 0 and motion <= @max_motion

  @doc "Checks a texture and turns its letters into pixels."
  @spec pack(t()) :: {:ok, packed()} | {:error, String.t()}
  def pack(%__MODULE__{} = texture) do
    top = texture.top || texture.side

    with :ok <- check_upright(texture.upright),
         :ok <- check_motion(texture.motion),
         {:ok, inks} <- Drawing.inks("texture", texture.palette, fn {r, g, b} -> <<r, g, b>> end),
         # Plugins compiled before this field existed hold textures without it.
         {:ok, lasting} <- lasting(Map.get(texture, :afterglow, []), texture.palette),
         {:ok, side} <- face(:side, texture.side, inks),
         {:ok, top} <- face(:top, top, inks),
         {:ok, bottom} <- face(:bottom, texture.bottom || texture.top || texture.side, inks) do
      {:ok,
       Map.merge(lasting, %{
         upright: texture.upright,
         motion: texture.motion,
         top: top,
         side: side,
         bottom: bottom
       })}
    end
  end

  def pack(_), do: {:error, "texture must be a Wyram.Block.Texture"}

  @spec valid_packed?(term()) :: boolean()
  def valid_packed?(%{afterglow: [_ | _] = colors} = packed),
    do: Enum.all?(colors, &color?/1) and valid_packed?(Map.delete(packed, :afterglow))

  def valid_packed?(%{upright: upright, motion: motion} = packed)
      when is_boolean(upright) and is_motion(motion) and map_size(packed) == 5,
      do: Enum.all?([:top, :side, :bottom], &valid_drawings?(packed[&1]))

  def valid_packed?(_), do: false

  @doc "The color of drawings seen from far away."
  @spec average(drawings()) :: color()
  def average(drawings) do
    total = drawings |> Enum.map(&elem(&1, 0)) |> Enum.sum()

    sums =
      Enum.reduce(drawings, {0.0, 0.0, 0.0}, fn {weight, pixels}, sums ->
        for <<r, g, b <- pixels>>, reduce: sums do
          {x, y, z} -> {x + weight * light(r), y + weight * light(g), z + weight * light(b)}
        end
      end)

    count = total * @side * @side
    sums |> Tuple.to_list() |> Enum.map(&shade(&1 / count)) |> List.to_tuple()
  end

  # Averages follow the amount of light, which is not proportional to color values.
  defp light(value) when value <= 10, do: value / 255 / 12.92
  defp light(value), do: :math.pow((value / 255 + 0.055) / 1.055, 2.4)

  defp shade(light) when light <= 0.0031308, do: round(light * 12.92 * 255)
  defp shade(light), do: round((1.055 * :math.pow(light, 1 / 2.4) - 0.055) * 255)

  defp check_upright(upright) when is_boolean(upright), do: :ok
  defp check_upright(_), do: {:error, "texture upright must be a boolean"}

  defp check_motion(motion) when is_motion(motion), do: :ok
  defp check_motion(_), do: {:error, "texture motion must be a number from 0 to #{@max_motion}"}

  defp lasting([], _palette), do: {:ok, %{}}

  defp lasting(letters, palette) when is_list(letters) do
    if Enum.all?(letters, &is_map_key(palette, &1)),
      do: {:ok, %{afterglow: letters |> Enum.map(&palette[&1]) |> Enum.uniq()}},
      else: lasting(nil, palette)
  end

  defp lasting(_, _),
    do: {:error, "texture afterglow must be a list of letters from its palette, such as [:h]"}

  defp color?({r, g, b}), do: r in 0..255 and g in 0..255 and b in 0..255
  defp color?(_), do: false

  defp face(name, drawing, inks) when is_binary(drawing), do: face(name, [{1, drawing}], inks)

  defp face(name, [_ | _] = drawings, inks) do
    if valid_weights?(drawings) do
      draw_all(name, drawings, inks)
    else
      {:error,
       "texture #{name} needs {weight, drawing} pairs whose weights are positive integers " <>
         "with a sum of #{@max_weight} at most"}
    end
  end

  defp face(name, _, _), do: {:error, "texture #{name} needs a drawing"}

  defp draw_all(_name, [], _inks), do: {:ok, []}

  defp draw_all(name, [{weight, drawing} | rest], inks) do
    with {:ok, pixels} <- Drawing.paint("texture #{name}", drawing, @side, inks),
         {:ok, done} <- draw_all(name, rest, inks),
         do: {:ok, [{weight, pixels} | done]}
  end

  defp valid_drawings?([_ | _] = drawings) do
    valid_weights?(drawings) and
      Enum.all?(drawings, fn {_, pixels} -> is_binary(pixels) and byte_size(pixels) == @bytes end)
  end

  defp valid_drawings?(_), do: false

  defp valid_weights?(drawings) do
    Enum.all?(drawings, &match?({weight, _} when is_integer(weight) and weight > 0, &1)) and
      drawings |> Enum.map(&elem(&1, 0)) |> Enum.sum() <= @max_weight
  end
end
