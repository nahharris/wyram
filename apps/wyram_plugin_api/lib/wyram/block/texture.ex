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
  """

  defstruct [:palette, :side, :top, :bottom, upright: false]

  @type color :: {0..255, 0..255, 0..255}
  @type face :: String.t() | [{pos_integer(), String.t()}]
  @type t :: %__MODULE__{
          palette: %{atom() => color()},
          side: face(),
          top: face() | nil,
          bottom: face() | nil,
          upright: boolean()
        }

  @typedoc "Weighted drawings as rows of RGB bytes."
  @type drawings :: [{pos_integer(), binary()}]
  @type packed :: %{
          upright: boolean(),
          top: drawings(),
          side: drawings(),
          bottom: drawings()
        }

  @side 8
  @bytes @side * @side * 3
  @max_weight 16
  # Installed plugins may only name atoms that exist, so this module lists all of them.
  @letters Enum.map(Enum.concat(?a..?z, ?A..?Z), &String.to_atom(<<&1>>))

  @doc "Checks a texture and turns its letters into pixels."
  @spec pack(t()) :: {:ok, packed()} | {:error, String.t()}
  def pack(%__MODULE__{} = texture) do
    top = texture.top || texture.side

    with :ok <- check_upright(texture.upright),
         {:ok, inks} <- inks(texture.palette),
         {:ok, side} <- face(:side, texture.side, inks),
         {:ok, top} <- face(:top, top, inks),
         {:ok, bottom} <- face(:bottom, texture.bottom || texture.top || texture.side, inks) do
      {:ok, %{upright: texture.upright, top: top, side: side, bottom: bottom}}
    end
  end

  def pack(_), do: {:error, "texture must be a Wyram.Block.Texture"}

  @spec valid_packed?(term()) :: boolean()
  def valid_packed?(%{upright: upright, top: top, side: side, bottom: bottom} = packed)
      when is_boolean(upright) and map_size(packed) == 4,
      do: Enum.all?([top, side, bottom], &valid_drawings?/1)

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

  defp inks(palette) when is_map(palette) and map_size(palette) > 0 do
    Enum.reduce_while(palette, {:ok, %{}}, fn {name, color}, {:ok, inks} ->
      with true <- name in @letters,
           {:ok, pixel} <- pixel(color) do
        <<letter>> = Atom.to_string(name)
        {:cont, {:ok, Map.put(inks, letter, pixel)}}
      else
        _ -> {:halt, palette_error()}
      end
    end)
  end

  defp inks(_), do: palette_error()

  defp palette_error,
    do: {:error, "texture palette must map single letters to RGB colors, such as %{a: {1, 2, 3}}"}

  defp pixel({r, g, b}) when r in 0..255 and g in 0..255 and b in 0..255,
    do: {:ok, <<r, g, b>>}

  defp pixel(_), do: :error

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
    with {:ok, pixels} <- draw(name, drawing, inks),
         {:ok, done} <- draw_all(name, rest, inks),
         do: {:ok, [{weight, pixels} | done]}
  end

  defp draw(name, drawing, inks) when is_binary(drawing) do
    lines = String.split(drawing, "\n", trim: true)

    cond do
      length(lines) != @side ->
        {:error, "a drawing of texture #{name} must have #{@side} lines"}

      Enum.any?(lines, &(byte_size(&1) != @side)) ->
        {:error, "each line of texture #{name} must have #{@side} letters"}

      true ->
        paint(name, Enum.join(lines), inks)
    end
  end

  defp draw(name, _, _), do: {:error, "texture #{name} needs a drawing"}

  defp paint(name, letters, inks) do
    case Enum.find(:binary.bin_to_list(letters), &(not is_map_key(inks, &1))) do
      nil ->
        {:ok, for(<<letter <- letters>>, into: <<>>, do: Map.fetch!(inks, letter))}

      letter ->
        {:error, "texture #{name} uses #{inspect(<<letter>>)}, which its palette lacks"}
    end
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
