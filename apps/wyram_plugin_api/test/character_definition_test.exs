defmodule Wyram.Character.DefinitionTest do
  use ExUnit.Case, async: true

  alias Wyram.Ability.{
    Bounce,
    Crawl,
    Fly,
    Hang,
    Hook,
    Jump,
    Land,
    Roll,
    Scramble,
    Slide,
    Sneak,
    Swim,
    Walk,
    WallSlide
  }

  alias Wyram.Character.{Body, Definition, Input, State, Step}

  test "a game that declares no creatures gets the standard one, which can't fly" do
    player = Definition.player()
    assert Definition.validate(player) == :ok

    assert Enum.sort(Enum.map(player.abilities, & &1.__struct__)) ==
             [
               Bounce,
               Crawl,
               Hang,
               Hook,
               Jump,
               Land,
               Roll,
               Scramble,
               Slide,
               Sneak,
               Swim,
               Walk,
               WallSlide
             ]

    assert %Walk{walk_speed: 5.0, run_speed: 9.0} = ability(player, Walk)
    assert %Jump{height: 1.6} = ability(player, Jump)
    assert %Body{gravity: 36.0, max_fall_speed: 40.0} = player.body
  end

  test "unsafe settings of any ability are rejected with its name" do
    for {ability, changes} <- [
          {%Walk{}, walk_speed: [0, -1, nil, "fast", 101, 9.5], run_speed: [0, 101, 4.0]},
          {%Walk{}, ground_acceleration: [0], ground_deceleration: [101]},
          {%Walk{}, run_acceleration: [0], run_deceleration: [0], extra_deceleration: [0]},
          {%Walk{}, turn_acceleration: [0], sharp_turn: [-1, 90]},
          {%Walk{}, air_acceleration: ["fast"], landing_duration: [0.3]},
          {%Hook{}, range: [0, 49, "far"], speed: [0, 401]},
          {%Jump{}, height: [0, -1, nil, "high", 51], hop: [0, 1.1]},
          {%Jump{}, late: [-0.1, 0.6], early: [-0.1, 0.6]},
          {%Land{}, heavy: [0, 40.0, "hard"], hardest: [20.5, 101], early: [-0.1, 0.6]},
          {%Land{}, kept: [-0.1, 1.1, 0.1], kept_least: [-0.1, 0.7], heavy_duration: [0, 4]},
          {%Land{}, duration: [0, 4], rolling_speed: [0]},
          {%Land{}, safe_speed: [-1, 40], lethal_speed: [27, 101], roll_relief: [-1, 101]},
          {%Bounce{}, least: [0, "low"], boost: [-1, 101], highest: [0, 101]},
          {%Bounce{}, late: [-0.1, 0.6], early: [-0.1, 0.6]},
          {%Sneak{}, speed: [0]},
          {%Swim{}, speed: [0, 6.0], fast_speed: [101, 3.0], waterline: [0, 1.1]},
          {%Swim{}, dive_angle: [-1, 91], bob: [-0.1, 0.6]},
          {%Crawl{}, speed: [0]},
          {%Hang{}, reach: [0, 8.1, "high"], arms: [0.4, 2.1], grip: [0.2, 1.6]},
          {%Hang{}, side_speed: [0], pull_speed: [0], over_speed: [0], keep: [-0.1, 1.1]},
          {%Hang{}, catch_speed: [-1], leap_speed: [-1], leap_height: [-1, 9]},
          {%Scramble{}, reach: [0, 8.1, "high"], arms: [0.4, 2.1], speed: [0, 101]},
          {%Scramble{}, duration: [0, 5.1], push: [0, 1001], catch_speed: [-1, 101]},
          {%Slide{}, entry_speed: [0, 2.0], friction: [0], exit_speed: [-1, 6.0]},
          {%WallSlide{}, speed: [0]},
          {%Roll{}, distance: [9], duration: [0.01, 4], cooldown: [0.1]},
          {%Fly{}, speed: [0, 101], run_multiplier: [0.9, 11], acceleration: [0]}
        ],
        {name, values} <- changes,
        value <- values do
      creature = %{Definition.player() | abilities: [Map.put(ability, name, value)]}
      assert {:error, message} = Definition.validate(creature), "#{name} #{inspect(value)}"
      assert message =~ inspect(ability.__struct__)
      assert message =~ to_string(name)
    end
  end

  test "abilities in an order in which they can't work are rejected" do
    whole = [%Fly{} | Definition.player().abilities]
    assert Definition.validate(%{Definition.player() | abilities: whole}) == :ok

    for {earlier, later} <- [
          {Fly, Bounce},
          {Fly, Walk},
          {Bounce, Land},
          {Bounce, Walk},
          {Bounce, Hook},
          {Hook, Jump},
          {Hook, Sneak},
          {Roll, Crawl},
          {Roll, Sneak},
          {Roll, Slide},
          {Hang, Swim},
          {Swim, Jump},
          {Jump, Land},
          {Land, Walk},
          {Crawl, Sneak},
          {Crawl, Walk},
          {Sneak, Walk},
          {Walk, Slide}
        ] do
      wrong = %{Definition.player() | abilities: [struct!(later), struct!(earlier)]}
      assert {:error, message} = Definition.validate(wrong), "#{inspect(later)} first"
      assert message == "#{inspect(earlier)} must be listed before #{inspect(later)}"
      # Either of them alone is fine, and so are both in their order.
      for fine <- [[earlier], [later], [earlier, later]] do
        assert Definition.validate(%{wrong | abilities: Enum.map(fine, &struct!/1)}) == :ok
      end
    end
  end

  test "settings that two abilities have to share are rejected when they differ" do
    for {one, other, name} <- [
          {%Hang{}, %Scramble{reach: 5}, "reach"},
          {%Hang{arms: 1.2}, %Scramble{}, "arms"},
          {%Hook{late: 0.2}, %Jump{}, "late"}
        ] do
      wrong = %{Definition.player() | abilities: [one, other]}
      assert {:error, message} = Definition.validate(wrong)

      for part <- [inspect(one.__struct__), inspect(other.__struct__), "the same #{name}"],
          do: assert(message =~ part)
    end

    # A whole number is as good.
    equal = %{Definition.player() | abilities: [%Hang{reach: 4}, %Scramble{reach: 4.0}]}
    assert Definition.validate(equal) == :ok
  end

  test "the module lists every built-in ability" do
    built_in = Wyram.Ability.built_in()

    assert Enum.all?(
             [Fly | Enum.map(Definition.player().abilities, & &1.__struct__)],
             &(&1 in built_in)
           )

    {:ok, modules} = :application.get_key(:wyram_plugin_api, :modules)
    assert Enum.sort(built_in) == Enum.sort(Enum.filter(modules, &Wyram.Ability.ability?/1))
  end

  test "unsafe bodies are rejected" do
    stand = {1.8, 1.62}

    for {name, value} <- [
          gravity: -1,
          gravity: 101,
          max_speed: 0,
          max_fall_speed: 0,
          max_fall_speed: "fast",
          radius: 0.09,
          radius: 2.1,
          postures: %{stand: {9, 1.62}},
          postures: %{stand: {1.8, 1.8}},
          postures: %{stand: stand, crouch: {0, 0.85}},
          postures: %{stand: stand, crouch: {3, 0.85}},
          postures: %{stand: stand, crouch: {1.0, 1.0}},
          postures: %{stand: stand, prone: {0.09, 0.05}},
          postures: %{stand: stand, crouch: {1.0, 0.85}, prone: {1.1, 0.45}},
          postures: %{stand: stand, prone: {0.6, 0.6}}
        ] do
      creature = %{Definition.player() | body: Map.put(%Body{}, name, value)}
      assert {:error, message} = Definition.validate(creature), "#{name} #{inspect(value)}"
      assert message =~ "Wyram.Character.Body"
      assert message =~ to_string(name)
    end
  end

  test "each creature has its own size in every posture" do
    body = %Body{postures: %{stand: {1.8, 1.62}, crouch: {0.8, 0.65}}}
    creature = State.new(%{Definition.player() | body: body})
    sneak = %{Input.idle() | sneaking: true}

    still = fn queries ->
      {:ok, Enum.map(queries, &{elem(&1, 0), {false, true, false}, false, {nil, nil, nil}})}
    end

    {:ok, %{"player" => crouched}} = Step.advance([{"player", creature, sneak}], still)
    assert crouched.height == 0.8
    assert crouched.eye_height == 0.65
  end

  defp ability(creature, module), do: Enum.find(creature.abilities, &(&1.__struct__ == module))
end
