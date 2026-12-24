# Writes what the engine reports while a player of a packed plugin moves around real blocks, so that
# the poses can be drawn there. See docs/testing.md.
alias Wyram.Character.{Input, State, Step}
alias Wyram.Capability.Surface
alias Wyram.Engine.{Native, Surfaces}
alias Wyram.Plugin.Providers
[package, destination] = System.argv()
{:ok, files} = :zip.extract(String.to_charlist(package), [:memory])
{_, bytes} = Enum.find(files, fn {name, _} -> name == ~c"catalog.term" end)
[player | _] = :erlang.binary_to_term(bytes).catalog.game.characters

# The look is along -Z, at a wall from z = 0 on.
look = Input.idle()
go = %{look | forward: 1.0}
up = %{go | jump: true}
away = %{look | yaw: :math.pi()}
right = %{look | right: 1.0}
ground = [[-4, -1, -4], [4, 0, 4]]
wall = fn height -> [ground, [[-4, 0, -4], [4, height, 0]]] end
# The first steps end where the character hangs from the edge.
hang = [{%{look | jump: true}, 4}, {look, 36}]

# The name, the blocks as corners of boxes, what comes first, and what is drawn.
moves = [
  {"hang-grab", wall.(2), [{look, 2}], hang},
  {"hang-grab-high", wall.(3), [{look, 2}], [{%{look | jump: true}, 50}]},
  {"hang-right", wall.(2), hang, [{right, 30}]},
  {"hang-left", wall.(2), hang, [{%{look | right: -1.0}, 30}]},
  {"hang-look", wall.(2), hang, [{%{look | yaw: 1.2, pitch: 0.4}, 20}]},
  {"hang-pull-up", wall.(2), hang, [{go, 28}]},
  {"hang-over-2", wall.(2), [{go, 4}], [{%{up | running: true}, 26}]},
  {"hang-over-3", wall.(3), [{go, 4}], [{%{up | running: true}, 34}]},
  {"scramble", wall.(4), [{go, 4}, {up, 6}], [{up, 16}]},
  {"scramble-over", wall.(4), [{go, 4}], [{%{up | running: true}, 38}]},
  {"scramble-hang", wall.(4), [{go, 4}, {up, 20}], [{go, 30}]},
  {"scramble-too-high", wall.(5), [{go, 4}], [{up, 48}]},
  {"hang-leap", wall.(2), hang ++ [{away, 10}], [{%{away | jump: true}, 20}]},
  {"hang-drop", wall.(2), hang, [{%{look | sneaking: true}, 20}]},
  {"bounce-floor", [ground], [{look, 15}], [{look, 60}]},
  {"bounce-wall", wall.(6), [{%{go | running: true}, 13}, {%{up | running: true}, 6}],
   [{%{go | running: true}, 26}]}
]

# Where a move starts, if not at the wall.
starts = %{
  "bounce-floor" => {0.5, 4.0, 2.5},
  "bounce-wall" => {0.5, 0.0, 3.5}
}

# Every block of a bounce is as bouncy as a trampoline.
{:ok, bouncy} = Providers.Surface.lower(%Surface{bounciness: 0.75}, %{})
bouncy = Surfaces.table([%{id: "bouncy", descriptor: bouncy}], %{"bouncy" => 1})

terrain = fn name, boxes ->
  solid? = fn at ->
    Enum.any?(boxes, fn [low, high] ->
      Enum.zip_with([at, low, high], fn [v, a, b] -> v >= a and v < b end) |> Enum.all?()
    end)
  end

  chunks =
    for x <- -1..0, y <- -1..0, z <- -1..0 do
      {{x, y, z},
       for by <- 0..15, bz <- 0..15, bx <- 0..15, into: <<>> do
         id = if solid?.([x * 16 + bx, y * 16 + by, z * 16 + bz]), do: 1, else: 0
         <<id::little-16>>
       end}
    end

  surfaces = if String.starts_with?(name, "bounce"), do: bouncy, else: %{}
  &Native.sweep_bodies(chunks, &1, [], surfaces)
end

steps = fn body, inputs, world ->
  inputs
  |> Enum.flat_map(fn {input, count} -> List.duplicate(input, count) end)
  |> Enum.scan(body, fn input, body ->
    {:ok, %{"player" => next}} = Step.advance([{"player", body, input}], world)
    next
  end)
end

lines =
  Enum.map_join(moves, ",\n", fn {name, boxes, before, shown} ->
    # A run up starts further away.
    from = if String.contains?(name, ["over", "scramble"]), do: 0.9, else: 0.5
    world = terrain.(name, boxes)
    position = Map.get(starts, name, {0.5, 0.0, from})

    start = %{
      State.new(%{player | position: position, pitch: 0.0})
      | grounded: elem(position, 1) == 0
    }

    start = List.last(steps.(start, before, world))

    snapshots =
      for state <- steps.(start, shown, world), do: Map.put(State.snapshot(state), :id, "player")

    Jason.encode!(%{name: name, boxes: boxes, snapshots: snapshots})
  end)

File.write!(destination, "[\n#{lines}\n]\n")
