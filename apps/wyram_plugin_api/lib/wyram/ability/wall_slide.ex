defmodule Wyram.Ability.WallSlide do
  @moduledoc """
  Slowing a fall to `speed`, in blocks per second, by pressing against a wall while sneaking.

  That is the speed on a wall with full grip. A slippery wall holds less: one that leaves a fifth of
  the grip lets the creature slide five times as fast, and one without grip doesn't slow it at all.

  The creature has to earn the slide in every step: the action ends before the step and goes on
  after it if the creature still moved into a wall. So another ability, like `Wyram.Ability.Walk`,
  steers. While it slides, the body turns to the wall, and the head still follows the look.
  """
  use Wyram.Ability,
    settings: [speed: {2.0, {:number, 0.01, 100.0}}],
    # `fall` is the speed up or down in this step, first without the wall and then with it. `elapsed`
    # is how long the slide lasts already.
    state: %{ready: false, fall: nil, elapsed: 0.0}

  @same 1.0e-9
  alias Wyram.Character.Touch

  @impl true
  def update(%{creature: %{grounded: grounded, velocity: {_, y, _}}, input: input} = turn) do
    elapsed = if Turn.acting?(turn), do: turn.action.elapsed + turn.dt, else: 0.0
    turn = Turn.stop(turn)
    ready = turn.action == nil and not grounded and y <= 0 and pressing?(input)
    %{turn | state: %{turn.state | ready: ready, elapsed: elapsed, fall: nil}}
  end

  defp pressing?(input),
    do:
      input.sneaking and not input.crawling and not input.jump_held and
        (input.forward != 0 or input.right != 0)

  @impl true
  def move(%{state: %{ready: true}, motion: %{velocity: {_, y, _}, gravity: gravity}} = turn),
    do: put_in(turn.state.fall, max(y - gravity * turn.dt, -turn.creature.body.max_fall_speed))

  def move(turn), do: turn

  @impl true
  def arrive(%{state: %{ready: true}, arrival: %{blocked: {hit_x, _, hit_z}} = arrival} = turn)
      when hit_x or hit_z do
    %{creature: %{position: {x, y, z}, velocity: {vx, _, vz}}, dt: dt} = turn
    fall = slowed(turn.state.fall, turn.settings.speed, Touch.grip(Contact.wall(arrival)))
    turn = put_in(turn.state.fall, fall)
    wanted = y + fall * dt
    {_, reached, _} = arrival.position

    # The place is inside the wall, so that the creature keeps touching it.
    if abs(reached - wanted) <= @same or (arrival.grounded and reached > wanted),
      do: turn,
      else: Turn.redirect(turn, {x + vx * dt, wanted, z + vz * dt})
  end

  def arrive(turn), do: turn

  defp slowed(fall, _speed, grip) when grip <= 0, do: fall
  defp slowed(fall, speed, grip), do: max(fall, -speed / grip)

  @impl true
  def settle(
        %{state: %{fall: fall} = state, contact: %{grounded: false} = contact, action: nil} = turn
      )
      when fall != nil do
    case {contact.blocked, turn.motion.velocity} do
      {{false, _, false}, _} ->
        turn

      {_, {x, _, z}} ->
        turn
        |> Turn.start(:wall_slide, elapsed: state.elapsed)
        |> Turn.move(velocity: {x, fall, z}, mode: :wall_slide)
        |> Turn.face(facing(contact))
    end
  end

  def settle(turn), do: turn

  # In a corner the body faces the wall that it presses harder against.
  defp facing(%{blocked: {hit_x, _, hit_z}, impact: {x, _, z}}) do
    cond do
      not hit_x or (hit_z and abs(z) > abs(x)) -> if(z > 0, do: :math.pi(), else: 0.0)
      x > 0 -> :math.pi() / 2
      true -> -:math.pi() / 2
    end
  end
end
