defmodule Wyram.Engine.CharacterLimitTest do
  use ExUnit.Case, async: true
  alias Wyram.Ability.Walk
  alias Wyram.Character.{Body, Input, State, Step}
  alias Wyram.Engine.Native
  alias Wyram.TestCreature

  # The world ends 1 000 000 blocks from its origin on every axis.
  @limit 1.0e6

  defmodule Dart do
    use Wyram.Ability

    @impl true
    def move(turn),
      do: Turn.move(turn, velocity: {30.0 * turn.input.right, 0.0, 0.0}, gravity: 0.0)
  end

  # Walks only where it can see ahead.
  defmodule Scout do
    use Wyram.Ability, state: %{sees: nil}

    @impl true
    def queries(turn) do
      {x, y, z} = turn.creature.position
      %{ahead: Query.sweep(turn, {1.0, 0.0, 0.0}, from: {x + 5.0, y, z})}
    end

    @impl true
    def update(turn), do: %{turn | state: %{sees: Contact.clear?(turn.answers.ahead)}}
  end

  test "a creature stops at the end of the world, can turn back, and never stops the others" do
    right = %{Input.idle() | right: 1.0}

    for {name, runner} <- [
          dart: creature([%Dart{}], {@limit - 0.1, 0.0, 0.5}),
          walk: creature([%Walk{}], {@limit - 0.1, 0.0, 0.5}),
          standard: %{TestCreature.new({@limit - 0.1, 0.0, 0.5}) | grounded: true}
        ] do
      walker = creature([%Walk{}], {0.5, 0.0, 0.5})
      ahead = advance(%{it: runner, walker: walker}, right, 20)
      assert ahead.it.position == {@limit, 0.0, 0.5}, "#{name}"
      assert ahead.it.velocity == {0.0, 0.0, 0.0}, "#{name}"
      assert elem(ahead.walker.position, 0) > 1.5, "#{name}"

      back = advance(ahead, %{right | right: -1.0}, 20)
      assert elem(back.it.position, 0) < @limit - 1.0, "#{name}"
    end
  end

  test "a creature that was past the end comes back in, and never stops the others" do
    right = %{Input.idle() | right: 1.0}

    for lost <- [
          creature([%Walk{}], {@limit + 40.5, 0.0, 0.5}),
          %{TestCreature.new({@limit + 40.5, 0.0, 0.5}) | grounded: true}
        ] do
      walker = creature([%Walk{}], {0.5, 0.0, 0.5})
      next = advance(%{it: lost, walker: walker}, right, 20)
      assert elem(next.it.position, 0) == @limit
      refute next.it.unavailable
      assert elem(next.walker.position, 0) > 1.5

      back = advance(next, %{right | right: -1.0}, 20)
      assert elem(back.it.position, 0) < @limit - 1.0
    end
  end

  test "a roll toward the end of the world goes as far as that" do
    east = %{Input.idle() | yaw: :math.pi() / 2}
    start = %{TestCreature.new({@limit - 0.5, 0.0, 0.5}) | grounded: true}
    rolling = advance(%{it: start}, %{east | rolling: true}, 1)
    assert %{kind: :roll, target: {@limit, _, _}} = rolling.it.action
    ended = advance(rolling, east, 30)
    assert_in_delta elem(ended.it.position, 0), @limit, 1.0e-6
    assert ended.it.action == nil
  end

  test "a question about a place past the end finds no room there" do
    at = fn x -> creature([%Scout{}, %Walk{}], {x, 0.0, 0.5}) end
    seen = advance(%{near: at.(@limit - 2.0), far: at.(0.5)}, Input.idle(), 2)
    assert %{abilities: [%{failed: false, state: %{sees: false}}, _]} = seen.near
    assert %{abilities: [%{failed: false, state: %{sees: true}}, _]} = seen.far
  end

  defp creature(abilities, position),
    do: %{State.new(%Body{}, abilities, position) | grounded: true}

  defp advance(creatures, input, steps) do
    Enum.reduce(1..steps, creatures, fn _, creatures ->
      {:ok, next} = Step.advance(for({id, it} <- creatures, do: {id, it, input}), &ground/1)
      next
    end)
  end

  # A flat world around its origin and at its end.
  defp ground(queries) do
    air = :binary.copy(<<0>>, 8192)
    stone = :binary.copy(<<1::little-16>>, 4096)

    chunks =
      for x <- [-1, 0, 1, 62_498, 62_499, 62_500],
          y <- [-1, 0],
          z <- [-1, 0],
          do: {{x, y, z}, if(y < 0, do: stone, else: air)}

    Native.sweep_bodies(chunks, queries)
  end
end
