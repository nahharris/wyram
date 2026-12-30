defmodule Wyram.Item.Places do
  @moduledoc """
  The trait of a `Wyram.Item` that becomes a block where its player puts it.

  A plugin names the declaration as `block:`. The compiled trait has its full ID.
  """
  defstruct block: nil

  @type t :: %__MODULE__{block: String.t()}
end
