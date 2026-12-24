defmodule Wyram.Playground do
  @moduledoc """
  A flat world with a course for every move, for development only.

  To add a course, write a module in `courses/` with a `course/0` function and add it to
  the end of `@courses`. It then gets its own place in the playground, and tests can use
  it through `course/1` and `Wyram.Playground.Course.terrain/2`.
  """
  alias Wyram.Playground.{Course, Courses}

  # The order fixes where each course stands, so add new ones at the end.
  @courses [
    Courses.JumpGaps,
    Courses.Walls,
    Courses.LowTunnels,
    Courses.Track,
    Courses.Platforms
  ]

  @doc "Every course, in its own coordinates."
  @spec courses() :: [Course.t()]
  def courses, do: Enum.map(@courses, & &1.course())

  @doc "One course in its own coordinates."
  @spec course(String.t()) :: Course.t()
  def course(id) do
    Enum.find(courses(), &(&1.id == id)) ||
      raise ArgumentError, "there is no course #{inspect(id)}; choose from #{names()}"
  end

  defp names, do: Enum.map_join(courses(), ", ", & &1.id)
end
