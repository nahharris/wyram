# Writes what the engine reports while a player attacks with every weapon and goes from each movement to
# each other one meanwhile, one attack per line. The client checks its animations with it. See docs/testing.md.
alias Wyram.Character.{Input, State, Step, Weapon}
alias Wyram.Engine.{BlockRegistry, Collision}
[package, folder] = System.argv()
{:ok, files} = :zip.extract(String.to_charlist(package), [:memory])
{_, bytes} = Enum.find(files, fn {name, _} -> name == ~c"catalog.term" end)
%{game: %{characters: [player | _]}, content: content} = :erlang.binary_to_term(bytes).catalog
weapons = for %{kind: :weapon, id: "wyram:" <> name, data: data} <- content, do: {name, data}

gadget = fn id -> Enum.find_value(content, &(&1.kind == :gadget and &1.id == id and &1.data)) end
hook_gadget = gadget.("wyram:grappling_hook")
# The biggest shield, with every weapon that leaves an arm for it.
shield = gadget.("wyram:tower_shield")

descriptor = fn shape ->
  %{
    geometry: %{primitive: :cube},
    collision: %{primitive: shape},
    material: %{color: {1, 2, 3}, mode: :opaque}
  }
end

liquid = %{flow_ms: 200, max_level: 1, thickness: 1.0, buoyancy: 1.0}

registry =
  BlockRegistry.expand([
    %{id: "stone", descriptor: descriptor.(:cube)},
    %{id: "water", descriptor: Map.put(descriptor.(:none), :liquid, liquid)}
  ])

handles = registry |> Enum.map(& &1.id) |> Enum.with_index(1) |> Map.new()
tables = BlockRegistry.tables(registry, handles)

terrain = fn block ->
  chunks =
    for x <- -3..2, y <- -1..0, z <- -4..3 do
      {{x, y, z},
       for by <- 0..15, bz <- 0..15, bx <- 0..15, into: <<>> do
         name = block.(x * 16 + bx, y * 16 + by, z * 16 + bz)
         <<if(name, do: handles[name], else: 0)::little-16>>
       end}
    end

  &Collision.sweep(chunks, &1, tables)
end

plain = terrain.(fn _, y, _ -> if y < 0, do: "stone" end)
beam = terrain.(fn x, y, z -> if y == 9 and x in -1..1 and z in -2..0, do: "stone" end)
sea = terrain.(fn _, y, _ -> if y < 12, do: "water" end)

look = Input.idle()
go = %{look | forward: 1.0}
run = %{go | running: true}
hook = %{look | gadget_1_request: 1, pitch: 0.78}
still = fn input -> fn _ -> input end end

# What is held in each step since a movement began.
movements = %{
  "stand" => still.(look),
  "walk" => still.(go),
  "run" => still.(run),
  "back" => still.(%{look | forward: -1.0}),
  "aside" => still.(%{look | right: 1.0, running: true}),
  "sneak" => still.(%{go | sneaking: true}),
  "crawl" => still.(%{go | crawling: true}),
  "jump" => still.(%{run | jump: true}),
  "slide" => still.(%{run | sneaking: true}),
  "roll" => fn at -> %{go | rolling: rem(at, 45) < 2} end,
  "rope" => still.(%{hook | forward: 1.0, pitch: 0.1}),
  "leap" => still.(%{go | jump: true}),
  "float" => still.(look),
  "swim" => still.(run),
  "dive" => still.(%{run | pitch: -0.8})
}

on_foot = ~w(stand walk run back aside sneak crawl jump slide roll)
in_water = ~w(float swim dive)

# The keys of an attack in steps, and in which step the movement changes.
left = &Map.put(&1, :punching, true)
right = &Map.put(&1, :kicking, true)

