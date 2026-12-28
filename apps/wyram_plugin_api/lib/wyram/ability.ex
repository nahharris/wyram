defmodule Wyram.Ability do
  @moduledoc """
  The contract for one way a creature can move, such as walking or jumping.

  Built-in abilities and abilities from plugins use this same contract. An ability is a
  struct of settings. A creature lists the abilities it has:

      defmodule Forest.Glide do
        use Wyram.Ability,
          settings: [fall_speed: {2.0, {:number, 0.1, 25.0}}],
          state: %{}

        @impl true
        def move(turn) do
          {x, y, z} = turn.motion.velocity

          if turn.input.jump_held and not turn.creature.grounded,
            do: Turn.move(turn, velocity: {x, max(y, -turn.settings.fall_speed), z}, gravity: 0.0),
            else: turn
        end
      end

  ## A step

  Every 20 ms step runs these callbacks. All are optional, one that is missing costs nothing, and
  each gets a `Wyram.Character.Turn`:

  0. `decide/1` is only for a creature that no player controls. It sees the `others` nearby and changes
     `turn.input`, just as a player presses keys. So the creature moves and fights with the same abilities
     and by the same rules as a player. See below.
  1. `queries/1` asks about terrain. The engine answers the questions of all abilities and
     all creatures together.
  2. `update/1` reads the input and the `answers`. It keeps private `state`, and starts or
     ends the ability's action. It runs every step, also while another ability acts.
  3. `move/1` proposes a motion. Every ability changes the same proposal, in the listed order.
     Here is also a good place to name the pose to show, with `Turn.pose/3`.
  4. The engine applies gravity and speed limits, and resolves collision.
  5. `arrive/1` looks at the `arrival`: where the creature would end up. It keeps that by returning
     the turn, refuses it with `Turn.stay/1`, or corrects it with `Turn.redirect/2`. To know more
     about that place, ask from `arrival_queries/1`. The engine moves the creature to a corrected
     place like anywhere else, so terrain and speed limits still count. Then all abilities look
     again. After two corrections that somebody still wants to change, the creature stays where it
     came from. See below for the details.
  6. The engine sets the position.
  7. `settle/1` sees the `contact` and may change the velocity the creature keeps and the mode it
     shows. It runs every step, also while another ability acts.

  So a creature ends a step where its abilities agreed, or where it came from. A rule that held
  before the step, such as the length of a rope, holds after it. `arrive/1` can run three times in
  one step. Don't count time there.

  ## The arrival

  Each look at an arrival is one pass:

  - `arrive/1` runs for the abilities that were asked for `arrival_queries/1` in the same pass, so
    `answers` always holds what an ability asked. If the owner of an action fails there, its action
    ends and the others look in a new pass, which counts as a correction.
  - An action can start or end only at the arrival that is accepted. When a pass ends in a
    correction or a refusal, changes to the action don't count. Private state and what an ability
    shows do. So start an action at the place where the creature may stay, in every pass.
  - An action that starts there doesn't hide the place from the abilities behind it. They can still
    refuse or correct it.
  - A correction keeps the speed on the sides it doesn't change. If the creature hit a wall and the
    correction copies that part of `arrival.position`, `settle/1` still sees the full `impact`, as
    long as the wall is also in the way of the corrected move.
  - A creature that stays has no ground it didn't have. When the block below it is gone, `grounded`
    becomes false and it can fall. In the air, a refusal holds the creature where it is, so an
    ability that always refuses there keeps it up.

  So refuse only what makes things worse. This guard refuses a step from ground to no ground, and
  lets a creature fall that has no ground already:

      @impl true
      def arrival_queries(turn),
        do: %{here: Query.support(turn), there: Query.support(turn, from: turn.arrival.position)}

      @impl true
      def arrive(%{answers: %{here: here, there: there}} = turn) do
        if turn.creature.grounded and here.grounded and not there.grounded,
          do: Turn.stay(turn),
          else: turn
      end

  ## Who decides

  The ability listed earlier wins:

  - A creature has at most one action. An ability can take over the action of one listed later,
    never the other way around.
  - While an action is in progress only its owner gets `move/1`, `arrival_queries/1` and `arrive/1`,
    apart from guards (see below). Only what the owner does to the motion in `settle/1` counts, also
    in the call in which it ends the action. The others still run `queries/1`, `update/1`
    and `settle/1`, to keep their state, show something or take over.
  - Without an action, the first ability that changes the velocity, mode or cue in `settle/1` decides
    all three. Changes to the motion by later ones are ignored. So list a bounce before `Walk`, which
    shows a landing. An ability that starts an action there takes the motion over.
  - Without an action, the first ability that wants another end in `arrive/1` decides it. The others
    look at the result.
  - The same goes for postures; see `Turn.posture/2`.

  An action can start, change or end in any callback that returns a turn; for `arrive/1` see above.
  It can also end without the ability asking, when the player lets go of the controls, terrain is
  missing or another ability takes over. Check `Turn.acting?/1` instead of remembering it.

  ## Guards

  Some rules must hold whatever the creature does. A rope is no action, because its creature walks,
  jumps and climbs with it, but none of that may make it longer. Say so with `guard: true`:

      use Wyram.Ability, guard: true, state: %{rope: nil}

  `arrival_queries/1` and `arrive/1` of a guard then also run while another ability acts, in the listed
  order. The action goes on, and its owner looks at the corrected place too. `move/1` still belongs to
  the owner alone, so a guard limits where a creature ends up but can't push it.

  In `arrive/1` a guard keeps, corrects or refuses the place, and changes its own state and what it
  shows. It can't change or end the action of another ability. Listed before the owner, it can replace
  that action with its own by `Turn.start/3`, as in every callback.

  A guard that doesn't
  need the arrival in this step returns `%{}` and the turn it got, which costs almost nothing.

  ## Gestures

  During an action only the pose of its owner shows. An ability that uses a free arm or leg, such as a
  punch, says `gesture: true`. Its pose and its facing then show also during the action of another ability,
  if it is listed before that one.

  The arms have only one use at a time. While a gesture of the weapon goes on, one of a gadget has to wait,
  and the other way around: whichever began first goes on to its end. `turn.creature.combat.arms` says whose
  gesture showed in the last step, `:weapon`, `:gadget` or nil. `Wyram.Ability.Blow.free?/2` asks for it.

  ## Fighting styles

  A `Wyram.Character.Style` is a list of abilities that a creature has only while it holds a weapon, or only
  with empty hands. They begin anew each time. `drawn` says what of their state is different then from that
  of a creature that just came into the world, such as a cooldown that has yet to pass:

      use Wyram.Ability, state: %{since: 60.0}, drawn: %{since: 0.0}

  ## Creatures that decide for themselves

  In `decide/1` the input starts without any key and with the look the creature has. An ability presses keys
  with `%{turn | input: %{turn.input | kicking: true}}` and turns the look with `yaw` and `pitch`. The input
  has the limits that it has for a player. The first ability in the list that changes it decides it. Besides
  the input it can only change its own `state`.

  To know whether something is in the way, ask with `queries/1`, keep the answer in the state, and use it in
  the next step.

  ## Failure

  An ability that raises or returns something invalid loses its own action, its private state and
  what it shows. That call changes nothing else, and the ability isn't called again until the next
  step. Everything else keeps running, and the log names the ability once.

  The engine trusts abilities with time. A callback has no deadline, and a slow one holds up every
  creature, because all of them share one step. Keep callbacks short: no waiting, no calls to other
  processes, no files.

  ## In a list with others

  The order in which a creature lists its abilities matters, and some of them have to agree on a setting.
  Say so, and a creature that gets it wrong fails the build with a message that names both abilities:

      use Wyram.Ability,
        settings: [late: {0.1, {:number, 0.0, 0.5}}],
        before: [Wyram.Ability.Jump],
        after: [Wyram.Ability.Fly],
        matches: [{Wyram.Ability.Jump, [:late]}]

  This counts only for a creature that has both. The built-in abilities say it about each other, so name
  only what your own ability needs.

  ## Settings and later versions

  Settings are written as `name: {default, rule}`; see `Wyram.Character.Settings` for the rules.
  Use `check/1` for rules that involve more than one setting.

  Later versions add new kinds of `Wyram.Character.Query` and new fields of
  `Wyram.Character.Contact`. An ability keeps working if it makes queries only with the functions of
  `Query` and reads the fields it needs by name.
  """
  alias Wyram.Character.{Query, Settings, Turn}

  @type settings :: struct()

  @callback decide(Turn.t()) :: Turn.t()

  @callback queries(Turn.t()) :: %{optional(term()) => Query.t()}
  @callback update(Turn.t()) :: Turn.t()
  @callback move(Turn.t()) :: Turn.t()
  @callback arrival_queries(Turn.t()) :: %{optional(term()) => Query.t()}
  @callback arrive(Turn.t()) :: Turn.t()
  @callback settle(Turn.t()) :: Turn.t()
  @callback check(settings()) :: :ok | {:error, String.t()}

  @phases [:decide, :queries, :update, :move, :arrival_queries, :arrive, :settle]
  @optional_callbacks Enum.map(@phases, &{&1, 1})

  defmacro __using__(options) do
    quote do
      @behaviour Wyram.Ability
      @before_compile Wyram.Ability
      alias Wyram.Character.{Contact, Query, Turn}, warn: false

      @wyram_ability Map.merge(
                       %{
                         settings: [],
                         state: %{},
                         drawn: %{},
                         guard: false,
                         gesture: false,
                         before: [],
                         after: [],
                         matches: []
                       },
                       Map.new(unquote(options))
                     )
      defstruct Enum.map(@wyram_ability.settings, fn {name, {default, _}} -> {name, default} end)
      @type t :: %__MODULE__{}

      @impl true
      def check(_settings), do: :ok
      defoverridable check: 1
    end
  end

  @doc false
  # The engine calls only the callbacks an ability has.
  defmacro __before_compile__(env) do
    calls = for phase <- @phases, Module.defines?(env.module, {phase, 1}, :def), do: {phase, true}

    for {asking, reading} <- [queries: :update, arrival_queries: :arrive],
        calls[asking] && !calls[reading] do
      raise CompileError,
        file: env.file,
        line: env.line,
        description:
          "#{inspect(env.module)} has #{asking}/1 but no #{reading}/1 to read the answers"
    end

    %{settings: settings} = options = Module.get_attribute(env.module, :wyram_ability)

    if problem = problem(options, calls) do
      raise CompileError,
        file: env.file,
        line: env.line,
        description: "#{inspect(env.module)}#{problem}"
    end

    known =
      for name <- names(settings), do: quote(do: def(__wyram_setting__(unquote(name)), do: true))

    quote do
      @doc false
      def __wyram_ability__,
        do: Map.put(@wyram_ability, :calls, unquote(Macro.escape(Map.new(calls))))

      # The engine reads a catalog only if it knows every atom in it, before it runs any code of
      # the plugin. It knows the atoms in code, but not those that are only in data. So this puts
      # the names and the choices of settings in code.
      @doc false
      unquote_splicing(known)
      def __wyram_setting__(_), do: false
    end
  end

  defp problem(options, calls) do
    known = [:settings, :state, :drawn, :guard, :gesture, :before, :after, :matches]

    case Map.keys(options) -- known do
      [] ->
        wrong(options, calls)

      unknown ->
        ": unknown options #{inspect(unknown)}; " <>
          "use settings, state, drawn, guard, gesture, before, after and matches"
    end
  end

  defp wrong(options, calls) do
    cond do
      not drawn?(options.drawn, options.state) ->
        ": drawn must be a map of changes to the state, got #{inspect(options.drawn)}"

      list = Enum.find([:before, :after], &(not modules?(options[&1]))) ->
        ": #{list} must be a list of abilities, got #{inspect(options[list])}"

      not shares?(options.matches) ->
        ": matches must be a list of abilities with names of settings, " <>
          "like [{Wyram.Ability.Jump, [:late]}], got #{inspect(options.matches)}"

      name = Enum.find(shared(options.matches), &(not is_map_key(Map.new(options.settings), &1))) ->
        ": matches names the setting #{inspect(name)}, which it doesn't have"

      flag = Enum.find([:guard, :gesture], &(not is_boolean(options[&1]))) ->
        ": #{flag} must be true or false, got #{inspect(options[flag])}"

      options.guard and !calls[:arrive] ->
        " guards its creature but has no arrive/1"

      true ->
        nil
    end
  end

  defp drawn?(drawn, _state) when drawn == %{}, do: true

  defp drawn?(drawn, state),
    do: is_map(drawn) and is_map(state) and Enum.all?(Map.keys(drawn), &is_map_key(state, &1))

  defp modules?(list), do: is_list(list) and Enum.all?(list, &module?/1)
  defp module?(name), do: is_atom(name) and match?("Elixir." <> _, Atom.to_string(name))

  defp shares?(list) do
    is_list(list) and
      Enum.all?(list, fn share ->
        match?({_, [_ | _]}, share) and module?(elem(share, 0)) and
          Enum.all?(elem(share, 1), &is_atom/1)
      end)
  end

  defp shared(matches), do: Enum.flat_map(matches, &elem(&1, 1))

  defp names(settings) do
    settings
    |> Enum.flat_map(fn
      {name, {_default, {:one_of, values}}} ->
        [name | Enum.filter(values, &is_atom/1)]

      {name, {_default, {:some, some, rules}}} ->
        [name | some] ++ names(for {n, r} <- rules, do: {n, {nil, r}})

      {name, _} ->
        [name]
    end)
    |> Enum.uniq()
  end

  @built_in [
    Wyram.Ability.Block,
    Wyram.Ability.Bounce,
    Wyram.Ability.Crawl,
    Wyram.Ability.Fly,
    Wyram.Ability.Hang,
    Wyram.Ability.Hook,
    Wyram.Ability.Jump,
    Wyram.Ability.Kick,
    Wyram.Ability.Draw,
    Wyram.Ability.Land,
    Wyram.Ability.Load,
    Wyram.Ability.Punch,
    Wyram.Ability.Roll,
    Wyram.Ability.Scramble,
    Wyram.Ability.Slide,
    Wyram.Ability.Sneak,
    Wyram.Ability.Swim,
    Wyram.Ability.Walk,
    Wyram.Ability.WallSlide
  ]

  @doc "The abilities that come with Wyram."
  @spec built_in() :: [module()]
  def built_in, do: @built_in

  @doc "Whether a module is an ability."
  @spec ability?(term()) :: boolean()
  def ability?(module),
    do:
      is_atom(module) and Code.ensure_loaded?(module) and
        function_exported?(module, :__wyram_ability__, 0)

  @doc "Build settings from authored fields. Errors name the ability and the setting."
  @spec new!(module(), map()) :: settings()
  def new!(module, fields) do
    if not ability?(module), do: raise(ArgumentError, "#{inspect(module)} is not an ability")
    settings = Settings.build!(module, fields)

    case validate(settings) do
      :ok -> settings
      {:error, message} -> raise ArgumentError, message
    end
  end

  @spec validate(term()) :: :ok | {:error, String.t()}
  def validate(%module{} = settings) do
    if ability?(module) do
      with :ok <- Settings.check(settings, module.__wyram_ability__().settings),
           do: check_settings(module, settings)
    else
      {:error, "#{inspect(module)} is not an ability"}
    end
  end

  def validate(other), do: {:error, "#{inspect(other)} is not an ability"}

  defp check_settings(module, settings) do
    with {:error, message} <- module.check(settings),
         do: {:error, "#{inspect(module)}: #{message}"}
  catch
    kind, reason ->
      {:error, "#{inspect(module)}.check/1 failed: #{Exception.format_banner(kind, reason)}"}
  end

  @doc false
  # Whether these abilities work together: in this order, and with the settings that two of them share.
  @spec validate_together([settings()]) :: :ok | {:error, String.t()}
  def validate_together(abilities) do
    places = abilities |> Enum.map(& &1.__struct__) |> Enum.with_index() |> Map.new()

    Enum.find_value(abilities, :ok, fn %module{} = settings ->
      options = Map.merge(%{before: [], after: [], matches: []}, module.__wyram_ability__())

      Enum.find_value(options.before, &misplaced(module, &1, places)) ||
        Enum.find_value(options.after, &misplaced(&1, module, places)) ||
        Enum.find_value(options.matches, &mismatched(settings, &1, abilities))
    end)
  end

  @doc false
  # How many of these abilities have to run before another one that joins them. Gestures in front stay there,
  # so that no pose of the new one hides them.
  @spec place([module()], module()) :: non_neg_integer()
  def place(abilities, new) do
    after_them = Map.get(new.__wyram_ability__(), :after, [])

    gestures =
      if gesture_module?(new), do: [], else: Enum.take_while(abilities, &gesture_module?/1)

    abilities
    |> Enum.with_index(1)
    |> Enum.filter(fn {ability, _} ->
      ability in after_them or new in Map.get(ability.__wyram_ability__(), :before, [])
    end)
    |> Enum.reduce(length(gestures), fn {_, place}, most -> max(place, most) end)
  end

  defp misplaced(earlier, later, places) do
    case places do
      %{^earlier => place, ^later => other} when place > other ->
        {:error, "#{inspect(earlier)} must be listed before #{inspect(later)}"}

      _ ->
        nil
    end
  end

  defp mismatched(%module{} = settings, {other, names}, abilities) do
    with %{} = others <- Enum.find(abilities, &(&1.__struct__ == other)),
         name when name != nil <-
           Enum.find(names, &(Map.get(settings, &1) != Map.get(others, &1))) do
      {:error,
       "#{inspect(module)} and #{inspect(other)} must have the same #{name}, " <>
         "got #{inspect(Map.get(settings, name))} and #{inspect(Map.get(others, name))}"}
    end
  end

  @doc false
  def initial_state(%module{}), do: module.__wyram_ability__().state

  @doc false
  # Its state when a creature draws the weapon that brings it, or puts one away.
  def drawn_state(%module{} = settings) do
    case Map.get(module.__wyram_ability__(), :drawn, %{}) do
      drawn when drawn == %{} -> initial_state(settings)
      drawn -> Map.merge(initial_state(settings), drawn)
    end
  end

  @doc false
  def calls(%module{}), do: module.__wyram_ability__().calls

  @doc false
  # Abilities from before this option don't have it.
  def guard?(%module{}), do: Map.get(module.__wyram_ability__(), :guard, false)

  @doc false
  def gesture?(%module{}), do: gesture_module?(module)

  defp gesture_module?(module), do: Map.get(module.__wyram_ability__(), :gesture, false)
end
