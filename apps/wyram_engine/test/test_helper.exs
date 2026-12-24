ExUnit.start()

defmodule Wyram.TestCreature do
  alias Wyram.Character.{Definition, State}

  # The standard creature. `without:` leaves abilities out by module, and `with:` gives others
  # different settings.
  def new(position, changes \\ []) do
    %{body: body, abilities: abilities} = Definition.player()
    changed = Map.new(Keyword.get(changes, :with, []), &{&1.__struct__, &1})
    kept = Enum.reject(abilities, &(&1.__struct__ in Keyword.get(changes, :without, [])))
    State.new(body, Enum.map(kept, &Map.get(changed, &1.__struct__, &1)), position)
  end
end
