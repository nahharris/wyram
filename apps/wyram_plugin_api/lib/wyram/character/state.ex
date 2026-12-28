defmodule Wyram.Character.State do
  @moduledoc "Pure fixed-step character authority, independent of actor ownership and presentation."
  alias Wyram.Block.Ref

  alias Wyram.Character.{
    Action,
    Body,
    Contact,
    Definition,
    Gadget,
    Hit,
    Immersion,
    Plain,
    Runner,
    Strike,
    Style,
    Touch,
    Weapon
  }

  alias Wyram.Entity.Shot

  @tick_ms 20
  # At most 31 fields. A larger map is slower to change, and every step changes this one.
  defstruct position: {0.5, 71.38, 0.5},
            velocity: {0.0, 0.0, 0.0},
            body: nil,
            abilities: [],
            poses: %{},
            contact: nil,
            model: "default",
            grounded: false,
            transition: :idle,
            transition_time: 0.0,
            last_posture: :stand,
            action: nil,
            unavailable: false,
            mode: :walk,
            play_mode: :creative,
            survival: %{health: 1.0, thirst: 1.0, hunger: 1.0, breath: 1.0},
            harm_sequence: 0,
            respawn: nil,
            liquids: %{burn: nil, drink: nil},
            # The hits that wait for the next step, what the abilities struck with and shot in this one, and those
            # whose strikes landed in the last one. `style` is that of empty hands, and `worn` the gadgets.
            # `arms` says whether a gesture of the weapon or of a gadget uses the arms, and `front` where an
            # ability turned the body in the last step, or nil when it followed the look. A missed strike leaves
            # the creature `open` for that many more seconds, whatever it takes in its hands, and no block comes up
            # for `down` more seconds after one was knocked open.
            combat: %{
              hits: [],
              strikes: [],
              shots: [],
              landed: [],
              style: nil,
              weapon: nil,
              worn: [nil, nil, nil],
              arms: nil,
              front: nil,
              open: 0.0,
              down: 0.0
            },
            start: {0.5, 71.38, 0.5},
            carried: false,
            posture: :stand,
            radius: 0.28,
            height: 1.8,
            eye_height: 1.62,
            yaw: 0.0,
            pitch: -0.15,
            sequence: 0,
            input_sequence: 0,
            epoch: 0

  @typedoc """
  `:survival` is for a player that can be harmed and has needs, `:mortal` for any other creature that can be
  harmed, and `:creative` for one that can't.
  """
  @type play_mode :: :creative | :survival | :mortal
  @type vector :: {number(), number(), number()}
  @type t :: %__MODULE__{
          position: vector(),
          velocity: vector(),
          body: Body.t(),
          abilities: [map()],
          poses: %{String.t() => String.t()},
          contact: Contact.t() | nil,
          model: String.t(),
          grounded: boolean(),
          transition: atom(),
          transition_time: number(),
          last_posture: atom(),
          action: Action.t() | nil,
          unavailable: boolean(),
          mode: atom(),
          play_mode: play_mode(),
          survival: %{health: float(), thirst: float(), hunger: float(), breath: float()},
          harm_sequence: non_neg_integer(),
          respawn: non_neg_integer() | nil,
          liquids: %{burn: String.t() | nil, drink: String.t() | nil},
          combat: %{
            hits: [Hit.t()],
            strikes: [{module(), Strike.t()}],
            shots: [{module(), Shot.t()}],
            landed: [module()],
            style: Style.t() | nil,
            weapon: Weapon.t() | nil,
            worn: [Gadget.t() | nil],
            arms: :weapon | :gadget | nil,
            front: number() | nil,
            open: number(),
            down: number()
          },
          start: vector(),
          carried: boolean(),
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
  @typedoc "A body to move, or a line to look along, from one point by a distance."
  @type query :: {vector(), vector(), number(), number()} | {:ray, vector(), vector()}
  @type touched :: {Touch.t() | nil, Touch.t() | nil, Touch.t() | nil}
  @typedoc """
  What a sweep found, with an immersion where the body ends up in a liquid, and around that with a
  slowing where it ends up in something that slows it.
  """
  @type result ::
          {vector(), {boolean(), boolean(), boolean()}, boolean(), touched()}
          | {result(), Immersion.t()}
          | {result(), float()}
  @doc "A creature made of a body and abilities, in the order in which they run."
  @spec new(Body.t(), [Wyram.Ability.settings()], vector()) :: t()
  def new(%Body{} = body, abilities, position) do
    {height, eye} = body.postures.stand

    %__MODULE__{
      body: body,
      abilities: Runner.entries(abilities),
      position: position,
      start: position,
      radius: body.radius,
      height: height,
      eye_height: eye
    }
  end

  @spec new(Definition.t()) :: t()
  def new(%Definition{} = definition) do
    abilities = Style.abilities(definition.style) ++ definition.abilities
    creature = new(definition.body, abilities, definition.position)

    %{
      creature
      | combat: %{creature.combat | style: definition.style},
        model: definition.model,
        poses: definition.poses,
        liquids: %{
          burn: definition.burn && Ref.canonical_id(definition.burn),
          drink: definition.drink && Ref.canonical_id(definition.drink)
        },
        yaw: definition.yaw,
        pitch: definition.pitch
    }
    |> hold(definition.weapon)
    |> wear([definition.gadget, nil, nil])
  end

  @doc "The authoritative timestep; render frequency never changes jump integration."
  @spec tick_ms() :: pos_integer()
  def tick_ms, do: @tick_ms

  @doc "Hold the creature in place for a step in which terrain could not be read."
  @spec freeze(t()) :: t()
  def freeze(state) do
    %{
      state
      | velocity: {0.0, 0.0, 0.0},
        grounded: false,
        carried: false,
        unavailable: true,
        action: nil,
        sequence: state.sequence + 1
    }
  end

  @doc """
  Give the creature a hit. It counts in its next step, after the ones it already got. Where terrain is
  missing that step doesn't happen, and the hit waits for the one that does.
  """
  @spec hit(t(), Hit.t()) :: t()
  def hit(state, %Hit{} = hit) do
    if not Hit.valid?(hit), do: raise(ArgumentError, "invalid hit #{inspect(hit)}")
    update_in(state.combat.hits, &(&1 ++ [hit]))
  end

  @doc """
  Put this weapon in the hands of the creature, or nothing for nil. The abilities of its style take the place
  of those that the creature fought with before and begin anew, so a charge is lost. Nothing changes when it
  holds that already.
  """
  @spec hold(t(), Weapon.t() | nil) :: t()
  def hold(%{combat: %{weapon: same}} = state, same), do: state

  def hold(%{combat: combat} = state, weapon) do
    before = Style.abilities(style(combat))
    combat = %{combat | weapon: weapon, strikes: [], shots: [], landed: [], arms: nil, front: nil}
    owners = Enum.map(before, & &1.__struct__)

    %{
      state
      | combat: combat,
        action: if(state.action && state.action.owner not in owners, do: state.action),
        abilities:
          Runner.draw(Style.abilities(style(combat))) ++
            Enum.drop(state.abilities, length(before))
    }
  end

  @doc """
  Put these gadgets into the three slots of the creature, nil for an empty one. The abilities of a gadget run
  as early as they may and see the key of their slot. They begin anew in another slot, and end when the
  gadget is taken off. Two gadgets with the same ability don't work together: the one in the first slot does.
  """
  @spec wear(t(), [Gadget.t() | nil]) :: t()
  def wear(%{combat: %{worn: same}} = state, same), do: state

  def wear(%{combat: combat} = state, [_, _, _] = worn) do
    present = for %{slot: nil, ability: ability} <- state.abilities, do: ability
    {worn, _} = Enum.map_reduce(worn, present, &fitting/2)
    slots = Enum.zip([1..3, combat.worn, worn])
    changed = for {slot, before, now} <- slots, before != now, do: slot
    {gone, kept} = Enum.split_with(state.abilities, &(&1.slot in changed))
    {style, own} = Enum.split(kept, length(Style.abilities(style(combat))))

    own =
      for {slot, _, %Gadget{abilities: abilities}} <- slots,
          slot in changed,
          entry <- Runner.draw(abilities, slot),
          reduce: own,
          do: (own -> Gadget.put_in_order(entry, own, & &1.ability))

    owners = Enum.map(gone, & &1.ability)

    %{
      state
      | combat: %{combat | worn: worn, arms: nil},
        action: if(state.action && state.action.owner not in owners, do: state.action),
        abilities: style ++ own
    }
  end

  defp fitting(nil, present), do: {nil, present}

  defp fitting(gadget, present) do
    modules = Enum.map(gadget.abilities, & &1.__struct__)

    if Enum.any?(modules, &(&1 in present)),
      do: {nil, present},
      else: {gadget, modules ++ present}
  end

  defp style(%{weapon: %Weapon{style: style}}), do: style
  defp style(%{style: style}), do: style

  @doc "Put the creature somewhere else, at rest, with everything its abilities remember reset."
  @spec teleport(t(), vector(), {number(), number()}, non_neg_integer()) :: t()
  def teleport(state, position, {yaw, pitch}, epoch) do
    %{
      state
      | position: position,
        velocity: {0.0, 0.0, 0.0},
        grounded: false,
        unavailable: false,
        contact: nil,
        combat: %{
          state.combat
          | hits: [],
            strikes: [],
            shots: [],
            landed: [],
            arms: nil,
            front: nil,
            open: 0.0,
            down: 0.0
        },
        abilities: Runner.anew(state.abilities),
        mode: :walk,
        carried: false,
        transition: :idle,
        transition_time: 0.0,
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
      weapon: state.combat.weapon && state.combat.weapon.id,
      worn: Enum.map(state.combat.worn, &(&1 && &1.id)),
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
      play_mode: state.play_mode,
      health: state.survival.health,
      thirst: state.survival.thirst,
      breath: state.survival.breath,
      hunger: state.survival.hunger,
      harm_sequence: state.harm_sequence,
      action: snapshot_action(state.action),
      shown: snapshot_shown(state.abilities),
      pose: snapshot_pose(state),
      facing: Runner.facing(state),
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
    |> encode()
  end

  defp snapshot_shown(abilities),
    do: for(%{shown: {kind, data}} <- abilities, do: %{kind: kind, data: encode(data)})

  # The client knows poses by their ID. A name that this creature has no pose for shows none.
  defp snapshot_pose(state) do
    with {name, seconds, elapsed, part} <- Runner.pose(state),
         id when id != nil <- pose_id(state, Atom.to_string(name)) do
      Map.reject(%{id: id, elapsed: elapsed, seconds: seconds, part: part}, fn {_, value} ->
        value == nil
      end)
    else
      _ -> nil
    end
  end

  defp pose_id(state, name) do
    [style(state.combat) | state.combat.worn]
    |> Enum.find_value(&(&1 && &1.poses[name]))
    |> Kernel.||(state.poses[name])
  end

  defp encode(fields), do: Map.new(fields, fn {key, value} -> {key, Plain.encode(value)} end)
end
