defmodule Wyram.Character.Runner do
  @moduledoc false
  # Runs the abilities of one creature through the phases of a step. It accepts only the changes
  # the contract allows, so an ability can't move a creature through terrain or stop the others.
  require Logger
  alias Wyram.Ability

  alias Wyram.Character.{
    Action,
    Body,
    Contact,
    Hit,
    Input,
    Motion,
    Needs,
    Plain,
    Query,
    State,
    Strike,
    Turn
  }

  alias Wyram.Character.Profile, warn: false
  alias Wyram.Character.Survival
  alias Wyram.Entity.Shot
  @dt State.tick_ms() / 1000
  @still {0.0, 0.0, 0.0}
  @below {0.0, -0.05, 0.0}
  # Less than any step, for sums of steps that should be exact.
  @soon 1.0e-9

  # An ability of a living creature. `calls` holds the callbacks it has. `guard` says that it looks at
  # the arrival during the actions of others too. `failed` lasts until the end of the step, and
  # `reported` says that a failure was already logged. A creature steps 50 times a second, so
  # repeating the log would flood it.
  def entries(abilities) do
    Enum.map(abilities, fn %ability{} = settings ->
      %{
        ability: ability,
        settings: settings,
        # The gadget slot that it came with, whose key it sees.
        slot: nil,
        calls: Ability.calls(settings),
        guard: Ability.guard?(settings),
        gesture: Ability.gesture?(settings),
        state: Ability.initial_state(settings),
        shown: nil,
        pose: nil,
        facing: nil,
        failed: false,
        reported: false
      }
    end)
  end

  # Those of a style that the creature takes up, or of a gadget that it puts into a slot.
  def draw(abilities, slot \\ nil) do
    Enum.map(entries(abilities), &%{&1 | state: Ability.drawn_state(&1.settings), slot: slot})
  end

  # The same abilities with everything that they remember reset.
  def anew(entries) do
    fresh = entries |> Enum.map(& &1.settings) |> entries()
    Enum.zip_with(entries, fresh, &%{&2 | slot: &1.slot})
  end

  # A creature without an input decides for itself. `others` gives those around it.
  def begin(creature, nil, others) do
    {creature, input} = creature |> recover() |> decide(others)
    given(creature, input)
  end

  def begin(creature, input, _others), do: given(recover(creature), input)

  defp decide(creature, others) do
    idle = %{Input.idle() | yaw: creature.yaw, pitch: creature.pitch}

    if Enum.any?(creature.abilities, &is_map_key(&1.calls, :decide)) do
      turn = %{turn(creature, idle) | others: others.()}
      {creature, _, input} = run(creature, turn, :decide, nil, &decided/3)
      {creature, input || idle}
    else
      {creature, idle}
    end
  end

  # The first ability that changes the input decides it.
  defp decided(turn, next, input) do
    cond do
      not is_struct(next, Turn) or %{turn | state: next.state, input: next.input} != next ->
        :invalid

      not Input.valid?(next.input) ->
        :invalid

      next.input == turn.input ->
        {:ok, next, input}

      true ->
        {:ok, next, input || next.input}
    end
  end

  defp given(creature, input) do
    input = if Needs.tired?(creature), do: %{input | running: false}, else: input

    # Letting go of the controls ends every action.
    if input.cancel_actions,
      do: {%{creature | action: nil}, Input.release(input)},
      else: {creature, %{input | jump_held: input.jump_held or input.jump}}
  end

  defp recover(creature) do
    creature = front(creature, facing(creature))

    if Enum.any?(creature.abilities, &(&1.failed or &1.pose != nil or &1.facing != nil)),
      do: %{creature | abilities: Enum.map(creature.abilities, &recovered/1)},
      else: creature
  end

  # Where the body is turned is told anew in every step, so hits need what the last one said.
  defp front(%{combat: %{front: same}} = creature, same), do: creature
  defp front(creature, yaw), do: put_in(creature.combat.front, yaw)

  defp recovered(entry), do: %{entry | failed: false, pose: pass(entry.pose), facing: nil}

  # A pose is `{name, seconds, elapsed, part, asked}`. One without seconds goes on only in a step in
  # which the ability asks for it.
  defp pass(nil), do: nil
  defp pass({_name, nil, _elapsed, _part, false}), do: nil
  defp pass({name, nil, elapsed, part, true}), do: {name, nil, elapsed + @dt, part, false}

  defp pass({name, seconds, elapsed, part, true}),
    do: if(elapsed + @dt < seconds - @soon, do: {name, seconds, elapsed + @dt, part, true})

  defp wish(pose, nil), do: pose
  defp wish(_pose, :none), do: nil
  defp wish({name, nil, elapsed, _, _}, {name, nil, part}), do: {name, nil, elapsed, part, true}
  defp wish(_pose, {name, seconds, part}), do: {name, seconds, 0.0, part, true}

  @doc false
  # The pose the creature shows after a step, as `{name, seconds, elapsed, part}` or nil.
  def pose(creature), do: shown(creature, &asked/1)

  defp asked(%{pose: {name, seconds, elapsed, part, true}}), do: {name, seconds, elapsed, part}
  defp asked(_entry), do: nil

  @doc false
  # Where an ability turns the body after a step, or nil when it follows the look.
  def facing(creature), do: shown(creature, & &1.facing)

  defp shown(%{abilities: abilities, action: nil}, wish), do: Enum.find_value(abilities, wish)

  defp shown(%{abilities: abilities, action: %{owner: owner}}, wish),
    do: Enum.find_value(abilities, &((&1.ability == owner or &1.gesture) && wish.(&1)))

  defmacrop instrument(kind, key, call) do
    if Mix.env() == :prod do
      call
    else
      quote do
        case Process.get({Profile, :active}) do
          %{level: :deep} ->
            Profile.measure(unquote(kind), unquote(key), fn -> unquote(call) end)

          _ ->
            unquote(call)
        end
      end
    end
  end

  # Returns the creature, its questions, and who asked them under which keys. deliver/2 turns that
  # and the answers into what update/3 and arrive/5 take.
  def queries(creature, input), do: ask(creature, turn(creature, input), :queries)

  # Whoever is asked here looks at the arrival in arrive/5. So the action lasts until then, also if
  # its owner fails.
  def arrival_queries(creature, input, arrival) do
    turn = %{turn(creature, input) | arrival: arrival}
    {next, queries, asked} = ask(creature, turn, :arrival_queries)
    {%{next | action: creature.action}, queries, asked}
  end

  defp ask(creature, turn, phase) do
    {creature, _, {queries, asked}} =
      run(creature, turn, phase, {[], []}, fn turn, asks, {queries, asked} ->
        case instrument(:read, nil, Query.read(asks, turn.creature)) do
          {:ok, [], []} -> :same
          {:ok, keys, mine} -> {:ok, turn, {mine ++ queries, [{turn.ability, keys} | asked]}}
          :invalid -> :invalid
        end
      end)

    {creature, queries, asked}
  end

  # Takes a creature's own answers from the front of the answers of a whole batch.
  def deliver([], answers), do: {[], answers}

  def deliver([{ability, keys} | asked], answers) do
    {mine, answers} = pair(keys, answers, [])
    {others, answers} = deliver(asked, answers)
    {[{ability, mine} | others], answers}
  end

  defp pair([], answers, pairs), do: {:maps.from_list(pairs), answers}
  defp pair([key | keys], [answer | rest], pairs), do: pair(keys, rest, [{key, answer} | pairs])

  # Returns the creature and the posture it wants.
  def update(creature, input, answers) do
    {creature, %{hits: hits}, {wishes, strikes, shots, knocked}} =
      run(creature, turn(creature, input), :update, {[], [], [], 0.0}, answers, fn
        turn, next, {wishes, strikes, shots, knocked} ->
          if allowed?(turn, next) and Hit.lowered?(turn.hits, next.hits) and wishes?(next),
            do:
              {:ok, next,
               {wished(wishes, turn.ability, next.posture),
                wished(strikes, turn.ability, next.strike),
                wished(shots, turn.ability, next.shot), max(knocked, next.knocked)}},
            else: :invalid
      end)

    combat = %{
      creature.combat
      | hits: hits,
        strikes: Enum.reverse(strikes),
        shots: Enum.reverse(shots),
        arms: arms(creature.abilities),
        down: Strike.down(creature.combat.down, @dt, knocked)
    }

    creature = %{creature | combat: combat}
    {creature, posture(creature, Enum.reverse(wishes))}
  end

  # Whether what an ability asks for in `update/1` makes sense.
  defp wishes?(turn) do
    (turn.posture == nil or turn.posture in Body.postures()) and
      (turn.strike == nil or Strike.valid?(turn.strike)) and
      (turn.shot == nil or Shot.valid?(turn.shot)) and Plain.number?(turn.knocked, 0, 10)
  end

  # Whose gesture shows. That of the weapon comes first, like its abilities.
  defp arms(abilities) do
    case Enum.find(abilities, &(&1.gesture and asked(&1) != nil)) do
      nil -> nil
      %{slot: nil} -> :weapon
      _ -> :gadget
    end
  end

  defp wished(wishes, _ability, nil), do: wishes
  defp wished(wishes, ability, wish), do: [{ability, wish} | wishes]

  defp posture(_creature, []), do: :stand

  defp posture(%{action: %Action{owner: owner}} = creature, wishes),
    do: known(creature, List.keyfind(wishes, owner, 0, {owner, nil}))

  defp posture(creature, [first | _]), do: known(creature, first)

  defp known(creature, {_, posture}),
    do: if(Map.has_key?(creature.body.postures, posture), do: posture, else: :stand)

  # Returns the creature with its new velocity, and the sweep that moves it.
  def move(creature, input) do
    {creature, motion} = propose(creature, input, Motion.start(creature, @dt))
    # After the abilities, so that none of them can shrug a push off without lowering the hit.
    pushed = Hit.pushed(motion.velocity, creature.combat.hits, creature.body.weight)
    motion = %{motion | velocity: pushed}
    {velocity, displacement} = Motion.integrate(motion, creature.body, @dt)
    {transition, time} = transition(creature, motion.cue, velocity, input)

    next = %{
      creature
      | velocity: velocity,
        transition: transition,
        transition_time: time,
        last_posture: creature.posture,
        mode: motion.mode || :walk,
        carried: motion.carried,
        yaw: input.yaw,
        pitch: input.pitch,
        input_sequence: input.sequence
    }

    {next, {creature.position, displacement, creature.radius, creature.height}}
  end

  defp propose(creature, input, motion) do
    turn = %{turn(creature, input) | motion: motion}

    {next, turn, _} =
      run(creature, turn, :move, nil, fn turn, next, _ ->
        if allowed?(turn, next) and Motion.valid?(next.motion),
          do: {:ok, next, nil},
          else: :invalid
      end)

    # Nobody else moved the creature while its action was in progress. If the owner failed, the
    # others do so after all.
    if owner_failed?(next, creature.action),
      do: propose(next, input, motion),
      else: {tick(next), turn.motion}
  end

  defp owner_failed?(_creature, nil), do: false

  defp owner_failed?(creature, action),
    do: Enum.any?(creature.abilities, &(&1.ability == action.owner and &1.failed))

  defp tick(%{action: nil} = creature), do: creature

  defp tick(%{action: action} = creature),
    do: %{creature | action: %{action | elapsed: action.elapsed + @dt}}

  # What the sweep of a creature met. At the top of a jump the body can still rise in the step in
  # which its velocity turns downward, so only the sweep tells a ceiling from the ground.
  def contact(creature, {_, by, _, _}, result) do
    contact = Contact.new(result, by)
    landed = contact.grounded and not creature.grounded
    %{contact | impact: creature.velocity, landed: landed}
  end

  def arrives?(creature, contact),
    do: not contact.unavailable and Enum.any?(creature.abilities, &is_map_key(&1.calls, :arrive))

  # Says whether the abilities `:keep` the arrival, want to `:stay` where the creature was, or have
  # to look `:again` after the sweep that is returned. Only a place they keep can start or end an
  # action.
  def arrive(creature, input, arrival, {from, by, radius, height} = sweep, answers) do
    turn = %{turn(creature, input) | arrival: arrival}

    {next, turn, _} =
      run(creature, turn, :arrive, nil, answers, fn turn, next, _ ->
        cond do
          not (allowed?(turn, next) and destination?(next.destination)) -> :invalid
          # The first ability in the list that wants another end decides.
          turn.destination != nil -> {:ok, %{next | destination: turn.destination}, nil}
          true -> {:ok, next, nil}
        end
      end)

    cond do
      # The others have not seen this place yet.
      owner_failed?(next, creature.action) ->
        {:again, %{next | action: nil}, sweep}

      turn.destination == nil ->
        {:keep, next}

      turn.destination == :stay ->
        {:stay, %{next | action: creature.action}}

      true ->
        {velocity, by} =
          Motion.redirect(next.velocity, by, from, turn.destination, arrival, next.body, @dt)

        {:again, %{next | action: creature.action, velocity: velocity},
         {from, by, radius, height}}
    end
  end

  defp destination?(destination),
    do: destination in [nil, :stay] or Plain.vector?(destination)

  # The creature at rest where it came from, and the sweep that finds out what is below it there.
  def stay(creature) do
    {%{creature | velocity: @still},
     {creature.position, @below, creature.radius, creature.height}}
  end

  # The contact of a creature that stayed, from what a body meets `here` and `below`. It still stands if
  # it stood before and has ground.
  def stayed(creature, {_, by, _, _}, {here, below}) do
    below = Contact.new(below, by)
    grounded = creature.grounded and below.grounded
    touched = if grounded, do: below.touched, else: {nil, nil, nil}
    here = Contact.new(here, @still)

    %Contact{
      position: creature.position,
      grounded: grounded,
      impact: @still,
      touched: touched,
      immersion: here.immersion,
      slowing: here.slowing
    }
  end

  # The engine has decided the position. Abilities can change the velocity that is left, not where
  # the creature is.
  def settle(creature, _input, %Contact{unavailable: true} = contact, _) do
    %{
      creature
      | position: contact.position,
        contact: contact,
        sequence: creature.sequence + 1,
        velocity: @still,
        grounded: false,
        carried: false,
        unavailable: true,
        action: nil
    }
  end

  def settle(creature, input, %Contact{} = contact, submerged) do
    moved = %{
      creature
      | position: contact.position,
        contact: contact,
        sequence: creature.sequence + 1,
        grounded: contact.grounded,
        unavailable: false
    }

    motion = %Motion{velocity: stop(contact.impact, contact.blocked), mode: creature.mode}
    turn = %{turn(moved, input) | motion: motion}
    {next, %{motion: motion}, _} = run(moved, turn, :settle, false, &react/3)
    {_, up, _} = velocity = Motion.limit(motion.velocity, creature.body)
    {transition, time} = motion.cue || {next.transition, next.transition_time}

    %{
      next
      | velocity: velocity,
        mode: motion.mode || creature.mode,
        grounded: contact.grounded and up <= 0,
        combat: %{
          creature.combat
          | hits: [],
            landed: [],
            open: Strike.close(creature.combat.open, @dt)
        },
        transition: transition,
        transition_time: time
    }
    |> Survival.advance(input, submerged, creature.combat.hits)
  end

  defp stop({x, y, z}, {hit_x, hit_y, hit_z}),
    do: {if(hit_x, do: 0.0, else: x), if(hit_y, do: 0.0, else: y), if(hit_z, do: 0.0, else: z)}

  # During an action its owner decides. Otherwise the first ability in the list that changes the
  # speed, the mode or the cue decides all of them.
  defp react(turn, next, decided) do
    cond do
      not (allowed?(turn, next) and Motion.valid?(next.motion)) -> :invalid
      same_reaction?(turn.motion, next.motion) -> {:ok, next, decided}
      Turn.acting?(turn) or Turn.acting?(%{turn | action: next.action}) -> {:ok, next, true}
      turn.action == nil and not decided -> {:ok, next, true}
      true -> {:ok, %{next | motion: turn.motion}, decided}
    end
  end

  defp same_reaction?(before, motion),
    do:
      before.velocity == motion.velocity and before.cue == motion.cue and
        before.mode == motion.mode

  # What all abilities of a creature see. Private state of other abilities stays private.
  defp turn(creature, input) do
    %Turn{
      ability: nil,
      settings: nil,
      creature: %{creature | abilities: []},
      input: input,
      action: creature.action,
      contact: creature.contact,
      hits: creature.combat.hits,
      dt: @dt
    }
  end

  # Calls one phase of every ability in the listed order. `accept` checks what an ability returned
  # and gives `{:ok, turn, value}`, `:same` or `:invalid`. It runs under the same protection as the
  # callback. An ability that fails changes nothing. While an action is in progress only its owner
  # gets the phases that move the creature, and guards those that look where it ends up.
  defp run(creature, turn, phase, value, answers \\ [], accept) do
    only = if phase in [:move, :arrival_queries, :arrive], do: owner(creature.action), else: :all

    {abilities, turn, value} =
      walk(creature.abilities, turn, false, value, {phase, only, answers, accept})

    {%{creature | abilities: abilities, action: turn.action}, turn, value}
  end

  defp owner(nil), do: nil
  defp owner(%{owner: owner}), do: owner

  # `passed` is true behind the owner of the action, where nobody can take over from it.
  defp walk([], turn, _passed, value, _run), do: {[], turn, value}

  defp walk([entry | rest], turn, passed, value, run) do
    {entry, turn, value} =
      if runs?(entry, turn, run),
        do: visit(entry, turn, passed, value, run),
        else: {entry, turn, value}

    passed = passed or (turn.action != nil and turn.action.owner == entry.ability)
    {rest, turn, value} = walk(rest, turn, passed, value, run)
    {[entry | rest], turn, value}
  end

  defp runs?(%{failed: true}, _turn, _run), do: false
  defp runs?(entry, _turn, {phase, :all, _, _}), do: is_map_key(entry.calls, phase)

  # An action that starts in move/1 takes the motion over. One that starts in arrive/1 doesn't hide
  # the place from the others.
  defp runs?(entry, turn, {phase, nil, _, _}),
    do: (turn.action == nil or phase == :arrive) and is_map_key(entry.calls, phase)

  defp runs?(entry, _turn, {phase, owner, _, _}),
    do:
      (entry.ability == owner or (entry.guard and phase != :move)) and
        is_map_key(entry.calls, phase)

  defp visit(entry, turn, passed, value, {phase, _, answers, accept}) do
    %{ability: ability, settings: settings, state: state, shown: shown} = entry

    mine = %{
      turn
      | ability: ability,
        settings: settings,
        input: seen(turn.input, entry.slot, phase),
        state: state,
        shown: shown,
        free: turn.action == nil or not passed,
        answers: answers(answers, ability)
    }

    case attempt(mine, phase, value, accept) do
      :same ->
        {entry, turn, value}

      {:ok, next, value} ->
        {keep(entry, next), carry(turn, next, phase), value}

      {:failed, problem} ->
        action = if owner(turn.action) == entry.ability, do: nil, else: turn.action
        {fail(entry, phase, problem), act(turn, action), value}
    end
  end

  # What decides the input sees all of it. A gadget sees the key of its own slot.
  defp seen(input, _slot, :decide), do: input
  defp seen(input, slot, _phase), do: Input.for_slot(input, slot)

  # What an ability keeps of a call for the next one.
  defp keep(%{state: state, shown: shown} = entry, %{
         state: state,
         shown: shown,
         pose: nil,
         facing: nil
       }),
       do: entry

  defp keep(entry, next) do
    %{
      entry
      | state: next.state,
        shown: next.shown,
        pose: wish(entry.pose, next.pose),
        facing: next.facing || entry.facing
    }
  end

  defp answers([], _ability), do: %{}

  defp answers(answers, ability),
    do: answers |> List.keyfind(ability, 0, {ability, %{}}) |> elem(1)

  # What the next ability sees of the changes of this one.
  defp carry(turn, next, phase) when phase in [:move, :settle],
    do: act(%{turn | motion: next.motion}, next.action)

  defp carry(turn, next, :arrive),
    do: act(%{turn | destination: next.destination}, next.action)

  defp carry(turn, next, :update), do: act(%{turn | hits: next.hits}, next.action)
  defp carry(turn, next, _phase), do: act(turn, next.action)

  defp act(%{action: same} = turn, same), do: turn

  defp act(turn, action),
    do: %{turn | action: action, creature: %{turn.creature | action: action}}

  defp attempt(turn, phase, value, accept) do
    case instrument(:callback, {turn.ability, phase}, apply(turn.ability, phase, [turn])) do
      # Most abilities have nothing to say in most steps. Where questions are expected, returning
      # the turn is a mistake.
      ^turn when phase not in [:queries, :arrival_queries] ->
        :same

      next ->
        with :invalid <- accept.(turn, next, value),
             do: {:failed, :invalid}
    end
  catch
    kind, reason -> {:failed, {kind, reason, __STACKTRACE__}}
  end

  # An error of a plugin can fail again while it says what is wrong.
  defp describe(:invalid), do: "it returned something invalid"

  defp describe({kind, reason, stacktrace}) do
    Exception.format(kind, reason, stacktrace)
  catch
    _, _ -> "it raised an error that can't be shown"
  end

  # Checks what every phase can change. Fields the engine only reads are never taken back.
  defp allowed?(turn, %Turn{shown: shown, pose: pose, facing: facing, action: action} = next) do
    Turn.whole?(next) and
      (shown == turn.shown or Plain.shown?(shown)) and
      (pose == nil or pose?(pose)) and (facing == nil or Plain.number?(facing, -1000, 1000)) and
      action?(turn, action)
  end

  defp allowed?(_, _), do: false

  defp pose?(:none), do: true

  defp pose?({name, seconds, part}),
    do:
      Plain.name?(name) and (seconds == nil or Plain.number?(seconds, @dt, 60)) and
        (part == nil or Plain.number?(part, 0, 1))

  defp pose?(_), do: false

  defp action?(%{action: same}, same), do: true
  defp action?(turn, nil), do: Turn.acting?(turn)

  defp action?(turn, action),
    do:
      (turn.free or Turn.acting?(turn)) and Action.valid?(action) and action.owner == turn.ability

  # The ability starts again in the next step.
  defp fail(entry, phase, problem) do
    if not entry.reported,
      do:
        Logger.warning(
          "#{inspect(entry.ability)}.#{phase}/1 failed, so its action ended: #{describe(problem)}"
        )

    state = Ability.initial_state(entry.settings)
    %{entry | state: state, shown: nil, pose: nil, facing: nil, failed: true, reported: true}
  end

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
