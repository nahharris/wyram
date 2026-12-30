defmodule Wyram.Item.Worn do
  @moduledoc """
  The trait of a `Wyram.Item` for a gadget slot: which `Wyram.Character.Gadget` it is there.

  A plugin names the declaration as `gadget:`. The compiled trait has its full ID.
  """
  defstruct gadget: nil

  @type t :: %__MODULE__{gadget: String.t()}
end
