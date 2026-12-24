defmodule Wyram.Engine.CharacterPoseTest do
  use ExUnit.Case, async: true
  import ExUnit.CaptureLog
  alias Wyram.Ability.Walk
  alias Wyram.Character.{Body, Definition, Input, State, Step}
  alias Wyram.Engine.Native

  # Acts while roll is held, and names a pose for each phase.
  defmodule Dangle do
    use Wyram.Ability, state: %{steps: 0}

    @impl true
    def update(%{input: %{rolling: false}} = turn), do: Turn.stop(turn)
    def update(%{action: nil} = turn), do: Turn.start(%{turn | state: %{steps: 0}}, :dangle)
    def update(turn), do: turn

    @impl true
    def settle(turn) do
      if Turn.acting?(turn) do
        steps = turn.state.steps + 1
        turn = %{turn | state: %{steps: steps}}
        if steps <= 2, do: Turn.pose(turn, :grab), else: Turn.pose(turn, :dangle)
      else
        turn
      end
    end
  end

  # Waves once per press of the crawl button, without an action. Sneaking stops it.
  defmodule Wave do
    use Wyram.Ability, state: %{held: false}

    @impl true
    def update(%{input: input, state: state} = turn) do
      turn =
        cond do
          input.sneaking -> Turn.pose(turn, nil)
          input.crawling and not state.held -> Turn.pose(turn, :wave, seconds: 0.1)
          true -> turn
        end

      %{turn | state: %{held: input.crawling}}
    end
  end

  # Asks for a pose in every step.
  defmodule Stare do
    use Wyram.Ability, settings: [how: {:plain, {:one_of, [:any]}}]
    @impl true
    def update(%{settings: %{how: how}} = turn), do: ask(turn, how)

    defp ask(turn, :plain), do: Turn.pose(turn, :stare)
    defp ask(turn, :text), do: Turn.pose(turn, "stare")
    defp ask(turn, :never), do: Turn.pose(turn, :stare, seconds: 0)
    defp ask(turn, :forever), do: Turn.pose(turn, :stare, seconds: 1.0e9)
    defp ask(turn, :direct), do: %{turn | pose: self()}
  end

  # Says itself how far through its pose the creature is, and turns the body to one side.
  defmodule Lift do
    use Wyram.Ability,
      settings: [part: {0.25, {:number, -5.0, 5.0}}, facing: {1.5, {:number, 0.0, 2000.0}}]

    @impl true
    def settle(turn) do
      if turn.input.forward == 0,
        do: turn |> Turn.pose(:grab, part: turn.settings.part) |> Turn.face(turn.settings.facing),
        else: turn
    end
  end

  # Acts without a pose.
  defmodule Quiet do
    use Wyram.Ability
    @impl true
    def update(turn), do: Turn.start(turn, :quiet)
  end

  @poses %{
    "grab" => "forest:grab",
    "dangle" => "forest:dangle",
    "wave" => "forest:wave",
    "stare" => "forest:stare"
  }
  @idle Input.idle()
  @roll %{@idle | rolling: true}
  @wave %{@idle | crawling: true}

  test "the pose an action names reaches the snapshot in every step that asks for it" do
    creature = creature([%Dangle{}, %Walk{}])
    assert pose(creature) == nil

    held = trace(creature, @roll, 5)

    assert Enum.map(held, &pose/1) == [
             %{"id" => "forest:grab", "elapsed" => 0.0},
             %{"id" => "forest:grab", "elapsed" => 0.02},
             %{"id" => "forest:dangle", "elapsed" => 0.0},
             %{"id" => "forest:dangle", "elapsed" => 0.02},
             %{"id" => "forest:dangle", "elapsed" => 0.04}
           ]

    assert pose(advance(List.last(held), @idle)) == nil
    assert pose(State.freeze(List.last(held))) == pose(List.last(held))
    assert pose(State.teleport(List.last(held), {0.5, 5.0, 0.5}, {0.0, 0.0}, 1)) == nil
  end

  test "a pose with a duration stays that long without an action, and can start again or stop" do
    [first | _] = steps = trace(creature([%Wave{}, %Walk{}]), @wave, 8)
    assert first.action == nil

    assert Enum.map(steps, &pose/1) ==
             for(
               elapsed <- [0.0, 0.02, 0.04, 0.06, 0.08],
               do: %{"id" => "forest:wave", "elapsed" => elapsed, "seconds" => 0.1}
             ) ++ [nil, nil, nil]

    again = first |> advance(@wave) |> advance(@idle) |> advance(@wave)
    assert pose(again)["elapsed"] == 0.0
    assert pose(advance(again, %{@wave | sneaking: true})) == nil
  end

  test "during an action only its owner decides, otherwise the first ability that asks" do
    both = %{@roll | crawling: true}

    for abilities <- [[%Stare{}, %Wave{}, %Dangle{}], [%Dangle{}, %Wave{}, %Stare{}]] do
      assert pose(advance(creature(abilities), both))["id"] == "forest:grab"
    end

    assert pose(advance(creature([%Stare{}, %Wave{}]), @wave))["id"] == "forest:stare"
    waving = trace(creature([%Wave{}, %Stare{}]), @wave, 6)

    assert Enum.map(waving, &pose(&1)["id"]) ==
             List.duplicate("forest:wave", 5) ++ ["forest:stare"]

    # The second one asked all the time, so it doesn't start over.
    assert pose(List.last(waving))["elapsed"] == 0.1
  end

  test "an action without a pose, and a name the creature has no pose for, show a standard one" do
    assert pose(advance(creature([%Quiet{}, %Stare{}]), @idle)) == nil
    assert pose(advance(creature([%Stare{}], %{}), @idle)) == nil
    assert pose(advance(creature([%Stare{}], %{"grab" => "forest:grab"}), @idle)) == nil
  end

  test "poses never change what a creature does" do
    run = %{@roll | forward: 1.0, crawling: true}

    [posed, plain] =
      for poses <- [@poses, %{}] do
        creature([%Dangle{}, %Wave{}, %Stare{}, %Walk{}], poses)
        |> trace(run, 12)
        |> Enum.map(&(&1 |> State.snapshot() |> Map.delete(:pose)))
      end

    assert posed == plain
  end

  test "an ability can say how far through a pose the creature is" do
    steps = trace(creature([%Lift{}, %Walk{}]), @idle, 3)
    assert Enum.map(steps, &pose(&1)["part"]) == [0.25, 0.25, 0.25]
    refute Map.has_key?(pose(advance(creature([%Dangle{}]), @roll)), "part")
  end

  test "the body faces where an ability turns it, apart from the look, as long as it asks" do
    looking = %{@idle | yaw: 3.0}
    turned = advance(creature([%Lift{}, %Walk{}]), looking)
    assert %{yaw: 3.0, facing: 1.5} = State.snapshot(turned)
    assert %{facing: nil} = State.snapshot(advance(turned, %{looking | forward: 1.0}))

    # During an action only its owner decides, and otherwise the first ability that asks.
    assert %{facing: nil} = State.snapshot(advance(creature([%Lift{}, %Dangle{}]), @roll))
    other = creature([%Lift{facing: 0.5}, %Walk{}])
    assert %{facing: 0.5} = State.snapshot(advance(other, looking))
    assert %{facing: nil} = State.snapshot(State.teleport(turned, {0.5, 5.0, 0.5}, {0.0, 0.0}, 1))
  end

  test "a part or a facing that makes no sense fails the ability" do
    for wrong <- [%Lift{part: 1.5}, %Lift{part: -0.1}, %Lift{facing: 1500.0}] do
      log = capture_log(fn -> assert pose(advance(creature([wrong]), @idle)) == nil end)
      assert log =~ "Lift.settle/1 failed"
    end
  end

  test "an ability that asks for something else than a pose fails" do
    for how <- [:text, :never, :forever, :direct] do
      log =
        capture_log(fn ->
          assert pose(advance(creature([%Stare{how: how}, %Walk{}]), @idle)) == nil, "#{how}"
        end)

      assert log =~ "Stare.update/1 failed"
    end
  end

  defp pose(creature),
    do: creature |> State.snapshot() |> Jason.encode!() |> Jason.decode!() |> Map.fetch!("pose")

  defp creature(abilities, poses \\ @poses) do
    definition = %Definition{
      body: %Body{},
      abilities: abilities,
      poses: poses,
      position: {0.5, 0.0, 0.5}
    }

    %{State.new(definition) | grounded: true}
  end

  defp advance(creature, input), do: creature |> trace(input, 1) |> hd()

  defp trace(creature, input, steps) do
    Enum.scan(1..steps, creature, fn _, creature ->
      {:ok, %{"it" => next}} = Step.advance([{"it", creature, input}], &ground/1)
      next
    end)
  end

  defp ground(sweeps) do
    chunks =
      for x <- -1..0, y <- -1..0, z <- -1..0 do
        {{x, y, z}, :binary.copy(<<if(y < 0, do: 1, else: 0)::little-16>>, 4096)}
      end

    Native.sweep_bodies(chunks, sweeps)
  end
end
