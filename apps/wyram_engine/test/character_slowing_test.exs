defmodule Wyram.Engine.CharacterSlowingTest do
  use ExUnit.Case, async: true
  alias Wyram.Capability.Surface
  alias Wyram.Character.{Contact, Input, Step}
  alias Wyram.Engine.{BlockRegistry, Collision, CollisionProbe}
  alias Wyram.Plugin.Providers
  alias Wyram.{TestCreature, TestTerrain}

  @walk %{Input.idle() | forward: 1.0}
  @run %{@walk | running: true}
  @sneak %{@walk | sneaking: true}
  @crawl %{@walk | crawling: true}
  @gaits [@walk, @run, @sneak, @crawl]

  @mud 0.3
  @thicket 0.5

  test "mud takes its part of every gait, and nothing of a jump" do
    for input <- @gaits do
      assert_in_delta pace(input, ground(:mud)), pace(input, ground(:stone)) * (1 - @mud), 1.0e-6
    end

    jump = %{Input.idle() | jump: true, jump_held: true}
    top = fn terrain -> jump |> trace(40, terrain) |> Enum.map(&height/1) |> Enum.max() end
    assert top.(ground(:mud)) > 1.0
    assert top.(ground(:mud)) == top.(ground(:stone))
  end

  test "a thicket slows who passes through it, with no more effect when it is taller" do
    for input <- @gaits, high <- [1, 3] do
      body = List.last(trace(input, 60, thicket(high)))
      assert_in_delta speed(body), pace(input, ground(:stone)) * (1 - @thicket), 1.0e-6
      assert body.contact.blocked == {false, true, false}
      assert_in_delta body.contact.slowing, @thicket, 1.0e-9
      assert Contact.ground(body.contact).slowing == 0.0
    end
  end

  test "a thicket on mud takes more than each alone" do
    both = terrain(&if(&1 == 0, do: :thicket, else: if(&1 < 0, do: :mud)))
    kept = (1 - @mud) * (1 - @thicket)
    assert_in_delta pace(@walk, both), pace(@walk, ground(:stone)) * kept, 1.0e-6
  end

  test "a thicket begins gradually and ends behind the body" do
    # It fills z from -3 to -1, and the body starts in front of it.
    strip =
      build(fn {_, y, z} ->
        cond do
          y < 0 -> :stone
          y == 0 and z in -3..-2 -> :thicket
          true -> nil
        end
      end)

    walked = trace(@walk, 120, strip)
    slowing = Enum.map(walked, & &1.contact.slowing)
    assert hd(slowing) == 0.0 and List.last(slowing) == 0.0
    assert_in_delta Enum.max(slowing), @thicket, 1.0e-9
    assert Enum.any?(slowing, &(&1 > 0.0 and &1 < @thicket / 2))
    assert speed(List.last(walked)) == pace(@walk, ground(:stone))
  end

  test "steering in the air is slower inside a thicket, and a fall is not" do
    air = fn block -> build(fn _ -> block end) end
    fall = fn input, block -> trace(input, 20, air.(block), false) |> List.last() end
    assert speed(fall.(@walk, nil)) > speed(fall.(@walk, :thicket)) * 1.5
    assert elem(fall.(@walk, nil).velocity, 1) == elem(fall.(@walk, :thicket).velocity, 1)
  end

  test "speed from before fades in mud instead of stopping at once" do
    [first | _] = slowed = trace(@run, 100, ground(:mud), true, 9.0)
    assert speed(first) > 8.0
    assert_in_delta speed(List.last(slowed)), pace(@run, ground(:stone)) * (1 - @mud), 1.0e-6
    speeds = Enum.map(slowed, &speed/1)
    assert speeds == Enum.sort(speeds, :desc)
  end

  test "swimming doesn't feel what stands in the water" do
    lake = fn block -> build(fn {_, y, _} -> if y < 0, do: block end) end

    [wet, open] =
      for block <- [:wet_thicket, :water] do
        body = %{TestCreature.new({0.5, -8.0, 0.5}) | yaw: 0.0}
        Enum.reduce(1..60, body, fn _, body -> step(body, @walk, lake.(block)) end)
      end

    assert %{kind: :swim} = wet.action
    assert wet.contact.immersion != nil and wet.contact.slowing > 0
    assert {wet.position, wet.velocity} == {open.position, open.velocity}
  end

  test "blocks without a slowing move a creature exactly as before" do
    # The same terrain without the table of what slows bodies, as when no block has a slowing.
    for input <- @gaits, name <- [:stone, :flower] do
      floor = fn {_, y, _} ->
        if(y < 0, do: :stone, else: if(y == 0 and name != :stone, do: name))
      end

      path = &(input |> trace(60, &1) |> Enum.map(fn body -> {body.position, body.velocity} end))
      assert path.(build(floor)) == path.(build(floor, &Map.delete(&1, :passages)))
    end
  end

  test "only passable blocks that slow are looked for, also where a liquid surrounds them" do
    %{handles: handles, tables: tables} = registry()
    slowing = %{handles.thicket => @thicket, handles.wet_thicket => @thicket}
    assert tables.passages.slowing == slowing

    assert Enum.sort(tables.passages.fills) ==
             Enum.sort(for {id, _} <- slowing, do: {id, id, 1.0})
  end

  test "lines don't get a slowing, and missing terrain has none" do
    chunks = chunks(fn _ -> :thicket end)
    ray = {:ray, {0.5, 0.5, 0.5}, {0.0, 0.0, -4.0}}
    body = {{0.5, 0.0, 0.5}, {0.0, 0.0, 0.0}, 0.28, 1.8}
    tables = registry().tables
    assert {:ok, [line, {_, slowing}, line]} = Collision.sweep(chunks, [ray, body, ray], tables)
    assert {{0.5, 0.5, -3.5}, nil, false} = line
    assert_in_delta slowing, @thicket, 1.0e-9

    far = {{100.5, 0.0, 0.5}, {0.0, 0.0, 0.0}, 0.28, 1.8}
    assert {:ok, [result]} = Collision.sweep(chunks, [far], tables)
    assert %{unavailable: true, slowing: +0.0} = Contact.new(result, {0.0, 0.0, 0.0})
  end

  test "the collision probe explains a wall behind a thicket" do
    chunks = chunks(fn {x, _, _} -> if x < 0, do: :stone, else: :thicket end)
    %{handles: %{stone: stone}, tables: tables} = registry()
    move = {{0.5, 0.0, 0.5}, {-1.0, 0.0, 0.0}, 0.25, 0.75}
    {:ok, [{_, slowing} = result]} = Collision.sweep(chunks, [move], tables)
    assert_in_delta slowing, @thicket, 1.0e-9
    snapshots = for {key, data} <- chunks, do: {key, %{data: data, revision: 1}}

    assert %{outcome: "blocked", contacts: [%{reason: "solid", side: :east, id: ^stone}]} =
             CollisionProbe.explain(move, result, snapshots, tables)
  end

  defp pace(input, terrain), do: input |> trace(120, terrain) |> List.last() |> speed()
  defp speed(%{velocity: {x, _, z}}), do: :math.sqrt(x * x + z * z)
  defp height(%{position: {_, y, _}}), do: y

  # It feels the ground once before it starts.
  defp trace(input, steps, terrain, grounded \\ true, speed \\ 0.0) do
    body = %{TestCreature.new({0.5, 0.0, 0.5}) | grounded: grounded}
    body = if grounded, do: step(body, Input.idle(), terrain), else: body
    body = %{body | velocity: {0.0, 0.0, -speed}}
    Enum.scan(1..steps, body, fn _, body -> step(body, input, terrain) end)
  end

  defp step(body, input, terrain) do
    {:ok, %{"player" => next}} = Step.advance([{"player", body, input}], terrain)
    refute next.unavailable
    next
  end

  defp ground(block), do: terrain(&if(&1 < 0, do: block))
  defp thicket(high), do: terrain(&if(&1 < 0, do: :stone, else: if(&1 < high, do: :thicket)))
  defp terrain(block), do: build(fn {_, y, _} -> block.(y) end)

  defp build(block, change \\ & &1) do
    chunks = chunks(block)
    tables = change.(registry().tables)
    &Collision.sweep(chunks, &1, tables)
  end

  defp chunks(block) do
    handles = registry().handles
    TestTerrain.chunks(&Map.fetch!(handles, block.(&1)), {-1..0, -2..1, -2..0})
  end

  # The blocks go through the capability and the registry like those of an installed plugin.
  defp registry do
    solid = %{
      geometry: %{primitive: :cube},
      collision: %{primitive: :cube},
      material: %{color: {1, 2, 3}, mode: :opaque}
    }

    spray = %{solid | geometry: %{primitive: :spray}, collision: %{primitive: :none}}
    water = %{flow_ms: 200, max_level: 7, thickness: 1.0, buoyancy: 1.0}

    # Water ignores a slowing. It has a thickness.
    blocks = [
      {"stone", solid},
      {"mud", Map.merge(solid, surface(@mud))},
      {"flower", Map.merge(spray, surface(0))},
      {"thicket", Map.merge(spray, surface(@thicket))},
      {"water",
       %{solid | collision: %{primitive: :none}}
       |> Map.put(:liquid, water)
       |> Map.merge(surface(0.9))}
    ]

    expanded =
      BlockRegistry.expand(
        for {name, descriptor} <- blocks, do: %{id: "test:" <> name, descriptor: descriptor}
      )

    ids = expanded |> Enum.map(& &1.id) |> Enum.with_index(1) |> Map.new()
    wet = ids["test:thicket#in_test:water"]
    named = for {name, _} <- blocks, into: %{}, do: {String.to_atom(name), ids["test:" <> name]}

    %{
      handles: Map.merge(named, %{nil: 0, wet_thicket: wet}),
      tables: BlockRegistry.tables(expanded, ids)
    }
  end

  defp surface(slowing) do
    {:ok, lowered} = Providers.Surface.lower(%Surface{hooks: false, slowing: slowing}, %{})
    lowered
  end
end
