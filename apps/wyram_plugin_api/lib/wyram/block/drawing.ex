defmodule Wyram.Block.Drawing do
  @moduledoc false
  # Pictures written as lines of letters, with a palette that colors the letters.

  # Installed plugins may only name atoms that exist, so this module lists all of them.
  @letters Enum.map(Enum.concat(?a..?z, ?A..?Z), &String.to_atom(<<&1>>))

  @doc "Turns a palette into the bytes of each letter's pixel, using `encode`."
  def inks(label, palette, encode) when is_map(palette) and map_size(palette) > 0 do
    if Enum.all?(palette, fn {name, color} -> name in @letters and color?(color) end) do
      {:ok,
       Map.new(palette, fn {name, color} ->
         <<letter>> = Atom.to_string(name)
         {letter, encode.(color)}
       end)}
    else
      palette_error(label)
    end
  end

  def inks(label, _, _), do: palette_error(label)

  def paint(label, drawing, side, inks) when is_binary(drawing) do
    lines = String.split(drawing, "\n", trim: true)

    cond do
      length(lines) != side ->
        {:error, "a drawing of #{label} must have #{side} lines"}

      Enum.any?(lines, &(byte_size(&1) != side)) ->
        {:error, "each line of #{label} must have #{side} letters"}

      true ->
        color(label, Enum.join(lines), inks)
    end
  end

  def paint(label, _, _, _), do: {:error, "#{label} needs a drawing"}

  defp color(label, letters, inks) do
    case Enum.find(:binary.bin_to_list(letters), &(not is_map_key(inks, &1))) do
      nil ->
        {:ok, for(<<letter <- letters>>, into: <<>>, do: Map.fetch!(inks, letter))}

      letter ->
        {:error, "#{label} uses #{inspect(<<letter>>)}, which its palette lacks"}
    end
  end

  defp palette_error(label),
    do:
      {:error, "#{label} palette must map single letters to RGB colors, such as %{a: {1, 2, 3}}"}

  defp color?({r, g, b}), do: r in 0..255 and g in 0..255 and b in 0..255
  defp color?(_), do: false
end