attacks = %{
  "tap" => {[{2, left}, {4, & &1}], [{45, & &1}]},
  "tap, later" => {[{2, left}, {12, & &1}], [{45, & &1}]},
  "two taps" => {[{2, left}, {28, & &1}, {2, left}, {3, & &1}], [{45, & &1}]},
  "quick" => {[{2, right}, {3, & &1}], [{45, & &1}]},
  "charge" => {[{8, right}], [{45, right}, {40, & &1}]},
  "long charge" => {[{55, right}], [{12, right}, {40, & &1}]},
  "load" => {[{82, right}, {4, & &1}], [{12, & &1}, {2, left}, {40, & &1}]}
}

block = &Map.put(&1, :gadget_2, true)

blocks = %{
  "block" => {[{25, block}], [{40, block}, {25, & &1}]},
  "short block" => {[{8, block}], [{4, block}, {25, & &1}]},
  "block, then tap" => {[{30, block}, {2, left}], [{45, & &1}]},
  "tap, then block" => {[{2, left}, {12, block}], [{45, block}, {10, & &1}]},
  "charge, then block" => {[{45, right}, {6, block}], [{60, block}, {10, & &1}]}
}

places = [
  {plain, {0.5, 0.0, 40.5}, 40,
   for(from <- on_foot, to <- on_foot, do: {from, to, 0.0}) ++
     for(on <- on_foot, pitch <- [-1.0, 1.0], do: {on, on, pitch})},
  {beam, {0.5, 2.0, 6.5}, 26, [{"rope", "rope", 0.0}, {"rope", "leap", 0.0}]},
  {sea, {0.5, 6.0, 30.5}, 30, for(from <- in_water, to <- in_water, do: {from, to, 0.0})}
]

kept = ~w(model weapon worn mode posture grounded transition x y z feet velocity radius height
  standing_height eye_height yaw pitch sequence epoch unavailable action pose facing shown)a

File.mkdir_p!(folder)

armed = [{"bare_hands", nil} | weapons]

shielded =
  for {name, weapon} <- armed,
      weapon == nil or not Weapon.both_hands?(weapon),
      do: {"shield_and_" <> name, weapon}

(armed ++ shielded)
|> Task.async_stream(
  fn {name, weapon} ->
    shield = if String.starts_with?(name, "shield"), do: shield
    some = Map.take(attacks, ["tap", "two taps", "charge"])
    attacks = if shield, do: Map.merge(some, blocks), else: attacks

    lines =
      for {world, position, lead, pairs} <- places,
          {from, to, pitch} <- pairs,
          {attack, {first, second}} <- attacks do
        start = %{
          State.new(%{player | position: position, pitch: 0.0})
          | grounded: world == plain
        }

        start = State.wear(start, [hook_gadget, shield, nil])
        start = if weapon, do: State.hold(start, weapon), else: start
        # The presses of a key count from the first step after a gadget was put on.
        before = if from == "rope", do: [look | List.duplicate(hook, 16)], else: []
        spread = &Enum.flat_map(&1, fn {count, keys} -> List.duplicate(keys, count) end)
        [first, second] = Enum.map([[{lead, & &1} | first], second], spread)

        play = fn keys, name ->
          for {press, at} <- Enum.with_index(keys) do
            input = press.(movements[name].(at))
            if pitch == 0.0, do: input, else: %{input | pitch: pitch}
          end
        end

        {snapshots, _} =
          Enum.map_reduce(before ++ play.(first, from) ++ play.(second, to), start, fn input,
                                                                                       body ->
            {:ok, %{"player" => next}} = Step.advance([{"player", body, input}], world)
            {next |> State.snapshot() |> Map.take(kept) |> Map.put(:id, "player"), next}
          end)

        looking =
          if pitch == 0.0, do: "", else: ", looking #{if pitch > 0, do: "up", else: "down"}"

        name = "#{attack}, #{from} to #{to}#{looking}"

        [
          Jason.encode!(%{
            name: name,
            snapshots: Enum.drop(snapshots, length(before) + lead - 5)
          }),
          ?\n
        ]
      end

    File.write!(Path.join(folder, name <> ".jsonl"), lines)
  end,
  timeout: :infinity
)
|> Stream.run()
