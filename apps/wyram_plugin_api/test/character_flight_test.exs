defmodule Wyram.Character.FlightTest do
  use ExUnit.Case, async: true
  alias Wyram.Ability.{Fly, Walk}
  alias Wyram.Character.{Definition, Input, State, Step}

  test "flight requests are bounded sequenced intent and survive release" do
    packet =
      %{Input.idle() | sequence: 1}
      |> Map.from_struct()
      |> Map.new(fn {k, v} -> {Atom.to_string(k), v} end)
      |> Map.put("flight_request", 3)

    assert {:ok, input} = Input.decode(packet)
    assert Map.get(input, :flight_request) == 3
    assert Map.get(Input.release(input), :flight_request) == 3
    assert {:error, :invalid_input} = Input.decode(Map.put(packet, "flight_request", -1))
  end

  test "fresh flight intent puts creatures that can fly into collision checked hovering" do
    body = flyer({0.5, 20.0, 0.5})
    input = Map.put(Input.idle(), :flight_request, 1)
    next = step(body, input)
    assert next.mode == :fly
    assert next.position == body.position
    assert next.velocity == {0.0, 0.0, 0.0}
  end

  test "single jumps and creatures that can't fly retain ordinary movement" do
    body = %{State.new(%{Definition.player() | position: {0.5, 0.0, 0.5}}) | grounded: true}
    ordinary = step(body, %{Input.idle() | jump: true, flight_request: 1})
    assert ordinary.mode == :walk
    assert ordinary.transition == :takeoff
    enabled = %{flyer({0.5, 0.0, 0.5}) | grounded: true}
    jumping = step(enabled, %{Input.idle() | jump: true})
    assert jumping.mode == :walk
  end

  test "flight normalizes three dimensional movement and Shift descends without crouching" do
    body = flying({0.5, 20.0, 0.5})
    input = Map.merge(Input.idle(), %{jump: true, forward: 1.0, right: 1.0})
    body = Enum.reduce(1..30, body, fn _, body -> step(body, input) end)
    {vx, vy, vz} = body.velocity
    assert_in_delta :math.sqrt(vx * vx + vy * vy + vz * vz), %Fly{}.speed, 1.0e-9
    assert vy > 0

    assert {:ok, %{"player" => descending}} =
             Step.advance(
               [
                 {"player", %{body | velocity: {0.0, 0.0, 0.0}},
                  %{Input.idle() | sneaking: true, crawling: true, rolling: true}}
               ],
               &collision_floor/1
             )

    assert descending.mode == :fly
    assert descending.posture == :stand
    assert descending.action.kind == :fly
    assert elem(descending.velocity, 1) < 0
  end

  test "Run boosts configured flight in the combined direction and brakes back to cruise" do
    run = %{Input.idle() | flight_request: 1, running: true, forward: 1.0, right: 1.0, jump: true}
    fly = fn body, input, count -> Enum.reduce(1..count, body, fn _, b -> step(b, input) end) end
    body = flyer({0.5, 20.0, 0.5}, %Fly{run_multiplier: 2.5})
    fast = fly.(body, run, 15)
    {x, y, z} = fast.velocity
    assert_in_delta x, 30.0 / :math.sqrt(3.0), 1.0e-9
    assert_in_delta y, x, 1.0e-9
    assert_in_delta z, -x, 1.0e-9
    assert fly.(fast, run, 20).velocity == fast.velocity

    cruise = fly.(fast, %{run | running: false}, 10)
    assert_in_delta elem(cruise.velocity, 0), 12.0 / :math.sqrt(3.0), 1.0e-9
    assert step(fast, Input.release(run)).velocity == {0.0, 0.0, 0.0}

    ordinary = fly.(flyer(body.position), run, 30)
    assert_in_delta elem(ordinary.velocity, 0), elem(cruise.velocity, 0), 1.0e-9
  end

  test "holding Run before takeoff still lets a stationary flyer lift and hover" do
    body = %{flyer({0.5, 0.0, 0.5}, %Fly{run_multiplier: 2.5}) | grounded: true}
    input = %{Input.idle() | flight_request: 1, running: true}
    hover = body |> step(input) |> step(input) |> step(input)
    assert hover.mode == :fly
    assert elem(hover.position, 1) > 0.0
    assert hover.velocity == {0.0, 0.0, 0.0}
  end

  test "landing restores walking once without replaying the consumed gesture" do
    request = %{Input.idle() | flight_request: 1}
    body = %{flying({0.5, 0.1, 0.5}) | velocity: {12.0, -12.0, 0.0}}
    landed = step(body, request)
    assert landed.mode == :walk
    assert landed.grounded
    {vx, vy, vz} = landed.velocity
    assert vy == 0.0
    assert_in_delta :math.sqrt(vx * vx + vz * vz), %Walk{}.walk_speed, 1.0e-9
    assert step(landed, request).mode == :walk
    assert step(landed, %{request | flight_request: 2}).mode == :fly
  end

  test "hovering only lands on actual foot support and launch leaves the ground" do
    flying = flying({0.5, 5.0, 0.5})
    landed = step(%{flying | position: {0.5, 0.0, 0.5}}, Input.idle())
    assert landed.mode == :walk
    assert landed.grounded
    body = %{flying | position: {0.5, 0.03, 0.5}}

    assert {:ok, %{"player" => hovering}} =
             Step.advance([{"player", body, Input.idle()}], &collision_floor/1)

    assert hovering.mode == :fly
    assert hovering.position == body.position
    walking = %{flyer({0.5, 0.0, 0.5}) | grounded: true}

    assert {:ok, %{"player" => takeoff}} =
             Step.advance(
               [{"player", walking, Map.put(Input.idle(), :flight_request, 1)}],
               &collision_floor/1
             )

    assert takeoff.mode == :fly
    assert elem(takeoff.position, 1) > 0
  end

  test "walls, ceilings and unavailable terrain do not falsely count as landing" do
    body = %{flying({0.5, 20.0, 0.5}) | velocity: {2.0, 2.0, 0.0}}
    up = %{Input.idle() | jump: true, right: 1.0}
    corner = fn queries -> {:ok, Enum.map(queries, &corner/1)} end
    hit = step(body, up, corner)
    assert hit.mode == :fly
    refute hit.grounded
    assert hit.velocity == {0.0, 0.0, 0.0}

    unknown = fn queries ->
      {:ok, Enum.map(queries, &{elem(&1, 0), {false, true, false}, true, {nil, nil, nil}})}
    end

    missing = step(%{body | velocity: {0.0, -2.0, 0.0}}, Input.idle(), unknown)

    assert missing.mode == :fly
    assert missing.unavailable
    refute missing.grounded
    assert missing.velocity == {0.0, 0.0, 0.0}
    assert step(missing, Input.idle()).position == body.position
  end

  defp flyer(position, ability \\ %Fly{}) do
    %{body: body, abilities: abilities} = Definition.player()
    State.new(body, [ability | abilities], position)
  end

  defp flying(position),
    do: position |> flyer() |> step(%{Input.idle() | flight_request: 1})

  defp step(body, input, terrain \\ &collision_floor/1) do
    {:ok, %{"player" => next}} = Step.advance([{"player", body, input}], terrain)
    next
  end

  # Stops sideways and upward movement, with nothing below.
  defp corner({{x, y, z}, {dx, dy, dz}, _, _}),
    do: {{x, y + min(dy, 0.0), z + dz}, {dx != 0.0, dy > 0.0, false}, false, {nil, nil, nil}}

  defp collision_floor(queries) do
    {:ok,
     Enum.map(queries, fn {{x, y, z}, {dx, dy, dz}, _, _} ->
       next_y = y + dy
       {{x + dx, max(0.0, next_y), z + dz}, {false, next_y < 0.0, false}, false, {nil, nil, nil}}
     end)}
  end
end
