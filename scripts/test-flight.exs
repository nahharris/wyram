alias Wyram.Ability.Fly
alias Wyram.Character.{Input, State, Step}
alias Wyram.Engine.{Characters, Collision, Native, PluginManager, World}

[%{id: "player"} = dwarf, %{id: "companion"} = companion] = PluginManager.character_definitions()
can_fly = fn creature -> Enum.any?(creature.abilities, &is_struct(&1, Fly)) end
true = can_fly.(dwarf)
false = can_fly.(companion)
radius = dwarf.body.radius
player = Characters.snapshot()
[x, _, z] = player.feet
context = World.generation()

{:ok, heights} =
  Native.surface_heights(context.resource, [
    {floor(x - radius), floor(z - radius)},
    {floor(x + radius), floor(z - radius)},
    {floor(x - radius), floor(z + radius)},
    {floor(x + radius), floor(z + radius)}
  ])

floor_y = Enum.max(heights) * 1.0
body = State.new(%{dwarf | position: {x, floor_y + 4.0, z}})
request = %{Input.idle() | flight_request: 1}

step = fn body, input ->
  {:ok, %{"player" => next}} = Step.advance([{"player", body, input}], &Collision.sweep/1)
  false = next.unavailable
  next
end

hovering = step.(body, request)
true = hovering.mode == :fly
true = hovering.position == body.position
rising = Enum.reduce(1..20, hovering, fn _, b -> step.(b, %{request | jump: true}) end)
true = elem(rising.position, 1) > elem(hovering.position, 1) + 2.0
true = elem(rising.velocity, 1) == 12.0

fast =
  Enum.reduce(1..15, rising, fn _, b ->
    step.(b, %{request | jump: true, running: true})
  end)

true = elem(fast.velocity, 1) == 30.0
cruising = Enum.reduce(1..10, fast, fn _, b -> step.(b, %{request | jump: true}) end)
true = elem(cruising.velocity, 1) == 12.0

landed =
  Enum.reduce_while(1..150, cruising, fn _, b ->
    next = step.(b, %{request | sneaking: true, running: true})
    if next.mode == :walk, do: {:halt, next}, else: {:cont, next}
  end)

true = landed.mode == :walk
true = landed.grounded
true = abs(elem(landed.position, 1) - floor_y) < 0.001
true = step.(landed, request).mode == :walk
again = step.(landed, %{request | flight_request: 2})
true = again.mode == :fly
true = step.(again, %{request | flight_request: 3}).mode == :walk
IO.puts("Packaged player flight, packed collision landing and flight request smoke passed")

# Drop the packaged dwarf onto the same generated ground. Compare the saved
# journey with an uninterrupted one, counting only ticks spent in Survival.
open = fn directory ->
  {:ok, pid} =
    Characters.start_link(
      name: nil,
      tick: false,
      directory: directory,
      definitions: [%{dwarf | position: {x, floor_y, z}}],
      publish: fn _ -> :ok end
    )

  Characters.connect(pid)
  pid
end

advance = fn pid, ticks ->
  for _ <- 1..ticks, do: send(pid, :tick)
  Map.take(Characters.snapshot(pid), [:play_mode, :health, :hunger, :thirst, :breath])
end

fall = fn directory ->
  pid = open.(directory)
  :creative = Characters.snapshot(pid).play_mode
  Characters.play_mode(:survival, pid)
  :ok = Characters.teleport(x, floor_y + 15 + player.eye_height, z, 0.0, 0.0, pid)
  hurt = advance.(pid, 65)
  true = Characters.snapshot(pid).grounded
  true = hurt.health > 0 and hurt.health < 1
  {pid, hurt}
end

{control, injury} = fall.(nil)
expected = advance.(control, 50)
true = expected.health > injury.health
GenServer.stop(control)

directory = Path.join(System.fetch_env!("WYRAM_DATA_DIR"), "journey")

packet = fn pid ->
  player = Characters.snapshot(pid) |> Map.put(:id, "player")
  %{type: "character_states", characters: [player]}
end

{pid, ^injury} = fall.(directory)
hurt_packet = packet.(pid)
Characters.play_mode(:creative, pid)
frozen = %{injury | play_mode: :creative}
^frozen = advance.(pid, 300)
frozen_packet = packet.(pid)
GenServer.stop(pid)
resumed = open.(directory)
^frozen = advance.(resumed, 50)
reopened_packet = packet.(resumed)
Characters.play_mode(:survival, resumed)
^expected = advance.(resumed, 50)
journey = [hurt_packet, frozen_packet, reopened_packet, packet.(resumed)]
File.write!(Path.join(directory, "snapshots.json"), Jason.encode!(journey))
# The last settled look faces water. Turn to a Hookberry and back before
# the next movement tick. Only the clicked need may change each time.
blocks = PluginManager.blocks()
water = Map.fetch!(blocks, "wyram:water")
berry = Map.fetch!(blocks, "wyram:hookberry")
:ok = Characters.teleport(9050.5, 210.5, 9050.5, 0.0, 0.0, resumed)
{:ok, _} = World.set_block(9051, 210, 9050, berry)
{:ok, _} = World.set_block(9050, 210, 9049, water)
epoch = Characters.snapshot(resumed).epoch
Characters.use_hand(epoch, nil, {:math.pi() / 2, 0.0}, resumed)
eaten = Characters.snapshot(resumed)
true = eaten.hunger == 1.0 and eaten.thirst == expected.thirst
0 = World.get_block(9051, 210, 9050)
Characters.use_hand(epoch, nil, {0.0, 0.0}, resumed)
true = Characters.snapshot(resumed).thirst == 1.0
^water = World.get_block(9050, 210, 9049)
{:ok, _} = World.set_block(9050, 210, 9049, 0)
GenServer.stop(resumed)
IO.puts("Packaged dwarf survived a fall, Creative and reload with the same active-time vitals")
