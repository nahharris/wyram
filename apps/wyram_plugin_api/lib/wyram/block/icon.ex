defmodule Wyram.Block.Icon do
  @moduledoc """
  The picture of a block in the inventory and the hotbar.

  The drawing is sixteen lines of sixteen letters. `palette` names the color of each
  letter from `a` to `z` and `A` to `Z`, and a dot leaves the pixel empty. Blocks without
  an icon show the drawing of their side.
  """

  alias Wyram.Block.Drawing

  defstruct [:palette, :drawing]

  @type t :: %__MODULE__{
          palette: %{atom() => {0..255, 0..255, 0..255}},
          drawing: String.t()
        }

  @side 16
  @bytes @side * @side * 4

  @doc "Checks an icon and turns its letters into rows of RGBA pixels."
  @spec pack(t()) :: {:ok, binary()} | {:error, String.t()}
  def pack(%__MODULE__{} = icon) do
    with {:ok, inks} <- Drawing.inks("icon", icon.palette, fn {r, g, b} -> <<r, g, b, 255>> end) do
      Drawing.paint("icon", icon.drawing, @side, Map.put(inks, ?., <<0, 0, 0, 0>>))
    end
  end

  def pack(_), do: {:error, "icon must be a Wyram.Block.Icon"}

  @spec valid_packed?(term()) :: boolean()
  def valid_packed?(icon), do: is_binary(icon) and byte_size(icon) == @bytes
end
