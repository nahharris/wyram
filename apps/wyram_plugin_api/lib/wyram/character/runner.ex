defmodule Wyram.Character.Runner do
  @moduledoc false
  # Runs the abilities of one creature through the phases of a step. It accepts only the changes
  # the contract allows, so an ability can't move a creature through terrain or stop the others.
  require Logger
  alias Wyram.Ability
  alias Wyram.Character.{Action, Body, Contact, Input, Motion, Query, State, Turn}
  @dt State.tick_ms() / 1000

  # An ability of a living creature: its settings, private state, and whether a failure of it was
  # already logged. A creature steps 50 times a second, so repeating the log would flood it.
  def entries(abilities),
    do: Enum.map(abilities, &%{settings: &1, state: Ability.initial_state(&1), reported: false})

  # Letting go of the controls ends every action.
  def begin(creature, %{cancel_actions: true} = input),
    do: {%{creature | action: nil}, Input.release(input)}

  def begin(creature, input), do: {creature, input}

  def queries(creature, input) do
    creature.abilities
    |> Enum.with_index()
    |> Enum.reduce({creature, []}, fn {_, index}, {creature, asked} ->
      turn = turn(creature, input, index)

      with {:ok, queries} <- call(turn, :queries),
           true <- Query.valid?(queries, creature) do
        {creature, asked ++ Enum.map(queries, fn {key, query} -> {{index, key}, query} end)}
      else
        problem -> {fail(creature, index, :queries, problem), asked}
      end
    end)
  end

  # Returns the creature and the posture it wants. `answers` pairs the keys given by queries/2 with
  # their answers.
  def update(creature, input, answers) do
    answers = Enum.group_by(answers, fn {{index, _}, _} -> index end)

    {creature, wishes} =
      run(creature, [], fn creature, index, wishes ->
        mine = Map.new(Map.get(answers, index, []), fn {{_, key}, answer} -> {key, answer} end)
        turn = %{turn(creature, input, index) | answers: mine}

        with {:ok, %Turn{posture: posture} = next} <- call(turn, :update),
             true <- posture == nil or posture in Body.postures(),
             {:ok, creature} <- accept(creature, index, turn, next) do
          {:ok, creature, wishes ++ [{turn.ability, posture}]}
        else
          problem -> {:failed, :update, problem}
        end
      end)

    {creature, posture(creature, wishes)}
  end

  defp posture(%{action: %Action{owner: owner}} = creature, wishes),
    do: known(creature, List.keyfind(wishes, owner, 0, {owner, nil}) |> elem(1))

  defp posture(creature, wishes),
    do: known(creature, Enum.find_value(wishes, fn {_, posture} -> posture end))

  defp known(creature, posture),
    do: if(Map.has_key?(creature.body.postures, posture), do: posture, else: :stand)

  # Returns the creature with its new velocity, and the sweep that moves it.
  def move(creature, input, preset \\ %{}) do
    motion = %Motion{velocity: creature.velocity, gravity: creature.body.gravity}
    {creature, motion} = propose(creature, input, struct!(motion, preset))
    {velocity, displacement} = Motion.integrate(motion, creature.body, @dt)
    {transition, time} = transition(creature, motion.cue, velocity, input)

    next = %{
      creature
      | velocity: velocity,
        transition: transition,
        transition_time: time,
        last_posture: creature.posture,
        mode: motion.mode || creature.mode,
        yaw: input.yaw,
        pitch: input.pitch,
        input_sequence: input.sequence
    }

    {next, {creature.position, displacement, creature.radius, creature.height}}
  end

  defp propose(%{action: nil} = creature, input, motion),
    do: run(creature, motion, &change_motion(&1, input, &2, &3, :move))

  defp propose(%{action: %Action{owner: owner} = action} = creature, input, motion) do
    index = Enum.find_index(creature.abilities, &(&1.settings.__struct__ == owner))

    case change_motion(creature, input, index, motion, :move) do
      {:ok, creature, motion} ->
        {%{creature | action: %{action | elapsed: action.elapsed + @dt}}, motion}

      {:failed, phase, problem} ->
        propose(fail(creature, index, phase, problem), input, motion)
    end
  end

  # The engine has resolved the sweep. Abilities can change the velocity that is left, not where the
  # creature is.
  def settle(creature, input, {position, blocked, unavailable} = result) do
    impact = creature.velocity
    contact = Contact.new(result, impact)
    landed = contact.grounded and not creature.grounded
    contact = %{contact | impact: impact, landed: landed}
    moved = %{creature | position: position, contact: contact, sequence: creature.sequence + 1}

    if unavailable do
      %{moved | velocity: {0.0, 0.0, 0.0}, grounded: false, unavailable: true, action: nil}
    else
      moved = %{moved | grounded: contact.grounded, unavailable: false}
      motion = %Motion{velocity: stop(impact, blocked)}
      {next, motion} = run(moved, motion, &change_motion(&1, input, &2, &3, :settle))
      {_, up, _} = velocity = Motion.limit(motion.velocity, creature.body)
      {transition, time} = motion.cue || {next.transition, next.transition_time}

      %{
        next
        | velocity: velocity,
          grounded: contact.grounded and up <= 0,
          transition: transition,
          transition_time: time
      }
    end
  end

  defp stop({x, y, z}, {hit_x, hit_y, hit_z}),
    do: {if(hit_x, do: 0.0, else: x), if(hit_y, do: 0.0, else: y), if(hit_z, do: 0.0, else: z)}

  defp change_motion(creature, input, index, motion, phase) do
    turn = %{turn(creature, input, index) | motion: motion}
    turn = if phase == :move, do: %{turn | free: false}, else: turn

    with {:ok, %Turn{} = next} <- call(turn, phase),
         true <- Motion.valid?(next.motion),
         {:ok, creature} <- accept(creature, index, turn, next) do
      {:ok, creature, next.motion}
    else
      problem -> {:failed, phase, problem}
    end
  end

  # Runs a phase for every ability in the listed order. One that fails changes nothing.
  defp run(creature, value, phase) do
    Enum.reduce(0..(length(creature.abilities) - 1)//1, {creature, value}, fn index,
                                                                              {creature, value} ->
      case phase.(creature, index, value) do
        {:ok, creature, value} -> {creature, value}
        {:failed, name, problem} -> {fail(creature, index, name, problem), value}
      end
    end)
  end

  defp turn(creature, input, index) do
    entry = Enum.at(creature.abilities, index)

    %Turn{
      ability: entry.settings.__struct__,
      # Private state of other abilities stays private.
      creature: %{creature | abilities: []},
      input: input,
      settings: entry.settings,
      state: entry.state,
      action: creature.action,
      contact: creature.contact,
      dt: @dt,
      free: free?(creature, index)
    }
  end

  defp free?(%{action: nil}, _index), do: true

  defp free?(%{action: %Action{owner: owner}, abilities: abilities}, index),
    do: index <= Enum.find_index(abilities, &(&1.settings.__struct__ == owner))

  defp accept(creature, index, turn, next) do
    if action?(turn, next.action),
      do: {:ok, put_state(%{creature | action: next.action}, index, next.state)},
      else: {:invalid, {:action, next.action}}
  end

  defp action?(%{action: same}, same), do: true
  defp action?(turn, nil), do: Turn.acting?(turn)

  defp action?(turn, action),
    do:
      (turn.free or Turn.acting?(turn)) and Action.valid?(action) and action.owner == turn.ability

  defp put_state(creature, index, state) do
    abilities = List.update_at(creature.abilities, index, &%{&1 | state: state})
    %{creature | abilities: abilities}
  end

  defp call(turn, callback) do
    {:ok, apply(turn.ability, callback, [turn])}
  catch
    kind, reason -> {:raised, Exception.format(kind, reason, __STACKTRACE__)}
  end

  defp fail(creature, index, phase, problem) do
    entry = Enum.at(creature.abilities, index)
    ability = entry.settings.__struct__
    if not entry.reported, do: Logger.warning(report(ability, phase, problem))

    entry = %{entry | state: Ability.initial_state(entry.settings), reported: true}
    owned = match?(%Action{owner: ^ability}, creature.action)

    %{
      creature
      | abilities: List.replace_at(creature.abilities, index, entry),
        action: if(owned, do: nil, else: creature.action)
    }
  end

  defp report(ability, phase, {:raised, message}),
    do: "#{inspect(ability)}.#{phase}/1 failed, so its action ended: #{message}"

  defp report(ability, phase, _),
    do: "#{inspect(ability)}.#{phase}/1 returned something invalid, so its action ended"

  defp transition(_creature, {_, _} = cue, _velocity, _input), do: cue

  defp transition(creature, nil, velocity, input) do
    cond do
      creature.posture != creature.last_posture -> {:posture, 0.1}
      creature.transition_time > @dt -> {creature.transition, creature.transition_time - @dt}
      true -> {steady(creature, velocity, input), 0.0}
    end
  end

  defp steady(creature, {x, _, z}, input) do
    cond do
      not creature.grounded -> :air
      x * x + z * z < 1.0e-8 -> :idle
      input.forward == 0 and input.right == 0 -> :stop
      true -> :move
    end
  end
end
