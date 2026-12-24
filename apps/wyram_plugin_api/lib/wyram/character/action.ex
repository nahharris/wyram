defmodule Wyram.Character.Action do
  @moduledoc """
  An ability in progress. It controls the creature until it ends.

  The client receives everything except `owner`, to draw the action. Keep anything else in the
  ability's private state. The engine counts `elapsed`, in seconds.
  """
  @enforce_keys [:owner, :kind]
  defstruct [
    :owner,
    :kind,
    phase: :active,
    elapsed: 0.0,
    duration: 0.0,
    target: nil,
    local_direction: nil
  ]

  @type t :: %__MODULE__{
          owner: module(),
          kind: atom(),
          phase: atom(),
          elapsed: number(),
          duration: number(),
          target: {number(), number(), number()} | nil,
          local_direction: atom()
        }

  @doc false
  def valid?(%__MODULE__{} = action) do
    name?(action.kind) and name?(action.phase) and
      (action.local_direction == nil or name?(action.local_direction)) and
      seconds?(action.elapsed) and
      seconds?(action.duration) and target?(action.target)
  end

  def valid?(_), do: false

  @doc false
  # Names reach the client as text, which these atoms would not.
  def name?(name), do: is_atom(name) and name not in [nil, true, false]

  defp seconds?(value), do: is_number(value) and value >= 0 and value <= 1.0e6
  defp target?(nil), do: true

  defp target?({x, y, z}),
    do: Enum.all?([x, y, z], &(is_number(&1) and abs(&1) <= 1_000_000))

  defp target?(_), do: false
end
