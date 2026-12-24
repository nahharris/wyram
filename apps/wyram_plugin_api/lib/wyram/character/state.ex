defmodule Wyram.Character.State do
  @moduledoc "Pure fixed-step character authority, independent of actor ownership and presentation."
  alias Wyram.Character.{
    Action,
    Body,
    Contact,
    Definition,
    Flight,
    Input,
    Legacy,
    Plain,
    Profile,
    Runner
  }

  @tick_ms 20
  defstruct position: {0.5, 71.38, 0.5},
            velocity: {0.0, 0.0, 0.0},
            profile: nil,
            body: nil,
            abilities: [],
            contact: nil,
            model: "default",
            grounded: false,
            jump_held: false,
            flight_request: 0,
            jump_pending: nil,
            jump_origin: nil,
            transition: :idle,
            transition_time: 0.0,
            last_posture: :stand,
            climb_held: false,
            roll_held: false,
            roll_cooldown: 0.0,
            action: nil,
            unavailable: false,
            mode: :walk,
            posture: :stand,
            radius: 0.28,
            height: 1.8,
            eye_height: 1.62,
            yaw: 0.0,
            pitch: -0.15,
            sequence: 0,
            input_sequence: 0,
            epoch: 0

  @type vector :: {number(), number(), number()}
  @type t :: %__MODULE__{
          position: vector(),
          velocity: vector(),
          profile: Profile.t() | nil,
          body: Body.t(),
          abilities: [map()],
          contact: Contact.t() | nil,
          model: String.t(),
          grounded: boolean(),
          jump_held: boolean(),
          flight_request: non_neg_integer(),
          jump_pending: number() | nil,
          jump_origin: vector() | nil,
          transition: atom(),
          transition_time: number(),
          last_posture: atom(),
          climb_held: boolean(),
          roll_held: boolean(),
          roll_cooldown: number(),
          action: Action.t() | map() | nil,
          unavailable: boolean(),
          mode: atom(),
          posture: atom(),
          radius: number(),
          height: number(),
          eye_height: number(),
          yaw: number(),
          pitch: number(),
          sequence: non_neg_integer(),
          input_sequence: non_neg_integer(),
          epoch: non_neg_integer()
        }
  @type query :: {vector(), vector(), number(), number()}
  @type result :: {vector(), {boolean(), boolean(), boolean()}, boolean()}
  @doc "A creature made of a body and abilities, in the order in which they run."
  @spec new(Body.t(), [Wyram.Ability.settings()], vector()) :: t()
  def new(%Body{} = body, abilities, position) do
    {height, eye} = body.postures.stand

    %__MODULE__{
      body: body,
      abilities: Runner.entries(abilities),
      position: position,
      radius: body.radius,
      height: height,
      eye_height: eye
    }
  end

  @spec new(Definition.t()) :: t()
  def new(%Definition{} = definition) do
    state =
      if definition.profile,
        do: new(definition.profile, definition.position),
        else: new(definition.body, definition.abilities, definition.position)

    %{state | model: definition.model, yaw: definition.yaw, pitch: definition.pitch}
  end

  @spec new(Profile.t(), vector()) :: t()
  def new(%Profile{} = profile, position),
    do: %{new(Legacy.body(profile), [], position) | profile: profile}

  @doc "The authoritative timestep; render frequency never changes jump integration."
  @spec tick_ms() :: pos_integer()
  def tick_ms, do: @tick_ms

  @spec prepare(t(), Input.t()) :: {t(), query()}
  def prepare(state, input) do
    state = Flight.begin(state, input)
    if state.mode == :fly, do: Flight.prepare(state, input), else: Legacy.move(state, input)
  end

  @spec finish(t(), result()) :: t()
  def finish(state, {_, _, _} = result) do
    next = Legacy.settle(state, result)
    Flight.landed(next, next.grounded)
  end

  @doc "Hold the creature in place for a step in which terrain could not be read."
  @spec freeze(t()) :: t()
  def freeze(state) do
    %{
      state
      | velocity: {0.0, 0.0, 0.0},
        grounded: false,
        unavailable: true,
        action: nil,
        sequence: state.sequence + 1
    }
  end

  @doc "Put the creature somewhere else, at rest, with everything its abilities remember reset."
  @spec teleport(t(), vector(), {number(), number()}, non_neg_integer()) :: t()
  def teleport(state, position, {yaw, pitch}, epoch) do
    %{
      state
      | position: position,
        velocity: {0.0, 0.0, 0.0},
        grounded: false,
        contact: nil,
        abilities: state.abilities |> Enum.map(& &1.settings) |> Runner.entries(),
        jump_held: false,
        flight_request: 0,
        mode: :walk,
        jump_pending: nil,
        jump_origin: nil,
        transition: :idle,
        transition_time: 0.0,
        climb_held: false,
        roll_held: false,
        action: nil,
        sequence: state.sequence + 1,
        input_sequence: 0,
        epoch: epoch,
        yaw: yaw,
        pitch: pitch
    }
  end

  @spec snapshot(t()) :: map()
  def snapshot(state) do
    {x, y, z} = state.position

    %{
      x: x,
      y: y + state.eye_height,
      z: z,
      feet: Tuple.to_list(state.position),
      model: state.model,
      standing_height: elem(state.body.postures.stand, 0),
      velocity: Tuple.to_list(state.velocity),
      eye_height: state.eye_height,
      height: state.height,
      radius: state.radius,
      yaw: state.yaw,
      pitch: state.pitch,
      sequence: state.sequence,
      input_sequence: state.input_sequence,
      epoch: state.epoch,
      grounded: state.grounded,
      unavailable: state.unavailable,
      mode: state.mode,
      action: snapshot_action(state.action),
      shown: snapshot_shown(state.abilities),
      posture: state.posture,
      transition: state.transition
    }
  end

  defp snapshot_action(nil), do: nil

  # The client reads a missing field as its default, but can't read an empty one.
  defp snapshot_action(%Action{} = action) do
    action
    |> Map.from_struct()
    |> Map.delete(:owner)
    |> Map.reject(fn {_, value} -> value == nil end)
    |> snapshot_action()
  end

  defp snapshot_action(action), do: encode(action)

  defp snapshot_shown(abilities),
    do: for(%{shown: {kind, data}} <- abilities, do: %{kind: kind, data: encode(data)})

  defp encode(fields), do: Map.new(fields, fn {key, value} -> {key, Plain.encode(value)} end)
end
