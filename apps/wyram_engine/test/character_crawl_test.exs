defmodule Wyram.Engine.CharacterCrawlTest do
  use ExUnit.Case, async: true
  alias Wyram.Ability.Crawl
  alias Wyram.Character.{Input, Step}
  alias Wyram.TestCreature
  alias Wyram.TestTerrain

  test "crawl crosses a one-block tunnel and a negative chunk seam without displacement snaps" do
    solid = fn {_, y, _} -> y < 0 or y == 1 end
    body = %{TestCreature.new({-15.9, 0.0, 0.5}) | grounded: true}
    input = %{Input.idle() | crawling: true, sneaking: true, running: true, right: -1.0}
    next = Enum.reduce(1..100, body, fn _, body -> advance(body, input, solid) end)
    assert next.posture == :prone
    assert next.mode == :crawl
    assert next.height == 0.6
    assert next.eye_height == 0.45
    assert_in_delta elem(next.position, 0), -15.9 - %Crawl{}.speed * 2, 1.0e-8
    assert elem(next.position, 1) == 0.0
    refute next.unavailable
  end

  test "blocked release remains prone; explicit crouch and clear standing expand at the feet" do
    body = TestCreature.new({0.5, 0.0, 0.5})
    tunnel = fn {_, y, _} -> y < 0 or y == 1 end
    prone = advance(body, %{Input.idle() | crawling: true}, tunnel)
    released = advance(prone, Input.idle(), tunnel)
    assert released.posture == :prone
    crouch = advance(released, %{Input.idle() | sneaking: true}, tunnel)
    assert crouch.posture == :crouch
    assert crouch.position == released.position
    standing = advance(crouch, Input.idle(), fn {_, y, _} -> y < 0 end)
    assert standing.posture == :stand
    assert standing.position == crouch.position
  end

  test "crawling cannot move through a solid voxel step" do
    body = %{TestCreature.new({0.5, 0.0, 0.5}) | grounded: true}
    input = %{Input.idle() | crawling: true, right: 1.0}
    solid = fn {x, y, _} -> y < 0 or (x == 1 and y == 0) end
    next = Enum.reduce(1..100, body, fn _, body -> advance(body, input, solid) end)
    assert_in_delta elem(next.position, 0), 0.72, 1.0e-8
    assert next.grounded
  end

  defp advance(body, input, solid) do
    collision = TestTerrain.solid(solid, {-2..0, -1..0, -1..0})
    {:ok, bodies} = Step.advance([{"player", body, input}], collision)
    bodies["player"]
  end
end
