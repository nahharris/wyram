defmodule Wyram.Ability.Ledge do
  @moduledoc """
  Keeps a creature from leaving the ground over a ledge. This is a helper for abilities, not an
  ability itself:

      @impl true
      def arrival_queries(turn), do: Ledge.queries(turn)

      @impl true
      def arrive(turn), do: if(Ledge.safe?(turn), do: turn, else: Turn.stay(turn))

  It uses only the public contract. It holds back a step from supported ground to nowhere. A creature
  that jumps, is in the air or has lost the ground under its feet is free to move and fall.
  """
  alias Wyram.Character.{Query, Turn}

  @doc "The questions for `arrival_queries/1`. There are none while the ground held the step."
  @spec queries(Turn.t()) :: %{optional(:ledge | :ground) => Query.t()}
  def queries(%{creature: %{grounded: true, velocity: {_, y, _}}, arrival: arrival} = turn)
      when y <= 0 and not arrival.grounded,
      do: %{ground: Query.support(turn), ledge: Query.support(turn, from: arrival.position)}

  def queries(_), do: %{}

  @doc "Whether the step may end where it would, in `arrive/1`."
  @spec safe?(Turn.t()) :: boolean()
  def safe?(%{answers: %{ground: ground, ledge: ledge}}),
    do: ledge.grounded or not ground.grounded

  def safe?(_), do: true

  @doc """
  Whether the step was refused, in `settle/1`. An action that moves the creature should end then.
  Ending it in `arrive/1` doesn't count, because the creature doesn't keep that place.
  """
  @spec held?(Turn.t()) :: boolean()
  def held?(%{contact: %{impact: {x, y, z}}}), do: x == 0 and y == 0 and z == 0
end
