defmodule Wyram.Engine.CharacterLiquidTest do
  use ExUnit.Case, async: true
  alias Wyram.Ability.{Crawl, Fly, Hang, Jump, Roll, Slide, Sneak, Walk, WallSlide}
  alias Wyram.Character.{Body, Input, State, Step}
  alias Wyram.TestTerrain

  # Creatures here can't swim. This is what the body itself does in a liquid.
  @land [%Roll{}, %WallSlide{}, %Hang{}, %Jump{}, %Crawl{}, %Sneak{}, %Walk{}, %Slide{}]

  test "a liquid takes the speed of a fall gradually, and a thick one much sooner" do
    [water, lava] =
      for liquid <- [:water, :lava], do: trace(faller(), Input.idle(), lake(liquid), 250)

    speeds = for body <- water, body.contact.immersion, do: -elem(body.velocity, 1)
    # It enters fast, and no step takes more than an eighth of it.
    assert hd(speeds) > 20

    for {before, now} <- Enum.zip(speeds, tl(speeds)),
        before > 2,
        do: assert(now > before * 0.875)

    [deep, shallow] = for bodies <- [water, lava], do: -lowest(bodies)
    assert deep > 4 and deep < 8
    assert shallow > 1.5 and shallow < deep / 2
  end

  test "the standard body floats up slowly and comes to rest at the surface" do
    rising = trace(creature({0.5, -12.0, 0.5}), Input.idle(), lake(:water), 100)
    speeds = for body <- Enum.drop(rising, 50), do: elem(body.velocity, 1)
    assert Enum.min(speeds) > 0.3 and Enum.max(speeds) < 0.8

    resting = trace(creature({0.5, -2.5, 0.5}), Input.idle(), lake(:water), 1000) |> List.last()
    assert abs(elem(resting.velocity, 1)) < 0.001
    # Some of it stays above the water.
    assert resting.contact.immersion.part > 0.8 and resting.contact.immersion.part < 1.0
  end

  test "buoyancy lets other creatures hover or sink, and depends on the liquid too" do
    hover = creature({0.5, -5.0, 0.5}, body: %Body{buoyancy: 1.0})
    still = run(hover, lake(:water), 150)
    assert_in_delta height(run(still, lake(:water), 500)), height(still), 1.0e-3
    # Lava carries more than water.
    assert height(run(hover, lake(:lava), 500)) > -4.0

    sinks = creature({0.5, -5.0, 0.5}, body: %Body{buoyancy: 0.8})
    sinking = trace(sinks, Input.idle(), lake(:water), 500)
    assert -lowest_speed(sinking) > 1.0 and -lowest_speed(sinking) < 3.0
    assert %{grounded: true} = List.last(sinking)
    assert height(List.last(sinking)) == -16.0

    # In a liquid that carries nothing, everything sinks.
    void = lake(:water, liquids: %{water: %{buoyancy: 0.0}})
    assert run(creature({0.5, -5.0, 0.5}), void, 500).grounded
  end

  test "walking in shallow water stays precise and only gets a little slower" do
    walk = %{Input.idle() | forward: 1.0}

    [dry, ankle, chest] =
      for cell <- [nil, {:water, 6}, :water] do
        walking = trace(creature({0.5, 0.0, 12.5}), walk, ford(cell), 50)
        assert Enum.all?(walking, & &1.grounded)
        stopped = run(List.last(walking), ford(cell), 10)
        assert stopped.velocity == {0.0, 0.0, 0.0}
        speed(List.last(walking))
      end

    assert_in_delta dry, 5.0, 1.0e-6
    assert ankle > 4.4 and ankle < dry
    assert chest > 3.3 and chest < ankle

    lava = trace(creature({0.5, 0.0, 12.5}), walk, ford(:lava), 50) |> List.last()
    assert speed(lava) < chest * 0.75
  end

  test "deep water makes running not worth it, without stopping it at once" do
    run = %{Input.idle() | forward: 1.0, running: true}

    # Dry land, and water one block deep from z = 0 on.
    shore =
      TestTerrain.build(fn
        {_, y, z} when y < -1 or (y < 0 and z >= 0) -> :stone
        {_, -1, _} -> :water
        _ -> nil
      end)

    wading = trace(creature({0.5, 0.0, 14.5}), run, shore, 140)
    wet = for body <- wading, body.contact.immersion, do: speed(body)
    assert hd(wet) > 8.5
    for {before, now} <- Enum.zip(wet, tl(wet)), do: assert(before - now < 1.0)
    assert List.last(wet) < 6.0
  end

  test "a jump out of water one block deep is an ordinary jump" do
    jump = %{Input.idle() | jump: true}
    start = %{creature({0.5, 0.0, 0.5}) | grounded: true}
    peak = trace(start, jump, ford(:water), 40) |> Enum.map(&height/1) |> Enum.max()
    assert peak > 1.2 and peak < 1.8
  end

  test "crouching and lying down in shallow water keeps the feet on the ground for the standard body" do
    for input <- [%{Input.idle() | sneaking: true}, %{Input.idle() | crawling: true}] do
      low = trace(creature({0.5, 0.0, 0.5}), %{input | forward: 1.0}, ford({:water, 5}), 50)
      assert Enum.all?(low, & &1.grounded)
      assert speed(List.last(low)) > 0.5
    end
  end

  test "flying doesn't feel the water" do
    abilities = [%Fly{} | @land]
    fly = %{Input.idle() | flight_request: 1, forward: 1.0}
    flying = run(creature({0.5, -5.0, 12.5}, abilities: abilities), lake(:water), 60, fly)
    assert %{mode: :fly} = flying
    assert_in_delta speed(flying), 12.0, 1.0e-6
    assert_in_delta height(flying), -5.0, 1.0e-6
  end

  test "a creature that can't swim drifts slowly at the surface, whatever it tries" do
    pool = banked_pool()
    afloat = run(creature({0.5, -1.7, 8.5}, abilities: @land -- [%Hang{}]), pool, 200)

    for input <- [
          %{jump: true},
          %{running: true},
          %{sneaking: true},
          %{crawling: true},
          %{rolling: true},
          %{running: true, sneaking: true}
        ] do
      input = struct!(Input.idle(), Map.put(input, :forward, 1.0))
      drifting = trace(afloat, input, pool, 600)
      assert Enum.all?(drifting, &(speed(&1) < 3.5)), inspect(input)
      assert Enum.all?(drifting, &(&1.contact.immersion.part > 0.7)), inspect(input)
      # It moves, and gets no further than the bank.
      z = elem(List.last(drifting).position, 2)
      assert z < 2.0 and z > -7.721, inspect(input)
    end
  end

  test "a creature that can't swim pulls itself out where it can grab the bank" do
    afloat = run(creature({0.5, -1.7, 0.5}), banked_pool(), 200)
    over = %{Input.idle() | forward: 1.0, jump: true}
    out = run(afloat, banked_pool(), 600, over)
    assert elem(out.position, 1) >= 0.0
    assert elem(out.position, 2) < -8.0
    assert out.contact.immersion == nil
  end

  # Water four blocks deep, up to the top of a bank at -8.
  defp banked_pool do
    TestTerrain.build(fn
      {_, y, z} when y < -4 or (z < -8 and y < 0) -> :stone
      {_, y, _} when y < 0 -> :water
      _ -> nil
    end)
  end

  defp faller, do: creature({0.5, 10.0, 0.5})

  defp lake(liquid, options \\ []) do
    block = fn
      {_, y, _} when y < -16 -> :stone
      {_, y, _} when y < 0 -> liquid
      _ -> nil
    end

    TestTerrain.build(block, options)
  end

  # A floor at 0 under one block of something.
  defp ford(cell) do
    TestTerrain.build(fn
      {_, y, _} when y < 0 -> :stone
      {_, 0, _} -> cell
      _ -> nil
    end)
  end

  defp creature(position, options \\ []) do
    State.new(
      Keyword.get(options, :body, %Body{}),
      Keyword.get(options, :abilities, @land),
      position
    )
  end

  defp run(body, terrain, steps, input \\ Input.idle()),
    do: body |> trace(input, terrain, steps) |> List.last()

  defp trace(body, input, terrain, steps),
    do: Enum.scan(1..steps, body, fn _, body -> step(body, input, terrain) end)

  defp step(body, input, terrain) do
    {:ok, bodies} = Step.advance([{"player", body, input}], terrain)
    bodies["player"]
  end

  defp height(%{position: {_, y, _}}), do: y
  defp lowest(bodies), do: bodies |> Enum.map(&height/1) |> Enum.min()
  defp lowest_speed(bodies), do: bodies |> Enum.map(&elem(&1.velocity, 1)) |> Enum.min()
  defp speed(%{velocity: {x, _, z}}), do: :math.sqrt(x * x + z * z)
end
