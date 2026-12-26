defmodule TestPlayground.Plates do
  @moduledoc """
  Plates all over a body. `cut`, `pierce` and `blunt` say which part of such harm they stop, from 0 to 1.
  They never stop a push.
  """
  use Wyram.Ability,
    settings: [
      cut: {0.75, {:number, 0.0, 1.0}},
      pierce: {0.5, {:number, 0.0, 1.0}},
      blunt: {0.0, {:number, 0.0, 1.0}}
    ],
    before: [TestPlayground.Dummy]

  alias Wyram.Character.Hit

  @impl true
  def update(%{hits: []} = turn), do: turn

  def update(%{hits: hits, settings: settings} = turn) do
    %{turn | hits: Enum.map(hits, &Hit.lower(&1, harm: 1 - Map.fetch!(settings, &1.kind)))}
  end
end
