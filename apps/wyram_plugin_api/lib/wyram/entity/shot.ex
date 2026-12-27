defmodule Wyram.Entity.Shot do
  @moduledoc """
  One shot of a creature, as plain data. An ability proposes it with `Wyram.Character.Turn.shoot/2`.

  - `speed`: how fast it leaves, in blocks per second. The speed of the shooter along its look is added, and
    never bends the shot.
  - `harm`: a fraction of full health, before weak spots and speed.
  - `push` and `lift`: the speed that it gives to a body of weight 1, ahead and up, in blocks per second.
  - `projectile`: what is shot, or nil for that of the weapon in the hand. Without either nothing is shot.

  At the end of the step the projectile leaves from the eyes along the look. Then `Wyram.Entities` moves it.
  Whoever shot it can't be hit before it left their body once.
  """
  alias Wyram.Ability.Vector
  alias Wyram.Character.Plain
  alias Wyram.Entity.Projectile

  @fastest 100

  defstruct speed: 20.0, harm: 0.0, push: 0.0, lift: 0.0, projectile: nil

  @type t :: %__MODULE__{
          speed: number(),
          harm: number(),
          push: number(),
          lift: number(),
          projectile: Projectile.t() | nil
        }

  @spec valid?(term()) :: boolean()
  def valid?(%__MODULE__{} = shot) do
    Plain.number?(shot.speed, 1, @fastest) and Plain.number?(shot.harm, 0, 10) and
      Plain.number?(shot.push, 0, 100) and Plain.number?(shot.lift, -100, 100) and
      (shot.projectile == nil or Projectile.validate(shot.projectile) == :ok)
  end

  def valid?(_), do: false

  @doc false
  # The velocity that it leaves with, always exactly along the look.
  def velocity(shot, look, moving),
    do: Vector.scale(look, leaving(shot.speed, Vector.dot(moving, look)))

  @doc false
  # Whoever runs away from the target doesn't outrun the shot. `verification/lean/Flights.lean` proves it.
  def leaving(speed, along), do: max(speed + along, speed / 2)
end
