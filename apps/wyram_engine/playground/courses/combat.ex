defmodule Wyram.Playground.Courses.Combat do
  @moduledoc """
  Dummies to hit. They never hit back and never fall. Three stand in a row behind a run-up: a light
  one, a heavy one and one with plates. One stands below a platform, for hits out of a fall, and
  one below a beam that a hook holds on to, for hits out of a swing.
  """
  alias Wyram.Playground.Course

  def course do
    %Course{
      id: "combat",
      starts: [
        {"row", {7.5, 0.0, 14.5}},
        {"platform", {22.5, 4.0, 2.5}},
        {"swing", {34.5, 4.0, 7.5}}
      ],
      boxes:
        [
          {0..14, -1..-1, -8..0, "wyram:wood"},
          {20..24, 0..3, 0..4, "wyram:stone"},
          {20..24, -1..-1, -8..-1, "wyram:wood"},
          {32..36, 0..3, 6..9, "wyram:stone"},
          {32..36, 13..13, -3..-2, "wyram:wood"},
          {32..36, -1..-1, -8..5, "wyram:wood"}
        ] ++
          for(step <- 0..3, do: {20..21, 0..step, (8 - step)..(8 - step), "wyram:stone"}) ++
          for(step <- 0..3, do: {32..33, 0..step, (13 - step)..(13 - step), "wyram:stone"}),
      creatures: [
        {"dummy_light", "test_playground:light_dummy", {3.5, 0.0, -3.5}, :math.pi()},
        {"dummy_heavy", "test_playground:heavy_dummy", {7.5, 0.0, -3.5}, :math.pi()},
        {"dummy_plated", "test_playground:plated_dummy", {11.5, 0.0, -3.5}, :math.pi()},
        {"dummy_below", "test_playground:light_dummy", {22.5, 0.0, -3.5}, :math.pi()},
        {"dummy_swing", "test_playground:light_dummy", {34.5, 0.0, -2.5}, :math.pi()}
      ]
    }
  end
end
