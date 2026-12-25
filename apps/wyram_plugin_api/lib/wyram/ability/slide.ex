defmodule Wyram.Ability.Slide do
  @moduledoc """
  A crouched slide out of a run or a landing, which keeps its direction and loses speed.

  It starts when a creature on the ground is at least as fast as `entry_speed` while the input asks
  for running and sneaking. Holding both in the air slides out of the landing. `friction` is the
  speed it loses on ground with full grip, in blocks per second squared. Slippery ground takes less.
  The slide lasts until only `exit_speed` is left, so a faster one goes further.

  Give `friction` a lower value than the `extra_deceleration` of `Wyram.Ability.Walk`, so that
  sliding keeps extra speed longer than running does.

  A slide goes over ledges: the creature flies off with its speed. Leaving the ground ends the slide,
  and so do walls and letting go of running or sneaking.

  List it after `Wyram.Ability.Walk`, because its first step replaces the walking of that step.
  """
  use Wyram.Ability,
    after: [Wyram.Ability.Walk],
    settings: [
      entry_speed: {6.0, {:number, 0.01, 100.0}},
      friction: {6.0, {:number, 0.01, 100.0}},
      exit_speed: {2.0, {:number, 0.0, 100.0}}
    ],
    state: nil

  alias Wyram.Character.Touch

  @impl true
  def check(%{entry_speed: entry, exit_speed: exit}) when entry <= exit,
    do: {:error, "entry_speed must be more than exit_speed (#{exit}), got #{entry}"}

  def check(_), do: :ok

  @impl true
  def update(%{creature: creature} = turn) do
    cond do
      not (creature.grounded and held?(turn.input)) -> Turn.stop(%{turn | state: nil})
      Turn.acting?(turn) -> Turn.posture(turn, :crouch)
      turn.action == nil -> enter(turn, speed(creature.velocity))
      true -> %{turn | state: nil}
    end
  end

  # The action starts in move/1, so a jump that leaves the ground in this step still does.
  defp enter(%{creature: %{velocity: {x, _, z}}, settings: settings} = turn, speed)
       when speed >= settings.entry_speed do
    Turn.posture(%{turn | state: %{speed: speed, direction: {x / speed, z / speed}}}, :crouch)
  end

  defp enter(turn, _speed), do: %{turn | state: nil}

  defp held?(input),
    do: input.running and input.sneaking and not input.jump_held and not input.crawling

  defp speed({x, _, z}), do: :math.sqrt(x * x + z * z)

  @impl true
  def move(%{state: nil} = turn), do: turn

  def move(%{state: %{speed: before, direction: {x, z}}, motion: motion} = turn) do
    # A liquid takes speed too.
    before = if Turn.acting?(turn), do: min(before, speed(motion.velocity)), else: before
    turn = if Turn.acting?(turn), do: turn, else: Turn.start(turn, :slide)
    grip = Touch.grip(Contact.ground(turn.contact))
    speed = max(0.0, before - turn.settings.friction * grip * turn.dt)
    average = (before + speed) * 0.5
    {_, y, _} = motion.velocity

    Turn.move(%{turn | state: %{turn.state | speed: speed}},
      velocity: {x * average, y, z * average},
      mode: :slide
    )
  end

  # Ending it here and not in settle/1 leaves a late jump possible for creatures that have one.
  @impl true
  def arrive(%{arrival: %{grounded: true}} = turn), do: turn
  def arrive(turn), do: Turn.stop(turn)

  @impl true
  def settle(%{contact: %{blocked: {hit_x, _, hit_z}} = contact, state: state} = turn) do
    if Turn.acting?(turn) and
         (hit_x or hit_z or not contact.grounded or state.speed <= turn.settings.exit_speed),
       do: Turn.stop(turn),
       else: turn
  end
end
