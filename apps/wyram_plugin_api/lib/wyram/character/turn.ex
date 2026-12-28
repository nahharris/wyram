defmodule Wyram.Character.Turn do
  @moduledoc """
  What an ability sees and changes in one step. See `Wyram.Ability` for the order of a step.

  To read:

  - `creature`: position, velocity, `grounded`, `carried`, posture, look and `body`. Changes to it are
    ignored.
  - `input`: what the player or controller wants.
  - `settings`: the ability's own struct.
  - `others`: whoever else is near, the nearest first, in `decide/1`; see `t:other/0`.
  - `dt`: the length of a step in seconds.
  - `answers`: answers to the ability's queries, in `update/1` and `arrive/1`.
  - `arrival`: the `Wyram.Character.Contact` of the step so far, in `arrival_queries/1` and
    `arrive/1`. Its `position` is where the creature would end up; `creature.position` is still
    where it came from.
  - `contact`: what the creature touched, in this step in `settle/1` and in the last step before
    that. It is nil before the first step.

  To change, directly or with the functions here:

  - `state`: private to the ability.
  - `input`: what the creature wants, in `decide/1`. Later phases can only read it.
  - `hits`: each `Wyram.Character.Hit` the creature takes in this step. An ability can lower them in
    `update/1`. Later phases see what is left.
  - `strike`: what the ability strikes with in this step, in `update/1`; see `strike/2`.
  - `knocked`: for how long the ability is knocked open in this step, in `update/1`; see `knock/2`.
  - `shot`: what the ability shoots in this step, in `update/1`; see `shoot/2`.
  - `action`: the creature's action, or nil.
  - `shown`: what the ability publishes for presentation; see `show/3`.
  - `posture`: the posture the ability wants, in `update/1`.
  - `pose`: the pose the ability wants, or nil when it asks for nothing; see `pose/3`.
  - `facing`: where the ability turns the body, or nil when it follows the look; see `face/2`.
  - `motion`: the proposed `Wyram.Character.Motion`, in `move/1` and `settle/1`.
  - `destination`: another end for this step, in `arrive/1`; see `redirect/2` and `stay/1`.

  Return the turn you got, with changes. A turn with missing or extra fields is invalid.
  """
  alias Wyram.Character.{Action, Body, Contact, Hit, Input, Motion, Plain, Query, State, Strike}
  alias Wyram.Entity.Shot

  @enforce_keys [:ability, :creature, :input, :settings]
  defstruct [
    :ability,
    :creature,
    :input,
    :settings,
    :state,
    :action,
    :shown,
    :posture,
    :pose,
    :facing,
    :motion,
    :contact,
    :arrival,
    :destination,
    :strike,
    :shot,
    knocked: 0.0,
    dt: 0.02,
    answers: %{},
    others: [],
    hits: [],
    free: true
  ]

  @type vector :: {number(), number(), number()}
  @typedoc """
  Another creature up to 64 blocks away on each axis: its feet, its size, and whether a player controls it.
  """
  @type other :: %{
          id: String.t(),
          position: vector(),
          velocity: vector(),
          radius: number(),
          height: number(),
          played: boolean()
        }
  @type t :: %__MODULE__{
          ability: module(),
          creature: State.t(),
          input: Input.t(),
          settings: struct(),
          state: term(),
          action: Action.t() | nil,
          shown: {atom(), map()} | nil,
          posture: Body.posture() | nil,
          pose: {atom(), number() | nil, number() | nil} | :none | nil,
          facing: number() | nil,
          motion: Motion.t() | nil,
          contact: Contact.t() | nil,
          arrival: Contact.t() | nil,
          destination: vector() | :stay | nil,
          strike: Strike.t() | nil,
          shot: Shot.t() | nil,
          knocked: number(),
          dt: float(),
          answers: %{optional(term()) => Query.answer()},
          others: [other()],
          hits: [Hit.t()],
          free: boolean()
        }

  # A turn that an ability returned has to have exactly the fields it got.
  @fields [
    :__struct__
    | [:ability, :creature, :input, :settings, :state, :action, :shown] ++
        [:posture, :pose, :facing, :motion, :contact, :arrival, :destination, :dt] ++
        [:answers, :others, :hits, :strike, :shot, :knocked, :free]
  ]

  @doc false
  def whole?(%{unquote_splicing(Enum.map(@fields, &{&1, quote(do: _)}))} = turn),
    do: map_size(turn) == unquote(length(@fields))

  def whole?(_), do: false

  @doc "Whether this ability's own action is in progress."
  @spec acting?(t()) :: boolean()
  def acting?(%__MODULE__{action: %Action{owner: owner}, ability: ability}), do: owner == ability
  def acting?(_), do: false

  @doc """
  Start an action, in any callback that returns a turn. Starting again replaces this ability's own
  action.

  Nothing happens while an ability listed earlier acts. Check `turn.action` first if the ability
  shouldn't take over from later ones either. `fields` are those of `Wyram.Character.Action`.
  """
  @spec start(t(), atom(), keyword()) :: t()
  def start(turn, kind, fields \\ [])
  def start(%__MODULE__{free: false} = turn, _kind, _fields), do: turn

  def start(%__MODULE__{} = turn, kind, fields) do
    action = struct!(Action, [owner: turn.ability, kind: kind] ++ fields)
    %{turn | action: %{action | target: Plain.inside(action.target)}}
  end

  @doc "End this ability's own action. Actions of others are left alone."
  @spec stop(t()) :: t()
  def stop(turn), do: if(acting?(turn), do: %{turn | action: nil}, else: turn)

  @doc """
  Strike in this step, in `update/1`, with a `Wyram.Character.Strike`. Each ability can strike once in a
  step. A step that doesn't happen because terrain is missing strikes nobody.
  """
  @spec strike(t(), Strike.t()) :: t()
  def strike(turn, strike), do: %{turn | strike: strike}

  @doc """
  Shoot in this step, in `update/1`, with a `Wyram.Entity.Shot`. Each ability can shoot once in a step. A
  step that doesn't happen because terrain is missing shoots nothing.
  """
  @spec shoot(t(), Shot.t()) :: t()
  def shoot(turn, shot), do: %{turn | shot: shot}

  @doc """
  Keep every block of the creature down for that many seconds from this step on, up to 10, in `update/1`.

  `creature.combat.down` says how much of that is left. It belongs to the creature, so nobody gets a shield up
  sooner by taking it off and on again. A shorter time never replaces a longer one.
  """
  @spec knock(t(), number()) :: t()
  def knock(turn, seconds), do: %{turn | knocked: seconds}

  @doc "How many creatures the strike of this ability in the step before landed on."
  @spec landed(t()) :: non_neg_integer()
  def landed(%__MODULE__{creature: creature, ability: ability}),
    do: Enum.count(creature.combat.landed, &(&1 == ability))

  @doc """
  Publish a small piece of data for presentation, with or without an action:

      Turn.show(turn, :rope, anchor: {4.0, 70.0, 2.0}, length: 6.5, state: :attached)

  The client receives it with every snapshot until the ability shows something else, hides it or
  fails, or the creature is teleported. An ability shows one thing at a time. `data` has at most 8
  fields. Each is a number up to a million, a boolean, an atom, a text of at most 64 bytes or a
  vector `{x, y, z}`. It never affects the simulation.
  """
  @spec show(t(), atom(), keyword() | map()) :: t()
  def show(turn, kind, data \\ %{}), do: %{turn | shown: {kind, Map.new(data)}}

  @doc "Stop publishing what `show/3` published."
  @spec hide(t()) :: t()
  def hide(turn), do: %{turn | shown: nil}

  @doc """
  Ask for a posture for this step, in `update/1`. Ask again every step to keep it.

  During an action only its owner's wish counts. Otherwise the first ability in the list that asks
  decides. Without a wish the creature stands. It stays as it is while there is no room.

  An ability that needs a key for something else can keep it from changing the posture. It asks for
  `:stand` and is listed before the ability of that key, as `Wyram.Ability.Hook` is for sneaking.
  """
  @spec posture(t(), Body.posture()) :: t()
  def posture(turn, posture), do: %{turn | posture: posture}

  @doc """
  Ask for a pose for this step, in any callback that returns a turn. Ask again every step to keep it:

      Turn.pose(turn, :hang)
      Turn.pose(turn, :pull_up, seconds: 0.4)

  With `seconds` the pose starts from its beginning and stays that long without asking again. A pose
  that plays once is stretched to fill that time. Asking for another pose, or for nil, ends it early.

  With `part` the ability says itself how far through a pose without a loop the creature is, from 0 to
  1. Use it for a pose that follows a height or an angle instead of the time, and give it in every step.

  The names belong to the ability. A creature lists in `poses` which `Wyram.Character.Pose` it has
  for them. During an action only its owner decides. Otherwise the first ability in the list with a
  pose does. Without a pose, or when the creature has none for the name, the client shows a standard
  one. A pose never affects the simulation.
  """
  @spec pose(t(), atom(), keyword()) :: t()
  def pose(turn, name, options \\ [])
  def pose(turn, nil, _options), do: %{turn | pose: :none}

  def pose(turn, name, options) do
    options = Keyword.validate!(options, seconds: nil, part: nil)
    %{turn | pose: {name, options[:seconds], options[:part]}}
  end

  @doc """
  Turn the body to a yaw in radians for this step, in any callback that returns a turn. Ask again every
  step to keep it. Otherwise the body turns with the look.

  A creature that holds on to a wall can so look around freely. The head still follows the look, as far
  as the neck turns. The same ability decides as for `pose/3`. It never affects the simulation.
  """
  @spec face(t(), number()) :: t()
  def face(turn, yaw), do: %{turn | facing: yaw}

  @doc "Change fields of the proposed motion, in `move/1` or `settle/1`."
  @spec move(t(), keyword()) :: t()
  def move(turn, changes), do: %{turn | motion: change(turn.motion, changes)}

  defp change(motion, []), do: motion
  defp change(motion, [{field, value} | rest]), do: change(%{motion | field => value}, rest)

  @doc """
  End this step at another position of the feet, in `arrive/1`.

  The engine moves the creature there from where it came from, as far as terrain and the speed
  limits of the body allow, and changes its velocity to match. Copy the parts of
  `arrival.position` that are fine: a side that stopped the creature then keeps its impact. After
  that the engine asks `arrive/1` again. Changes to the action in this call don't count.
  """
  @spec redirect(t(), vector()) :: t()
  def redirect(turn, position), do: %{turn | destination: position}

  @doc """
  Leave the creature where it came from in this step, at rest, in `arrive/1`.

  It stands there only if there is still ground. In the air it hangs there, so don't refuse what
  can't be helped. Changes to the action in this call don't count.
  """
  @spec stay(t()) :: t()
  def stay(turn), do: %{turn | destination: :stay}
end
