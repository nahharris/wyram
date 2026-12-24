defmodule Wyram.Character.Turn do
  @moduledoc """
  What an ability sees and changes in one step. See `Wyram.Ability` for the order of a step.

  To read:

  - `creature`: position, velocity, `grounded`, posture, look and `body`. Changes to it are ignored.
  - `input`: what the player or controller wants.
  - `settings`: the ability's own struct.
  - `dt`: the length of a step in seconds.
  - `answers`: answers to the ability's queries, in `update/1`.
  - `contact`: what the creature touched, in this step in `settle/1` and in the last step before
    that. It is nil before the first step.

  To change, directly or with the functions here:

  - `state`: private to the ability.
  - `action`: the creature's action, or nil.
  - `posture`: the posture the ability wants, in `update/1`.
  - `motion`: the proposed `Wyram.Character.Motion`, in `move/1` and `settle/1`.
  """
  alias Wyram.Character.{Action, Body, Contact, Input, Motion, State}

  @enforce_keys [:ability, :creature, :input, :settings]
  defstruct [
    :ability,
    :creature,
    :input,
    :settings,
    :state,
    :action,
    :posture,
    :motion,
    :contact,
    dt: 0.02,
    answers: %{},
    free: true
  ]

  @type t :: %__MODULE__{
          ability: module(),
          creature: State.t(),
          input: Input.t(),
          settings: struct(),
          state: term(),
          action: Action.t() | nil,
          posture: Body.posture() | nil,
          motion: Motion.t() | nil,
          contact: Contact.t() | nil,
          dt: float(),
          answers: %{optional(term()) => Contact.t()},
          free: boolean()
        }

  @doc "Whether this ability's own action is in progress."
  @spec acting?(t()) :: boolean()
  def acting?(%__MODULE__{action: %Action{owner: owner}, ability: ability}), do: owner == ability
  def acting?(_), do: false

  @doc """
  Start an action, in `update/1` or `settle/1`. Starting again replaces this ability's own action.

  Nothing happens while an ability listed earlier acts. Check `turn.action` first if the ability
  shouldn't take over from later ones either. `fields` are those of `Wyram.Character.Action`.
  """
  @spec start(t(), atom(), keyword()) :: t()
  def start(turn, kind, fields \\ [])
  def start(%__MODULE__{free: false} = turn, _kind, _fields), do: turn

  def start(%__MODULE__{} = turn, kind, fields),
    do: %{turn | action: struct!(Action, [owner: turn.ability, kind: kind] ++ fields)}

  @doc "End this ability's own action. Actions of others are left alone."
  @spec stop(t()) :: t()
  def stop(turn), do: if(acting?(turn), do: %{turn | action: nil}, else: turn)

  @doc """
  Ask for a posture for this step, in `update/1`. Ask again every step to keep it.

  During an action only its owner's wish counts. Otherwise the first ability in the list that asks
  decides. Without a wish the creature stands. It stays as it is while there is no room.
  """
  @spec posture(t(), Body.posture()) :: t()
  def posture(turn, posture), do: %{turn | posture: posture}

  @doc "Change fields of the proposed motion, in `move/1` or `settle/1`."
  @spec move(t(), keyword()) :: t()
  def move(turn, changes), do: %{turn | motion: struct!(turn.motion, changes)}
end
