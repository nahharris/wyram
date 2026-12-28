defmodule Wyram.Ability.Blow do
  @moduledoc """
  What strikes have in common. This is a helper for abilities, not an ability itself.

  ## The movement picks the attack

  `movement/2` says how the body moves, and that decides which attack a key gives:

  - `:slide`: it slides.
  - `:rope`: a rope or something like it carries it through the air.
  - `:air`: it is in the air.
  - `:crawl`: it lies on the ground, with or without moving.
  - `:roll`: it stands on the ground, and a roll ended a moment ago.
  - `:run`: it runs to where it looks.
  - `:stand`: anything else, also swimming and flying.

  An ability has the setting `moves`, a map from these names to the settings that differ from those for
  `:stand`. A movement that isn't in it gives the attack for `:stand`.
  """
  alias Wyram.Ability.Vector
  alias Wyram.Character.{Hit, Strike, Turn}

  @type side :: :right | :left
  @type movement :: :rope | :slide | :air | :crawl | :roll | :run | :stand

  # The hands or the whole body are busy.
  @busy [:hang, :scramble, :roll, :wall_slide]
  @moves [:rope, :slide, :air, :crawl, :roll, :run]
  @long 60.0
  # A roll ends flat on the ground, and the body needs a moment to rise.
  @rising 0.05

  @shape [
    reach: {:number, 0.1, 6.0},
    width: {:number, 0.0, 2.0},
    arc: {:number, 0.0, 360.0},
    aim: {:one_of, Strike.aims()},
    kind: {:one_of, Hit.kinds()},
    harm: {:number, 0.0, 10.0},
    push: {:number, 0.0, 100.0},
    lift: {:number, -100.0, 100.0}
  ]
  @seconds {:number, 0.0, 10.0}

  @doc false
  # The rule of the setting `weight`.
  def weight, do: {:number, 0.25, 4.0}

  @doc false
  # The rules of the settings that make the shape of a strike.
  def shape, do: @shape

  @doc false
  # The rule of the settings `miss` and `opens`.
  def seconds, do: @seconds

  @doc false
  # The rule of the setting `moves`, where an ability can have `more` settings than the shape.
  def moves(more \\ []), do: {:some, @moves, @shape ++ more}

  @doc """
  Whether the arms of the creature are free now. They aren't while it holds on to something or rolls, or while a
  gesture of `other` goes on: of a `:gadget`, which is what a strike asks, or of its `:weapon`.
  """
  @spec free?(Turn.t(), :gadget | :weapon) :: boolean()
  def free?(turn, other \\ :gadget)
  def free?(%{action: %{kind: kind}}, _other) when kind in @busy, do: false
  def free?(%{creature: %{combat: %{arms: other}}}, other), do: false
  def free?(turn, _other), do: not turn.input.cancel_actions

  @doc "Whether the creature rolls, and a strike can wait for the end of that."
  @spec rolls?(Turn.t()) :: boolean()
  def rolls?(turn), do: match?(%{kind: :roll}, turn.action) and not turn.input.cancel_actions

  @doc "How long ago the last roll was, in seconds, from how long it was in the step before."
  @spec rolled(Turn.t(), number()) :: number()
  def rolled(%{action: %{kind: :roll}}, _before), do: 0.0
  def rolled(turn, before), do: min(before + turn.dt, @long)

  @doc """
  How long the last strike of an ability is over, in seconds, from how long it was in the step before. That
  stands still while a missed strike leaves the creature open; see `Wyram.Character.Strike`.
  """
  @spec rest(Turn.t(), number()) :: number()
  def rest(turn, before), do: Strike.rest(before, turn.dt, turn.creature.combat.open)

  @doc "How strong a strike is after that rest, for an ability with the settings `cooldown` and `weakest`."
  @spec strength(Turn.t(), number()) :: number()
  def strength(%{settings: settings, creature: creature}, since),
    do: Strike.strength(since, settings.cooldown, settings.weakest, creature.combat.open)

  @doc """
  How the body moves, for an ability with the settings `moves`, `run_speed` and `after_roll`. `rolled` is
  how long ago the last roll was; see `rolled/2`.
  """
  @spec movement(Turn.t(), number()) :: movement()
  def movement(turn, rolled) do
    movement = moving(turn, rolled)
    if is_map_key(turn.settings.moves, movement), do: movement, else: :stand
  end

  @doc """
  The same for an ability without `moves`, which only shows another pose for each. It needs the settings
  `run_speed` and `after_roll`. With nil for `rolled` a roll makes no difference, and the latter isn't needed.
  """
  @spec moving(Turn.t(), number() | nil) :: movement()
  def moving(%{creature: creature, settings: settings} = turn, rolled) do
    {x, _, z} = creature.velocity
    {ahead, _} = Vector.split(turn.input.yaw, {x, z})
    kind = turn.action && turn.action.kind
    fresh = rolled != nil and rolled <= settings.after_roll

    prone =
      creature.posture == :prone and (turn.input.crawling or rolled == nil or rolled > @rising)

    which(kind, creature.grounded, creature.carried, prone, fresh, ahead >= settings.run_speed)
  end

  @doc false
  # `kind` is that of the action, or nil. `prone` says that the body lies, and `fresh` that a roll ended a moment ago.
  # `verification/lean/Moves.lean` proves that each state of a body gives one attack, and which.
  @spec which(atom(), boolean(), boolean(), boolean(), boolean(), boolean()) :: movement()
  def which(:slide, _grounded, _carried, _prone, _fresh, _runs), do: :slide
  def which(:swim, _grounded, _carried, _prone, _fresh, _runs), do: :stand
  def which(:fly, _grounded, _carried, _prone, _fresh, _runs), do: :stand
  def which(_kind, false, true, _prone, _fresh, _runs), do: :rope
  def which(_kind, false, false, _prone, _fresh, _runs), do: :air
  def which(_kind, true, _carried, true, _fresh, _runs), do: :crawl
  def which(_kind, true, _carried, false, true, _runs), do: :roll
  def which(_kind, true, _carried, false, false, true), do: :run
  def which(_kind, true, _carried, false, false, false), do: :stand

  @doc """
  Slows an ordinary walk down to the setting `pace`, for an ability that aims. Whoever sneaks keeps that
  pace. Give it a lower one than the walking speed, because it replaces that.
  """
  @spec aim(Turn.t()) :: Turn.t()
  def aim(%{motion: motion, settings: %{pace: pace}} = turn),
    do: Turn.move(turn, pace: min(motion.pace || pace, pace), mode: motion.mode || :walk)

  @doc "The settings of the ability for this movement."
  @spec settings(Turn.t(), movement()) :: map()
  def settings(%{settings: settings}, movement),
    do: Map.merge(settings, Map.get(settings.moves, movement, %{}))

  @doc """
  Strike with the settings for this movement, at a part of its strength. A `heavy` one knocks a block open.
  """
  @spec strike(Turn.t(), movement(), number(), boolean()) :: Turn.t()
  def strike(turn, movement, strength, heavy \\ false),
    do: shaped(turn, settings(turn, movement), strength, heavy)

  @doc false
  # Strike with this shape at a part of its strength.
  def shaped(turn, settings, strength, heavy) do
    Turn.strike(turn, %Strike{
      reach: settings.reach,
      width: settings.width,
      arc: settings.arc,
      aim: settings.aim,
      kind: settings.kind,
      harm: settings.harm * strength,
      push: settings.push * strength,
      lift: settings.lift * strength,
      heavy: heavy,
      opens: Map.get(settings, :opens, 0.0),
      miss: Map.get(settings, :miss, 0.0)
    })
  end

  @doc false
  # The rule of the setting `hand`.
  def hand, do: {:one_of, [:either, :main]}

  @doc "The side of the main hand."
  @spec main(Turn.t()) :: side()
  def main(turn), do: if(turn.input.left_handed, do: :left, else: :right)

  @doc "The other side."
  @spec other(side()) :: side()
  def other(:right), do: :left
  def other(:left), do: :right

  @doc "A side at random: about two times in three that of the main hand."
  @spec pick(Turn.t()) :: side()
  def pick(%{creature: creature} = turn) do
    main = main(turn)
    chance = :erlang.phash2({creature.sequence, creature.position, creature.epoch}, 3)
    if chance == 0, do: other(main), else: main
  end
end
