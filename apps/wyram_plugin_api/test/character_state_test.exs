defmodule Wyram.Character.StateTest do
  use ExUnit.Case, async: true
  alias Wyram.Character.{Definition, Input, State, Step}

  test "only bounded sequenced intent is accepted" do
    assert {:ok, input} =
             Input.decode(%{
               "sequence" => 3,
               "epoch" => 0,
               "forward" => 1,
               "right" => 1,
               "yaw" => 0.0,
               "pitch" => 0.0,
               "jump" => false,
               "running" => true
             })

    assert input.sequence == 3

    packet =
      Map.from_struct(input) |> Map.new(fn {key, value} -> {Atom.to_string(key), value} end)

    assert {:ok, %{rolling: true}} = Input.decode(Map.put(packet, "rolling", true))
    assert {:error, :invalid_input} = Input.decode(Map.put(packet, "rolling", "yes"))
    assert {:error, :invalid_input} = Input.decode(Map.put(packet, "cancel_actions", "yes"))
    assert {:ok, %{crawling: true}} = Input.decode(Map.put(packet, "crawling", true))
    assert {:error, :invalid_input} = Input.decode(Map.put(packet, "crawling", "yes"))
    assert {:ok, %{sneaking: true}} = Input.decode(Map.put(packet, "sneaking", true))
    assert {:error, :invalid_input} = Input.decode(Map.put(packet, "sneaking", "yes"))
    assert {:ok, %{gadget_request: 0}} = Input.decode(Map.delete(packet, "gadget_request"))
    assert {:ok, %{gadget_request: 3}} = Input.decode(Map.put(packet, "gadget_request", 3))
    assert {:error, :invalid_input} = Input.decode(Map.put(packet, "gadget_request", -1))
    assert {:error, :invalid_input} = Input.decode(Map.put(packet, "gadget_request", true))
    assert {:ok, %{gadget: true}} = Input.decode(Map.put(packet, "gadget", true))
    assert {:ok, %{gadget: false}} = Input.decode(Map.delete(packet, "gadget"))
    assert {:error, :invalid_input} = Input.decode(Map.put(packet, "gadget", 1))
    assert Input.decode(%{"sequence" => -1}) == {:error, :invalid_input}

    assert Input.decode(%{
             "sequence" => 3,
             "epoch" => 0,
             "forward" => 10,
             "right" => 0,
             "yaw" => 0.0,
             "pitch" => 0.0,
             "jump" => false,
             "running" => false
           }) == {:error, :invalid_input}
  end

  test "Elixir normalizes diagonal intent and owns the fixed timestep" do
    state = State.new(%{Definition.player() | position: {0.5, 0.0, 0.5}})
    input = Map.merge(Input.idle(), %{forward: 1.0, right: 1.0, running: true})
    next = step(state, input, &free/1)
    {dx, dz} = {elem(next.position, 0) - 0.5, elem(next.position, 2) - 0.5}

    assert_in_delta :math.sqrt(dx * dx + dz * dz),
                    %Wyram.Ability.Walk{}.air_acceleration * 0.02 * 0.02,
                    1.0e-10

    assert next.mode == :run
  end

  test "jump is edge-triggered only while grounded and ceiling hits cancel ascent" do
    state = %{State.new(%{Definition.player() | position: {0.5, 0.0, 0.5}}) | grounded: true}
    input = %{Input.idle() | jump: true}
    jumping = step(state, input, &ground/1)
    assert jumping.transition == :takeoff
    assert elem(jumping.velocity, 1) > 0
    assert elem(jumping.position, 1) > 0
    hit = step(state, input, &roof/1)
    assert elem(hit.velocity, 1) == 0.0
    held = step(%{hit | grounded: true}, input, &free/1)
    assert elem(held.velocity, 1) < 0
  end

  test "unavailable terrain freezes the body and is explicitly reported" do
    state = State.new(%{Definition.player() | position: {0.5, 0.0, 0.5}})
    frozen = step(state, %{Input.idle() | forward: 1.0}, &missing/1)
    assert frozen.position == state.position
    assert frozen.velocity == {0.0, 0.0, 0.0}
    assert frozen.unavailable
  end

  test "releasing controls preserves acknowledgement and look while cancelling actions" do
    input = %{
      Input.idle()
      | sequence: 7,
        epoch: 2,
        gadget_request: 4,
        yaw: 1.0,
        pitch: 0.5,
        forward: 1.0,
        rolling: true,
        running: true
    }

    released = Input.release(input)
    assert released.sequence == 7
    assert released.epoch == 2
    assert released.gadget_request == 4
    assert released.yaw == 1.0
    assert released.pitch == 0.5
    assert released.forward == 0.0
    refute released.rolling
    refute released.running
    assert released.cancel_actions
  end

  defp step(state, input, terrain) do
    {:ok, %{"player" => next}} = Step.advance([{"player", state, input}], terrain)
    next
  end

  defp free(queries), do: answer(queries, fn y, dy -> {y + dy, false} end)
  defp ground(queries), do: answer(queries, fn y, dy -> {max(0.0, y + dy), y + dy < 0.0} end)
  defp roof(queries), do: answer(queries, fn y, dy -> {min(0.1, y + dy), y + dy > 0.1} end)

  defp missing(queries),
    do: {:ok, Enum.map(queries, &{elem(&1, 0), {false, false, false}, true, {nil, nil, nil}})}

  defp answer(queries, vertical) do
    {:ok,
     Enum.map(queries, fn {{x, y, z}, {dx, dy, dz}, _, _} ->
       {y, blocked} = vertical.(y, dy)
       {{x + dx, y, z + dz}, {false, blocked, false}, false, {nil, nil, nil}}
     end)}
  end
end
