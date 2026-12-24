defmodule Wyram.Playground.CoursesTest do
  use ExUnit.Case, async: true
  alias Wyram.Ability.Climb
  alias Wyram.Character.{Input, Step}
  alias Wyram.Engine.Native
  alias Wyram.Playground
  alias Wyram.Playground.Course
  alias Wyram.TestCreature

  test "a running jump crosses the narrowest gap and falls into the widest" do
    course = Playground.course("jump_gaps")
    assert elem(run_and_jump(course, 2, -2).position, 1) == 0.0
    assert elem(run_and_jump(course, 7, -2).position, 1) == -2.0
  end

  test "every start of every course is a free place to stand" do
    for course <- Playground.courses() do
      collision = terrain(course)

      for {name, position} <- course.starts do
        body = body(course, name)
        still = Enum.reduce(1..5, body, fn _, body -> step(body, Input.idle(), collision) end)
        assert {course.id, name, still.position} == {course.id, name, position}
        assert still.grounded
      end
    end
  end

  test "walls stand from one to five blocks high" do
    course = Playground.course("walls")
    collision = terrain(course)

    for height <- 1..5 do
      {x, _, _} = Course.start(course, height)
      # Dropping onto the wall finds its top.
      assert_in_delta top(collision, {x, 8.0, -0.5}), height, 1.0e-6
    end
  end

  test "low tunnels let a crawling character through and stop a standing one" do
    course = Playground.course("low_tunnels")
    collision = terrain(course)

    for {name, _} <- course.starts, name != "bend" do
      walk = %{Input.idle() | forward: 1.0}
      assert elem(go(course, name, walk, 200, collision).position, 2) > 0
      crawled = go(course, name, %{walk | crawling: true}, 1200, collision)
      assert elem(crawled.position, 2) < -8
    end
  end

  test "the running track is clear for a hundred blocks" do
    course = Playground.course("track")
    run = %{Input.idle() | forward: 1.0, running: true}
    {_, _, from} = Course.start(course)
    {_, y, to} = go(course, "start", run, 600, terrain(course)).position
    assert y == 0.0
    assert from - to > 100
  end

  test "stepping off a high platform falls its whole height" do
    course = Playground.course("platforms")
    collision = terrain(course)
    heights = for {height, _} <- course.starts, is_integer(height), do: height
    assert Enum.min(heights) <= 3 and Enum.max(heights) >= 20

    for height <- heights do
      assert elem(Course.start(course, height), 1) == height
      off = %{Input.idle() | right: 1.0}
      assert elem(go(course, height, off, 200, collision).position, 1) == 0.0
    end
  end

  defp go(course, start, input, ticks, collision),
    do: Enum.reduce(1..ticks, body(course, start), fn _, body -> step(body, input, collision) end)

  defp top(collision, {x, y, z}) do
    {:ok, [{{_, landed, _}, _, false}]} = collision.([{{x, y, z}, {0.0, -7.9, 0.0}, 0.28, 1.0}])
    landed
  end

  # Runs forward, jumps at the edge of the gap at z = 0 and stops once past `z`.
  defp run_and_jump(course, start, z) do
    collision = terrain(course)
    run = %{Input.idle() | forward: 1.0, running: true}

    Enum.reduce(1..150, body(course, start), fn _, body ->
      at = elem(body.position, 2)

      input =
        cond do
          at < z and body.grounded -> Input.idle()
          at < 0.8 -> %{run | jump: true}
          true -> run
        end

      step(body, input, collision)
    end)
  end

  defp body(course, start) do
    %{
      TestCreature.new(Course.start(course, start), without: [Climb])
      | grounded: true
    }
  end

  defp step(body, input, collision) do
    {:ok, bodies} = Step.advance([{"player", body, input}], collision)
    bodies["player"]
  end

  defp terrain(course) do
    chunks = Course.terrain(course)
    &Native.sweep_bodies(chunks, &1)
  end
end
