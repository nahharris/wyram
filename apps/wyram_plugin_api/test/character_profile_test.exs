defmodule Wyram.Character.ProfileTest do
  # What a development build promises about the profile of a step:
  #
  # 1. One step's time is split. Time in an ability's callback, in answering its questions and in
  #    the terrain function land in three separate places, and together they are no more than the
  #    step. Counting the terrain inside the answering would break that, and so would counting the
  #    engine's checks as the callback.
  # 2. The step is the same with and without a profile: same creatures, same terrain batches in
  #    the same order, same failures.
  # 3. Nothing happens unless this process asked for it.
  #
  # The abilities here use only what a plugin has: `use Wyram.Ability`, `Query` and `Turn`.
  use ExUnit.Case, async: true
  import ExUnit.CaptureLog
  alias Wyram.Ability.{Jump, Walk}
  alias Wyram.Character.{Body, Input, Profile, State, Step}

  defmodule Lookout do
    @moduledoc false
    alias Wyram.Character.ProfileTest

    use Wyram.Ability,
      settings: [busy_ms: {0, {:integer, 0, 50}}, ahead: {false, {:one_of, [false, true]}}],
      state: %{floors: 0}

    @impl true
    def queries(turn), do: %{floor: Query.support(turn), sky: Query.ray(turn, {0.0, 4.0, 0.0})}

    @impl true
    def update(turn) do
      ProfileTest.spin(turn.settings.busy_ms)
      floors = if turn.answers.floor.grounded, do: turn.state.floors + 1, else: turn.state.floors
      %{turn | state: %{floors: floors}}
    end

    @impl true
    def arrival_queries(%{settings: %{ahead: true}} = turn),
      do: %{there: Query.support(turn, from: turn.arrival.position)}

    def arrival_queries(_turn), do: %{}

    @impl true
    def arrive(turn), do: turn

    @impl true
    def settle(turn), do: turn
  end

  defmodule Clumsy do
    @moduledoc false
    use Wyram.Ability, state: %{steps: 0}

    @impl true
    def update(turn), do: %{turn | state: %{steps: turn.state.steps + 1}}

    @impl true
    def move(%{state: %{steps: 2}}), do: raise("slipped")
    def move(turn), do: turn
  end

  # Busy for at least this long, on the clock the profile reads.
  def spin(0), do: :ok

  def spin(ms) do
    until = System.monotonic_time() + System.convert_time_unit(ms, :millisecond, :native)
    wait(until)
  end

  defp wait(until), do: if(System.monotonic_time() < until, do: wait(until), else: :ok)

  describe "one step" do
    test "splits a third-party callback, its questions and the terrain" do
      creature = creature([%Lookout{busy_ms: 12}, %Walk{}])
      terrain = fn batch -> spin(5) && ground(batch) end

      {{:ok, _}, [record]} =
        Profile.record(:deep, fn -> Step.advance([{:it, creature, running()}], terrain) end)

      assert %{version: 1, level: :deep, creatures: 1, completed: true} = record

      # Two questions went out in one batch, and the move took a second one.
      assert %{calls: 2, items: 3} = record.batch
      assert %{calls: 1, questions: 2} = record.answer
      assert record.batch.ns >= 10_000_000

      update = call(record, Lookout, :update)
      assert %{calls: 1} = update
      assert update.ns >= 12_000_000

      # Check conservation on this machine, even under scheduler contention.
      assert record.read.calls == 2
      assert call(record, Lookout, :queries).calls == 1
      assert call(record, Walk, :move).calls == 1
      assert record.callback.ns == Enum.sum(Enum.map(record.callbacks, & &1.ns))
      assert record.callback.calls == Enum.sum(Enum.map(record.callbacks, & &1.calls))

      assert record.callback.ns + record.answer.ns + record.read.ns + record.batch.ns <=
               record.step_ns
    end

    test "counts every call of every creature under the ability and the phase" do
      abilities = [%Lookout{ahead: true}, %Jump{}, %Walk{}]
      entries = for n <- 1..5, do: {n, creature(abilities, {n * 4.0, 0.0, 0.5}), running()}

      {{:ok, _}, [record]} = Profile.record(:deep, fn -> Step.advance(entries, &ground/1) end)

      for phase <- [:queries, :update, :arrival_queries, :arrive, :settle] do
        assert %{calls: 5} = call(record, Lookout, phase)
      end

      refute call(record, Lookout, :move)
      assert %{calls: 5} = call(record, Walk, :move)
      assert record.creatures == 5

      # Two questions each before the move, one each about the arrival.
      assert %{calls: 2, questions: 15} = record.answer
      assert %{calls: 3, items: 20} = record.batch
      # A callback that asks is read once, whatever it returned.
      assert record.read.calls == 10

      assert record.callbacks == Enum.sort_by(record.callbacks, &{&1.ability, &1.phase})
    end

    test "a summary has the step, the batches and the answers, and no callbacks" do
      creature = creature([%Lookout{}, %Walk{}])
      terrain = fn batch -> spin(3) && ground(batch) end

      {{:ok, _}, [record]} =
        Profile.record(:summary, fn -> Step.advance([{:it, creature, running()}], terrain) end)

      assert %{level: :summary, read: nil, callback: nil, callbacks: nil} = record
      assert %{calls: 2, items: 3} = record.batch
      assert %{calls: 1, questions: 2} = record.answer
      assert record.batch.ns >= 6_000_000
      assert record.answer.ns + record.batch.ns <= record.step_ns
    end

    test "says when terrain failed" do
      creature = creature([%Lookout{}, %Walk{}])
      broken = fn _ -> {:error, :gone} end

      {{:error, :gone}, [record]} =
        Profile.record(:deep, fn -> Step.advance([{:it, creature, running()}], broken) end)

      assert %{completed: false, batch: %{calls: 1, items: 2}} = record
    end
  end

  describe "the step itself" do
    test "ends the same with a profile, with the same batches in the same order" do
      abilities = [%Lookout{ahead: true}, %Clumsy{}, %Jump{}, %Walk{}]
      start = for n <- 1..7, do: {n, creature(abilities, {n * 3.0, 0.0, n * 1.0})}

      play = fn level ->
        capture_log(fn ->
          run = fn ->
            Enum.reduce(1..6, start, fn number, creatures ->
              input = %{running() | jump: number == 3, yaw: number * 0.3}
              entries = for {id, creature} <- creatures, do: {id, creature, input}
              {:ok, next} = Step.advance(entries, logged(&ground/1))
              Enum.sort(next)
            end)
          end

          result = if level, do: Profile.record(level, run), else: {run.(), []}
          send(self(), {:played, result, Process.delete(:batches)})
        end)

        assert_received {:played, {creatures, records}, batches}
        {creatures, batches, records}
      end

      {plain, batches, []} = play.(nil)
      assert length(batches) > 6

      for level <- [:summary, :deep] do
        {creatures, seen, records} = play.(level)
        assert creatures == plain
        assert seen == batches
        assert length(records) == 6
        assert Enum.sum(Enum.map(records, & &1.batch.calls)) == length(batches)
      end

      # On each second update the next move raises and the runner resets its state.
      assert [%{state: %{steps: 0}, failed: true}] =
               for(%{ability: Clumsy} = entry <- elem(hd(plain), 1).abilities, do: entry)
    end

    test "leaves a failing callback out of the times and keeps the step going" do
      creature = creature([%Clumsy{}, %Walk{}])
      entries = fn creature -> [{:it, creature, running()}] end

      log =
        capture_log(fn ->
          {creature, records} =
            Profile.record(:deep, fn ->
              Enum.reduce(1..3, creature, fn _, creature ->
                {:ok, %{it: next}} = Step.advance(entries.(creature), &ground/1)
                next
              end)
            end)

          send(self(), {:done, creature, records})
        end)

      assert log =~ "Clumsy.move/1 failed"
      assert_received {:done, creature, [first, second, third]}
      assert creature.sequence == 3
      assert %{calls: 1} = call(first, Clumsy, :move)
      refute call(second, Clumsy, :move)
      assert %{calls: 1} = call(third, Clumsy, :move)
      assert %{calls: 1} = call(third, Walk, :move)
    end
  end

  describe "collection" do
    test "is off until this process asks, and touches nothing while it is off" do
      creature = creature([%Lookout{}, %Walk{}])
      before = Process.get()
      refute Profile.level()

      assert {:ok, _} = Step.advance([{:it, creature, running()}], &ground/1)
      assert Process.get() == before
    end

    test "belongs to the process that asked" do
      creature = creature([%Lookout{}, %Walk{}])
      owner = self()
      :ok = Profile.collect(:deep, &send(owner, {:mine, &1}))
      assert Profile.level() == :deep

      Task.async(fn ->
        refute Profile.level()
        {:ok, _} = Step.advance([{:it, creature, running()}], &ground/1)
      end)
      |> Task.await()

      refute_received {:mine, _}

      {:ok, _} = Step.advance([{:it, creature, running()}], &ground/1)
      assert_received {:mine, %{level: :deep, creatures: 1}}

      before = Process.get() |> Keyword.delete(:wyram_step_profile)
      :ok = Profile.stop()
      refute Profile.level()
      assert Process.get() == before

      {:ok, _} = Step.advance([{:it, creature, running()}], &ground/1)
      refute_received {:mine, _}
    end

    test "hands over one record a step, and none are left in the process" do
      creature = creature([%Lookout{}, %Walk{}])
      before = Process.get()

      {_, records} =
        Profile.record(:deep, fn ->
          for _ <- 1..4, do: Step.advance([{:it, creature, running()}], &ground/1)
        end)

      assert length(records) == 4
      assert Process.get() == before
    end

    test "a step that raised leaves nothing behind for the next one" do
      creature = creature([%Lookout{}, %Walk{}])
      entries = [{:it, creature, running()}]
      before = Process.get()

      {:ok, [record]} =
        Profile.record(:deep, fn ->
          assert_raise RuntimeError, fn -> Step.advance(entries, fn _ -> raise "gone" end) end
          with {:ok, _} <- Step.advance(entries, &ground/1), do: :ok
        end)
        |> then(fn {result, records} -> {result, records} end)

      assert %{calls: 1} = call(record, Lookout, :queries)
      assert %{calls: 2, items: 3} = record.batch
      assert Process.get() == before
    end

    test "a receiver that fails is dropped, and the step still counts" do
      creature = creature([%Walk{}])

      log =
        capture_log(fn ->
          :ok = Profile.collect(:summary, fn _ -> raise "full" end)
          assert {:ok, %{it: next}} = Step.advance([{:it, creature, running()}], &ground/1)
          assert next.sequence == 1
        end)

      assert log =~ "full"
      refute Profile.level()
    end

    test "takes only a known level and a receiver of one record" do
      for {level, receiver} <- [{:everything, & &1}, {:deep, fn -> :ok end}] do
        assert_raise FunctionClauseError, fn -> Profile.collect(level, receiver) end
      end
    end

    test "says what a timed call costs" do
      assert %{floor_ns: floor, cost_ns: cost} = Profile.overhead(2_000)
      assert floor >= 0 and cost >= floor
      refute Profile.level()
    end
  end

  defp call(record, ability, phase),
    do: Enum.find(record.callbacks, &(&1.ability == ability and &1.phase == phase))

  defp creature(abilities, position \\ {0.5, 0.0, 0.5}),
    do: %{State.new(%Body{}, abilities, position) | grounded: true}

  defp running, do: %{Input.idle() | forward: 1.0, running: true}

  # Remembers what the terrain was asked, in order.
  defp logged(terrain) do
    fn batch ->
      Process.put(:batches, Process.get(:batches, []) ++ [batch])
      terrain.(batch)
    end
  end

  # Flat ground at height 0, for bodies and for lines.
  defp ground(queries) do
    {:ok,
     Enum.map(queries, fn
       {{x, y, z}, {dx, dy, dz}, _, _} ->
         {{x + dx, max(0.0, y + dy), z + dz}, {false, y + dy < 0.0, false}, false,
          {nil, nil, nil}}

       {:ray, {x, y, z}, {dx, dy, dz}} ->
         {{x + dx, y + dy, z + dz}, nil, false}
     end)}
  end
end
