defmodule Wyram.Character.Strikes do
  @moduledoc false
  # Gives the strikes of a step to everyone they touch. All creatures stand where the step left them, so
  # it makes no difference who strikes first, and two that strike each other both land.
  alias Wyram.Ability.Vector
  alias Wyram.Character.{State, Strike}

  # Bodies by their names, after all of them settled. `terrain` answers a batch of rays.
  def land(bodies, terrain) do
    strikers = for {id, %{combat: %{strikes: [_ | _]}} = body} <- bodies, do: {id, body}
    if strikers == [], do: {:ok, bodies}, else: land(strikers, bodies, terrain)
  end

  defp land(strikers, bodies, terrain) do
    touched =
      for {id, striker} <- strikers,
          {from, look} = aim(striker),
          {ability, strike} <- striker.combat.strikes,
          {other, target} <- bodies,
          other != id,
          point = Strike.touch(strike, from, look, target),
          do:
            {id, ability, other, Strike.hit(strike, striker, from, look, target, point),
             {:ray, from, Vector.sub(point, from)}}

    with {:ok, lines} <- terrain.(Enum.map(touched, &elem(&1, 4))) do
      done = Map.new(strikers, fn {id, striker} -> {id, put_in(striker.combat.strikes, [])} end)

      {:ok,
       touched
       |> Enum.zip(lines)
       |> Enum.reduce(Map.merge(bodies, done), fn
         {{id, ability, other, hit, _}, {_, nil, false}}, bodies ->
           bodies
           |> Map.update!(other, &State.hit(&1, hit))
           |> Map.update!(id, &update_in(&1.combat.landed, fn all -> [ability | all] end))

         # Something is in the way, or nobody knows.
         _, bodies ->
           bodies
       end)}
    end
  end

  defp aim(%{position: {x, y, z}} = striker),
    do: {{x, y + striker.eye_height, z}, Vector.look(striker.yaw, striker.pitch)}
end
