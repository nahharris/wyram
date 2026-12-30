defmodule Wyram.Item.Strikes do
  @moduledoc """
  The trait of a `Wyram.Item` to fight with: which `Wyram.Character.Weapon` it is in the hand.

  A plugin names the declaration as `weapon:`. The compiled trait has its full ID.
  """
  defstruct weapon: nil

  @type t :: %__MODULE__{weapon: String.t()}
end
