# Run from web/engine with `elixir test/sky_samples_test.exs`. It needs neither Mix nor Popcorn.
ExUnit.start()

# Every sample in this suite supplies its own fetch function.
previous = Code.compiler_options(no_warn_undefined: [Wyram.Engine.Sky])
Code.require_file("../lib/sky_samples.ex", __DIR__)
Code.compiler_options(previous)

defmodule Wyram.Web.SkySamplesTest do
  use ExUnit.Case, async: false

  alias Wyram.Web.SkySamples

  setup do
    start_supervised!({Task.Supervisor, name: Wyram.Engine.StreamSupervisor})
    :ok
  end

  # A sky that the test answers when it likes, as the Wasm instance does behind terrain.
  defp slow do
    test = self()

    fn place ->
      send(test, {:sampling, self(), place})

      receive do
        {:answer, sky} -> sky
        :crash -> exit(:lost)
      end
    end
  end

  defp sampling do
    assert_receive {:sampling, task, place}
    {task, place}
  end

  defp answer(task, sky) do
    send(task, {:answer, sky})
    assert_receive {ref, {:sky, ^sky}} when is_reference(ref)
    ref
  end

  defp tasks, do: Task.Supervisor.children(Wyram.Engine.StreamSupervisor)

  test "a sample is taken off the caller, which gets it as a message" do
    samples = SkySamples.refresh(SkySamples.new(), {1.5, 70.0, -3.0}, slow())
    # The caller is here already, long before the sky is known.
    {task, place} = sampling()
    assert place == {1.5, 70.0, -3.0}

    ref = answer(task, %{hour: 9.0})

    assert {samples, %{hour: 9.0}} =
             SkySamples.complete(samples, ref, %{hour: 9.0}, place, slow())

    assert samples == SkySamples.new()
    # Its end is not reported a second time.
    refute_receive {:DOWN, ^ref, _, _, _}, 50
  end

  test "regular refreshes while a sample is on its way start no other" do
    samples = SkySamples.refresh(SkySamples.new(), {0, 0, 0}, slow())
    {task, _} = sampling()

    samples =
      Enum.reduce(1..100, samples, fn second, samples ->
        SkySamples.refresh(samples, {second, 0, 0}, slow())
      end)

    refute_receive {:sampling, _, _}, 50
    assert tasks() == [task]

    # Use the place at completion, even if it changed after the last refresh.
    ref = answer(task, %{hour: 8.0})
    assert {samples, nil} = SkySamples.complete(samples, ref, %{hour: 8.0}, {101, 0, 0}, slow())
    assert {latest, {101, 0, 0}} = sampling()
    ref = answer(latest, %{hour: 9.0})

    assert {_, %{hour: 9.0}} =
             SkySamples.complete(samples, ref, %{hour: 9.0}, {101, 0, 0}, slow())
  end

  test "motion within the same floored cell keeps the sample" do
    samples = SkySamples.refresh(SkySamples.new(), {-1.0, 4.1, -3.7}, slow())
    {task, _} = sampling()
    ref = answer(task, %{hour: 8.0})

    assert {_, %{hour: 8.0}} =
             SkySamples.complete(samples, ref, %{hour: 8.0}, {-0.1, 4.9, -4}, slow())
  end

  test "flight across cells gets one immediate follow-up, then waits for a refresh" do
    samples = SkySamples.refresh(SkySamples.new(), {0, 0, 0}, slow())
    {task, _} = sampling()
    ref = answer(task, %{})
    assert {samples, nil} = SkySamples.complete(samples, ref, %{}, {0, -0.1, 0}, slow())
    assert {latest, {0, -0.1, 0}} = sampling()
    ref = answer(latest, %{})
    assert {samples, nil} = SkySamples.complete(samples, ref, %{}, {0, -0.1, -0.1}, slow())
    refute_receive {:sampling, _, _}, 50
    SkySamples.refresh(samples, {0, -1, -2}, slow())
    assert {_, {0, -1, -2}} = sampling()
  end

  test "a sample from before the time changed is dropped, and exactly one more is taken" do
    samples = SkySamples.refresh(SkySamples.new(), {0, 0, 0}, slow())
    {old, _} = sampling()

    # Three hours pass, then the weather is chosen, all while the first sample waits.
    samples =
      samples |> SkySamples.changed({0, 0, 0}, slow()) |> SkySamples.changed({0, 0, 0}, slow())

    refute_receive {:sampling, _, _}, 50

    ref = answer(old, %{hour: 8.0})
    assert {samples, nil} = SkySamples.complete(samples, ref, %{hour: 8.0}, {7, 0, 0}, slow())
    {new, place} = sampling()
    assert place == {7, 0, 0}
    assert tasks() == [new]

    ref = answer(new, %{hour: 11.0})

    assert {samples, %{hour: 11.0}} =
             SkySamples.complete(samples, ref, %{hour: 11.0}, {7, 0, 0}, slow())

    assert samples == SkySamples.new()
    refute_receive {:sampling, _, _}, 50
  end

  test "a change while nothing is on its way samples at once" do
    SkySamples.changed(SkySamples.new(), {4, 5, 6}, slow())
    assert {_, {4, 5, 6}} = sampling()
  end

  test "an answer that belongs to no sample on its way is dropped" do
    samples = SkySamples.refresh(SkySamples.new(), {0, 0, 0}, slow())
    {task, _} = sampling()

    assert SkySamples.complete(samples, make_ref(), %{hour: 1.0}, {0, 0, 0}, slow()) ==
             {samples, nil}

    assert SkySamples.complete(SkySamples.new(), make_ref(), %{hour: 1.0}, {0, 0, 0}, slow()) ==
             {SkySamples.new(), nil}

    assert tasks() == [task]
  end

  @tag capture_log: true
  test "a sample that fails frees its place, and only the next refresh takes another" do
    samples = SkySamples.refresh(SkySamples.new(), {0, 0, 0}, slow())
    {task, _} = sampling()
    samples = SkySamples.changed(samples, {0, 0, 0}, slow())
    send(task, :crash)
    assert_receive {:DOWN, ref, :process, ^task, :lost}

    # Some other task's end changes nothing.
    assert SkySamples.failed(samples, make_ref()) == samples
    samples = SkySamples.failed(samples, ref)
    assert samples == SkySamples.new()
    refute_receive {:sampling, _, _}, 50
    assert tasks() == []

    SkySamples.refresh(samples, {1, 1, 1}, slow())
    assert {_, {1, 1, 1}} = sampling()
  end
end
