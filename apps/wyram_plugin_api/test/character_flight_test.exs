defmodule Wyram.Character.FlightTest do
  use ExUnit.Case, async: true
  alias Wyram.Character.{Input, Profile, State, Step}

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

  test "fresh flight intent opts enabled characters into collision checked hovering" do
    profile = Map.put(Profile.default(), :fly_enabled, true)
    body = State.new(profile, {0.5, 20.0, 0.5})
    input = Map.put(Input.idle(), :flight_request, 1)
    next = step(body, input)
    assert next.mode == :fly
    assert next.position == body.position
    assert next.velocity == {0.0, 0.0, 0.0}
  end

  test "single jumps and disabled profiles retain ordinary movement" do
    body = %{State.new(Profile.default(), {0.5, 0.0, 0.5}) | grounded: true}
    ordinary = step(body, %{Input.idle() | jump: true, flight_request: 1})
    assert ordinary.mode == :walk
    assert ordinary.transition == :jump_start
    enabled = %{State.new(flyer(), {0.5, 0.0, 0.5}) | grounded: true}
    jumping = step(enabled, %{Input.idle() | jump: true})
    assert jumping.mode == :walk
  end

  test "flight tuning rejects invalid flags and speeds" do
    for {key, value} <- [fly_enabled: "yes", fly_speed: 0, fly_speed: 101, fly_acceleration: 0] do
      assert {:error, :invalid_character_profile} =
               Profile.validate(Map.put(Profile.default(), key, value))
    end
  end

  test "flight normalizes three dimensional movement and Shift descends without crouching" do
    body = flying({0.5, 20.0, 0.5})
    input = Map.merge(Input.idle(), %{jump: true, forward: 1.0, right: 1.0})
    body = Enum.reduce(1..30, body, fn _, body -> step(body, input) end)
    {vx, vy, vz} = body.velocity
    assert_in_delta :math.sqrt(vx * vx + vy * vy + vz * vz), flyer().fly_speed, 1.0e-9
    assert vy > 0

    assert {:ok, %{"player" => descending}} =
             Step.advance(
               [
                 {"player", %{body | velocity: {0.0, 0.0, 0.0}},
                  %{Input.idle() | sneaking: true, crawling: true, rolling: true, climbing: true}}
               ],
               &collision_floor/1
             )

    assert descending.mode == :fly
    assert descending.posture == :stand
    assert descending.action.kind == :fly
    assert elem(descending.velocity, 1) < 0
  end

  test "landing restores walking once without replaying the consumed gesture" do
    request = %{Input.idle() | flight_request: 1}
    body = %{flying({0.5, 0.1, 0.5}) | velocity: {12.0, -12.0, 0.0}}
    landed = step(body, request)
    assert landed.mode == :walk
    assert landed.grounded
    {vx, vy, vz} = landed.velocity
    assert vy == 0.0
    assert_in_delta :math.sqrt(vx * vx + vz * vz), flyer().walk_speed, 1.0e-9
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
    walking = %{State.new(flyer(), {0.5, 0.0, 0.5}) | grounded: true}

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
      {:ok, Enum.map(queries, &{elem(&1, 0), {false, true, false}, true})}
    end

    missing = step(%{body | velocity: {0.0, -2.0, 0.0}}, Input.idle(), unknown)

    assert missing.mode == :fly
    assert missing.unavailable
    refute missing.grounded
    assert missing.velocity == {0.0, 0.0, 0.0}
    assert step(missing, Input.idle()).position == body.position
  end

  defp flyer, do: %{Profile.default() | fly_enabled: true}

  defp flying(position),
    do: flyer() |> State.new(position) |> step(%{Input.idle() | flight_request: 1})

  defp step(body, input, terrain \\ &collision_floor/1) do
    {:ok, %{"player" => next}} = Step.advance([{"player", body, input}], terrain)
    next
  end

  # Stops sideways and upward movement, with nothing below.
  defp corner({{x, y, z}, {dx, dy, dz}, _, _}),
    do: {{x, y + min(dy, 0.0), z + dz}, {dx != 0.0, dy > 0.0, false}, false}

  defp collision_floor(queries) do
    {:ok,
     Enum.map(queries, fn {{x, y, z}, {dx, dy, dz}, _, _} ->
       next_y = y + dy
       {{x + dx, max(0.0, next_y), z + dz}, {false, next_y < 0.0, false}, false}
     end)}
  end
end
