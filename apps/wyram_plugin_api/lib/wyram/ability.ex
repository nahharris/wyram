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

          if turn.input.jump and not turn.creature.grounded,
            do: Turn.move(turn, velocity: {x, max(y, -turn.settings.fall_speed), z}, gravity: 0.0),
            else: turn
        end
      end

  Every 20 ms step runs these callbacks. All are optional, and each gets a `Wyram.Character.Turn`:

  1. `queries/1` asks about terrain. The engine answers the questions of all abilities and
     all creatures together.
  2. `update/1` reads the input and the `answers`. It keeps private `state`, and starts or
     ends the ability's action. It runs every step, also while another ability acts.
  3. `move/1` proposes a motion. While an action is in progress only its owner moves the
     creature. Otherwise every ability changes the same proposal, in the listed order.
  4. The engine applies gravity and speed limits, resolves collision and sets the position.
  5. `settle/1` sees the `contact` and may change the velocity the creature keeps.

  A creature has at most one action. An ability listed earlier can take over the action of one
  listed later, never the other way around. An action can also end without the ability asking,
  when the player lets go of the controls, terrain is missing or another ability takes over.
  Check `Turn.acting?/1` instead of remembering it.

  An ability that raises or returns something invalid loses its own action, its private state
  starts again, and that call changes nothing else. Everything else keeps running.

  Settings are written as `name: {default, rule}`; see `Wyram.Character.Settings` for the rules.
  Use `check/1` for rules that involve more than one setting.
  """
  alias Wyram.Character.{Query, Settings, Turn}

  @type settings :: struct()

  @callback queries(Turn.t()) :: %{optional(term()) => Query.t()}
  @callback update(Turn.t()) :: Turn.t()
  @callback move(Turn.t()) :: Turn.t()
  @callback settle(Turn.t()) :: Turn.t()
  @callback check(settings()) :: :ok | {:error, String.t()}

  defmacro __using__(options) do
    quote do
      @behaviour Wyram.Ability
      alias Wyram.Character.{Contact, Query, Turn}, warn: false

      @wyram_ability Map.merge(%{settings: [], state: %{}}, Map.new(unquote(options)))
      defstruct Enum.map(@wyram_ability.settings, fn {name, {default, _}} -> {name, default} end)
      @type t :: %__MODULE__{}

      @doc false
      def __wyram_ability__, do: @wyram_ability

      @impl true
      def queries(_turn), do: %{}
      @impl true
      def update(turn), do: turn
      @impl true
      def move(turn), do: turn
      @impl true
      def settle(turn), do: turn
      @impl true
      def check(_settings), do: :ok

      defoverridable queries: 1, update: 1, move: 1, settle: 1, check: 1
    end
  end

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
           {:error, message} <- module.check(settings),
           do: {:error, "#{inspect(module)}: #{message}"}
    else
      {:error, "#{inspect(module)} is not an ability"}
    end
  end

  def validate(other), do: {:error, "#{inspect(other)} is not an ability"}

  @doc false
  def initial_state(%module{}), do: module.__wyram_ability__().state
end
