defmodule Wyram.Ability.Blow do
  @moduledoc """
  What strikes have in common. This is a helper for abilities, not an ability itself.
  """
  alias Wyram.Character.{Strike, Turn}

  @type side :: :right | :left

  # The hands or the whole body are busy.
  @busy [:hang, :scramble, :roll, :wall_slide]

  @doc "Whether the creature can strike now. It can't while it holds on to something or rolls."
  @spec free?(Turn.t()) :: boolean()
  def free?(%{action: %{kind: kind}}) when kind in @busy, do: false
  def free?(turn), do: not turn.input.cancel_actions

  @doc "Strike with the `reach`, `width`, `kind`, `harm`, `push` and `lift` of the settings, at a part of its strength."
  @spec strike(Turn.t(), number()) :: Turn.t()
  def strike(%{settings: settings} = turn, strength) do
    Turn.strike(turn, %Strike{
      reach: settings.reach,
      width: settings.width,
      kind: settings.kind,
      harm: settings.harm * strength,
      push: settings.push * strength,
      lift: settings.lift * strength
    })
  end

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
