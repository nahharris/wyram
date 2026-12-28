defmodule Wyram.SparrerTest do
  # The two dwarves of the playground's yard, which press the same keys as a player.
  use ExUnit.Case, async: true

  Code.require_file("../../../test/fixtures/plugins/test_playground/lib/sparrer.ex", __DIR__)

  alias TestPlayground.Sparrer
  alias Wyram.Ability.Vector
  alias Wyram.Character.{Body, Input, State, Step}
  alias Wyram.TestTerrain

  # Remembers every input it got, the last one first.
  defmodule Hands do
    use Wyram.Ability, state: %{inputs: []}
    @impl true
    def update(turn), do: update_in(turn.state.inputs, &[turn.input | &1])
  end

  defp body(position, abilities),
    do: %{State.new(%Body{}, abilities, position) | grounded: true, pitch: 0.0, yaw: 0.0}

  # The inputs of a sparrer while the player stands at each of these places for so many steps.
  defp inputs(settings, places) do
    ground = TestTerrain.solid(fn {_, y, _} -> y < 0 end, {-2..1, -1..0, -2..1})
    sparrer = body({0.5, 0.0, 0.5}, [struct!(Sparrer, settings), %Hands{}])
    places = Enum.flat_map(places, fn {at, count} -> List.duplicate(at, count) end)

    last =
      Enum.reduce(places, sparrer, fn at, sparrer ->
        entries = [{"sparrer", sparrer, nil}, {"player", body(at, []), Input.idle()}]
        {:ok, next} = Step.advance(entries, ground)
        next["sparrer"]
      end)

    last.abilities |> Enum.find(&(&1.ability == Hands)) |> then(&Enum.reverse(&1.state.inputs))
  end

  @near {0.5, 0.0, -1.5}
  @far {0.5, 0.0, -13.5}
  @beside {-3.5, 0.0, 0.5}

  test "holds its shield up while somebody is near" do
    seen = inputs([blocks: true], [{@near, 20}, {@far, 20}, {@near, 20}])
    assert Enum.map(seen, & &1.gadget_1) == for(at <- 1..60, do: at not in 21..40)
    refute Enum.any?(seen, &(&1.punching or &1.kicking))
    refute Enum.any?(inputs([strikes: true], [{@near, 20}]), & &1.gadget_1)
  end

  test "turns to whoever is near, and no faster than it may" do
    seen = inputs([blocks: true, turn: 2.0], [{@beside, 80}])
    {yaw, _} = Vector.facing(Vector.sub(@beside, {0.5, 0.0, 0.5}))
    assert_in_delta List.last(seen).yaw, yaw, 1.0e-6

    for [one, next] <- Enum.chunk_every(seen, 2, 1, :discard),
        do: assert(abs(next.yaw - one.yaw) <= 2.0 * 0.02 + 1.0e-9)
  end

  test "strikes lightly, then with a whole charge, and rests after each" do
    seen = inputs([strikes: true, charge: 0.5, rest: 0.4], [{@near, 200}])
    keys = Enum.map(seen, &{&1.punching, &1.kicking})

    assert [
             {{false, false}, _},
             {{true, false}, 1},
             {{false, false}, rest},
             {{false, true}, held},
             {{false, false}, _} | again
           ] =
             keys |> Enum.chunk_by(& &1) |> Enum.map(&{hd(&1), length(&1)})

    assert rest in 19..20
    assert held in 25..26
    assert {{true, false}, 1} in again
    refute Enum.any?(seen, & &1.cancel_actions)
  end

  test "drops a charge when the player goes, and presses nothing out of reach" do
    seen = inputs([strikes: true, charge: 1.0, rest: 0.1], [{@near, 40}, {@far, 40}])
    {near, far} = Enum.split(seen, 40)
    assert List.last(near).kicking
    assert hd(far).cancel_actions
    refute Enum.any?(far, &(&1.punching or &1.kicking))
    refute Enum.any?(tl(far), & &1.cancel_actions)
  end
end
