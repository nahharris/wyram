defmodule Wyram.Character.Action do
  @moduledoc """
  An ability in progress. It controls the creature until it ends.

  The client receives everything except `owner`, to draw the action. Keep anything else in the
  ability's private state, or publish it with `Wyram.Character.Turn.show/3`. The engine counts
  `elapsed`, in seconds.

  `target` is where the feet are when the action ends, or nil. Between two steps the client moves the
  creature on by itself, and it never draws it past this place, on any axis. So give a target only while
  the creature moves toward it. `Wyram.Character.Turn.start/3` keeps it inside the world.
  """
  alias Wyram.Character.Plain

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
  def valid?(
        %__MODULE__{
          owner: _,
          kind: kind,
          phase: phase,
          elapsed: elapsed,
          duration: duration,
          target: target,
          local_direction: direction
        } = action
      )
      when map_size(action) == 8 do
    Plain.name?(kind) and Plain.name?(phase) and
      (direction == nil or Plain.name?(direction)) and
      Plain.number?(elapsed, 0, 1.0e6) and Plain.number?(duration, 0, 1.0e6) and
      (target == nil or Plain.vector?(target))
  end

  def valid?(_), do: false
end
