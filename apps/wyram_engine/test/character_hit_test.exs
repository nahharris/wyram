defmodule Wyram.CharacterHitTest do
  use ExUnit.Case, async: true
  alias Wyram.Character.{Body, Hit, Input, State, Step}
  alias Wyram.{TestCreature, TestTerrain}

  defmodule Halve do
    use Wyram.Ability, settings: [harm: {0.5, {:number, 0.0, 10.0}}]
    alias Wyram.Character.Hit

    # More than 1 is a mistake that the engine must refuse.
    @impl true
    def update(%{hits: hits, settings: %{harm: harm}} = turn),
      do: %{turn | hits: Enum.map(hits, &Hit.lower(&1, harm: harm))}
  end

  defmodule Forget do
    use Wyram.Ability, settings: []
    @impl true
    def update(turn), do: %{turn | hits: []}
  end

  # Adds up everything it sees at the end of a step.
  defmodule Tally do
    use Wyram.Ability, settings: [], state: {0, 0.0}
    @impl true
    def settle(%{hits: hits, state: {count, harm}} = turn),
      do: %{turn | state: {count + length(hits), harm + Enum.sum(Enum.map(hits, & &1.harm))}}
  end

  @hit %Hit{part: :head, kind: :cut, harm: 0.4, push: {0.0, 2.0, -6.0}}

  defp creature(abilities, body \\ %Body{}),
    do: %{State.new(body, abilities, {0.5, 0.0, 0.5}) | grounded: true}

  defp ground, do: TestTerrain.solid(fn {_, y, _} -> y < 0 end)

  defp step(body, terrain \\ ground()) do
    {:ok, %{"it" => next}} = Step.advance([{"it", body, Input.idle()}], terrain)
    next
  end

  defp tally(body), do: Enum.find(body.abilities, &(&1.ability == Tally)).state

  test "a hit counts once, in the next step" do
    hit = [%Tally{}] |> creature() |> State.hit(@hit) |> State.hit(@hit)
    after_one = step(hit)
    assert tally(after_one) == {2, 0.8}
    assert after_one.combat.hits == []
    assert after_one |> step() |> step() |> tally() == {2, 0.8}
  end

  test "a push gives a velocity that is smaller for a heavier body" do
    for weight <- [0.5, 1.0, 4.0] do
      hit = [] |> creature(%Body{weight: weight}) |> State.hit(@hit)
      {x, _, z} = step(hit).velocity
      assert x == 0.0
      assert_in_delta z, -6.0 / weight, 1.0e-9
    end
  end

  test "a hit waits while terrain is missing, and still counts once" do
    hit = [%Tally{}] |> creature() |> State.hit(@hit)
    waiting = hit |> step(&TestTerrain.missing/1) |> step(&TestTerrain.missing/1)
    assert waiting.unavailable and tally(waiting) == {0, 0.0}
    assert waiting |> State.freeze() |> step() |> step() |> tally() == {1, 0.4}
  end

  test "every hit counts exactly once, whatever comes between the steps" do
    :rand.seed(:exsss, {2026, 12, 26})
    terrain = ground()

    for _ <- 1..40 do
      {body, given} =
        Enum.reduce(1..60, {creature([%Tally{}]), 0}, fn _, {body, given} ->
          case :rand.uniform(4) do
            1 -> {State.hit(body, %{@hit | harm: 1}), given + 1}
            2 -> {step(body, terrain), given}
            3 -> {step(body, &TestTerrain.missing/1), given}
            4 -> {State.freeze(body), given}
          end
        end)

      assert tally(step(body, terrain)) == {given, given * 1.0}
    end
  end

  test "abilities lower a hit one after the other and never make it worse" do
    seen = fn abilities ->
      (abilities ++ [%Tally{}]) |> creature() |> State.hit(@hit) |> step()
    end

    assert {1, harm} = tally(seen.([%Halve{}]))
    assert_in_delta harm, 0.2, 1.0e-12

    for wrong <- [%Halve{harm: 2.0}, %Forget{}] do
      ExUnit.CaptureLog.capture_log(fn ->
        assert tally(seen.([wrong])) == {1, 0.4}
      end)
    end
  end

  test "a push doesn't stop what the creature does, and a jump still leaves the ground" do
    body = %{TestCreature.new({0.5, 0.0, 0.5}) | grounded: true}

    {:ok, %{"it" => next}} =
      Step.advance([{"it", State.hit(body, @hit), %{Input.idle() | jump: true}}], ground())

    {_, up, z} = next.velocity
    assert up > 5.0 and z < 0
  end

  defp hurt(abilities, hits, changes \\ %{}) do
    body = abilities |> creature() |> Map.merge(%{play_mode: :survival}) |> Map.merge(changes)
    hits |> Enum.reduce(body, &State.hit(&2, &1)) |> step()
  end

  test "health takes the harm of each hit once, as the abilities left it" do
    assert_in_delta hurt([], [@hit]).survival.health, 0.6, 1.0e-12
    assert_in_delta hurt([], [@hit, @hit]).survival.health, 0.2, 1.0e-12
    assert_in_delta hurt([%Halve{}], [@hit]).survival.health, 0.8, 1.0e-12
    # Later steps only heal.
    once = hurt([], [@hit])
    assert step(once).survival.health > once.survival.health

    waiting = [] |> creature() |> Map.put(:play_mode, :survival) |> State.hit(@hit)
    waiting = step(waiting, &TestTerrain.missing/1)
    assert waiting.survival.health == 1.0
    assert_in_delta step(waiting).survival.health, 0.6, 1.0e-12
  end

  test "a hit and a fall in one step add up" do
    fall = %{position: {0.5, 0.1, 0.5}, velocity: {0.0, -33.5, 0.0}, grounded: false}
    land = [%Wyram.Ability.Land{}]
    alone = 1.0 - hurt(land, [], fall).survival.health
    assert alone > 0.3 and alone < 0.7
    light = %{@hit | harm: 0.1, push: {0.0, 0.0, 0.0}}
    assert_in_delta 1.0 - hurt(land, [light], fall).survival.health, alone + 0.1, 1.0e-9
  end

  test "whoever has no health left comes back at the start, whole and without the hits" do
    start = {3.5, 0.0, 3.5}

    for mode <- [:survival, :mortal], harm <- [1.0, 5.0] do
      back = hurt([], [%{@hit | harm: harm}], %{start: start, play_mode: mode})
      assert {back.position, back.survival.health, back.epoch} == {start, 1.0, 1}
      assert back.combat.hits == [] and back.velocity == {0.0, 0.0, 0.0}
    end
  end

  test "in Creative a hit only pushes, and a creature without needs never gets hungry" do
    safe = hurt([], [%{@hit | harm: 5.0}], %{play_mode: :creative})
    assert safe.survival.health == 1.0 and elem(safe.velocity, 2) == -6.0

    mortal = hurt([], [@hit], %{play_mode: :mortal})
    assert_in_delta mortal.survival.health, 0.6, 1.0e-12
    assert %{thirst: 1.0, hunger: 1.0, breath: 1.0} = mortal.survival
  end

  test "only valid hits are taken, and a teleport forgets them" do
    body = creature([])

    for wrong <- [
          %{@hit | kind: :magic},
          %{@hit | harm: -0.1},
          %{@hit | speed: 3.0},
          %{@hit | push: {0.0, 1.0e9, 0.0}},
          %{@hit | part: nil}
        ] do
      assert_raise ArgumentError, fn -> State.hit(body, wrong) end
    end

    assert State.teleport(State.hit(body, @hit), {0.5, 0.0, 0.5}, {0.0, 0.0}, 1).combat.hits == []
  end
end
