# Writes what the engine reports while a player of a packed plugin moves around real blocks, so that
# the poses can be drawn there. See docs/testing.md.
alias Wyram.Character.{Input, State, Step}
alias Wyram.Capability.Surface
alias Wyram.Entities
alias Wyram.Engine.{BlockRegistry, Collision, Surfaces}
alias Wyram.Plugin.Providers
[package, destination] = System.argv()
{:ok, files} = :zip.extract(String.to_charlist(package), [:memory])
{_, bytes} = Enum.find(files, fn {name, _} -> name == ~c"catalog.term" end)
%{game: %{characters: [player | _]}, content: content} = :erlang.binary_to_term(bytes).catalog
weapon = fn id -> Enum.find_value(content, &(&1.kind == :weapon and &1.id == id and &1.data)) end

gadget = fn id -> Enum.find_value(content, &(&1.kind == :gadget and &1.id == id and &1.data)) end
hook_gadget = gadget.("wyram:grappling_hook")

shields = %{
  "buckler" => gadget.("wyram:buckler"),
  "round" => gadget.("wyram:round_shield"),
  "tower" => gadget.("wyram:tower_shield")
}

for name <- ["archer", "sparrer"],
    do: Code.require_file("../test/fixtures/plugins/test_playground/lib/#{name}.ex", __DIR__)

weapons = %{
  "sword" => weapon.("wyram:short_sword"),
  "spear" => weapon.("wyram:spear"),
  "hammer" => weapon.("wyram:battle_hammer"),
  "knife" => weapon.("wyram:throwing_knife"),
  "bow" => weapon.("wyram:bow"),
  "crossbow" => weapon.("wyram:crossbow"),
  "rapier" => weapon.("wyram:rapier"),
  "greatsword" => weapon.("wyram:greatsword"),
  "axe" => weapon.("wyram:axe"),
  "twin" => weapon.("wyram:twin_axe"),
  "club" => weapon.("wyram:club"),
  "staff" => weapon.("wyram:staff")
}

# Block 1 is stone, and block 2 is water as deep as a whole block.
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

# The look is along -Z, at a wall from z = 0 on.
look = Input.idle()
go = %{look | forward: 1.0}
up = %{go | jump: true}
away = %{look | yaw: :math.pi()}
right = %{look | right: 1.0}
ground = [[-16, -1, -16], [16, 0, 16]]
run = %{go | running: true}
strafe = %{right | running: true}
slide = %{run | sneaking: true}
slash = %{look | punching: true}
charge = %{look | kicking: true}
wall = fn height -> [ground, [[-4, 0, -4], [4, height, 0]]] end
# The first steps end where the character hangs from the edge.
hang = [{%{look | jump: true}, 4}, {look, 36}]

# Water of six blocks, a platform on the near side and a bank on the far side.
pool = [[-3, -6, -9], [3, 0, 0]]
shore = [[[-4, -7, -12], [4, -6, 4]], [[-4, -6, 0], [4, 0, 4]], [[-4, -6, -12], [4, 0, -9]]]
platform = [[-4, 0, 0], [4, 6, 4]]
bank = fn height -> shore ++ [[[-4, 0, -12], [4, height, -9]]] end
dash = %{go | running: true}
dive = %{dash | pitch: -1.1}
leap = %{dash | jump: true, pitch: 0.9}
afloat = [{look, 60}]

# A beam to hook on to, over nothing.
beam = [[[-1, 9, -2], [2, 10, 1]]]
hook = %{look | gadget_1_request: 1, pitch: 0.78}
swing = %{hook | forward: 1.0, pitch: 0.1}
pull = %{hook | gadget_1_request: 2, gadget_1: true}

# The hook is in the first slot and a shield in the second one.
block = %{look | gadget_2: true}
bash = %{block | punching: true}
crawl = %{go | crawling: true}

# The name, the blocks as corners of boxes, what comes first, and what is drawn. A move in water also
# says where that is, and where it starts.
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
  {"water-dive", [platform | shore], [{dive, 10}], [{dive, 40}], {pool, {0.5, 6.0, 0.9}}},
  {"water-drop", [platform | shore], [{go, 20}], [{go, 4}, {look, 50}], {pool, {0.5, 6.0, 0.9}}},
  {"water-leap", shore, [{look, 5}], [{leap, 30}, {dash, 20}], {pool, {0.5, -5.0, -1.0}}},
  {"water-leap-dive", shore, [{look, 5}], [{leap, 29}, {dive, 28}], {pool, {0.5, -5.0, -1.0}}},
  {"water-out-0", shore, afloat ++ [{go, 18}], [{go, 32}], {pool, {0.5, -1.0, -7.0}}},
  {"water-out-1", bank.(1), afloat ++ [{go, 18}], [{go, 36}], {pool, {0.5, -1.0, -7.0}}},
  {"water-out-3", bank.(3), afloat ++ [{up, 18}], [{up, 50}], {pool, {0.5, -1.0, -7.0}}},
  {"bounce-floor", [ground], [{look, 15}], [{look, 60}]},
  {"bounce-wall", wall.(6), [{%{go | running: true}, 13}, {%{up | running: true}, 6}],
   [{%{go | running: true}, 26}]},
  {"swing", beam, [{hook, 16}], [{swing, 90}]},
  {"swing-aside", beam, [{%{hook | yaw: 0.6}, 16}], [{%{swing | yaw: 0.6, right: 1.0}, 110}]},
  {"swing-kick", beam, [{hook, 16}, {swing, 46}],
   [{%{swing | jump: true}, 4}, {%{swing | jump: false}, 24}]},
  {"reel", beam, [{hook, 16}], [{pull, 70}]},
  {"reel-cliff", wall.(12), [{%{hook | pitch: 1.05}, 16}],
   [{%{pull | pitch: 1.05, forward: 1.0}, 85}]},
  {"side-start", [ground], [{look, 2}], [{right, 16}]},
  {"side-turn", [ground], [{right, 20}], [{%{right | right: -1.0}, 20}]},
  {"side-run-stop", [ground], [{strafe, 30}], [{look, 20}]},
  {"run-turn", [ground], [{run, 30}], [{strafe, 24}]},
  {"run-jump", [ground], [{run, 30}], [{%{run | jump: true}, 12}, {run, 34}]},
  {"hop", [ground], [{look, 2}], [{%{look | jump: true}, 3}, {look, 32}]},
  {"run-slide", [ground], [{run, 45}], [{%{run | sneaking: true}, 40}]},
  {"run-roll", [ground], [{run, 30}], [{%{run | rolling: true}, 26}]},
  {"sneak-crawl", [ground], [{%{go | sneaking: true}, 20}], [{%{go | crawling: true}, 24}]},
  {"wall-slide", wall.(6), [{%{go | jump: true}, 28}], [{%{go | sneaking: true}, 24}]},
  {"wall-slide-side", wall.(6), [{%{right | yaw: -1.57, jump: true}, 28}],
   [{%{right | yaw: -1.57, sneaking: true}, 24}]},
  {"heavy-landing", [ground], [{go, 36}], [{go, 14}, {look, 26}]},
  {"rolling-landing", [ground], [{go, 36}], [{go, 5}, {%{go | rolling: true}, 40}]},
  {"sword-walk", [ground], [{go, 40}], [{go, 28}]},
  {"sword-slash", [ground], [{look, 40}], [{slash, 2}, {look, 19}]},
  {"sword-slash-back", [ground], [{look, 40}, {slash, 2}, {look, 26}], [{slash, 2}, {look, 19}]},
  {"sword-big-slash", [ground], [{look, 40}], [{charge, 24}, {look, 25}]},
  {"sword-run-slash", [ground], [{run, 40}], [{%{run | punching: true}, 2}, {run, 22}]},
  {"sword-run-cut", [ground], [{run, 30}], [{%{run | kicking: true}, 16}, {run, 34}]},
  {"sword-air-slash", [ground], [{look, 40}, {%{look | jump: true}, 8}],
   [{slash, 2}, {look, 22}]},
  {"sword-air-stab", [ground], [{look, 4}], [{charge, 16}, {look, 40}]},
  {"sword-slide-cut", [ground], [{run, 45}, {slide, 6}],
   [{%{slide | punching: true}, 2}, {slide, 24}]},
  {"sword-slide-slash", [ground], [{run, 45}, {slide, 4}],
   [{%{slide | kicking: true}, 14}, {slide, 24}]},
  {"sword-roll-stab", [ground], [{go, 40}, {%{go | rolling: true}, 26}, {look, 6}],
   [{slash, 2}, {look, 24}]},
  {"sword-roll-cut", [ground], [{go, 40}, {%{go | rolling: true}, 26}, {look, 2}],
   [{charge, 16}, {look, 34}]},
  {"sword-rope-slash", beam, [{hook, 16}, {swing, 40}],
   [{%{swing | punching: true}, 2}, {swing, 22}]},
  {"sword-rope-cut", beam, [{hook, 16}, {swing, 30}],
   [{%{swing | kicking: true}, 16}, {swing, 34}]},
  {"spear-walk", [ground], [{go, 40}], [{go, 28}]},
  {"spear-thrust", [ground], [{look, 40}], [{slash, 2}, {look, 19}]},
  {"spear-thrust-back", [ground], [{look, 40}, {slash, 2}, {look, 26}], [{slash, 2}, {look, 19}]},
  {"spear-stab", [ground], [{look, 40}], [{charge, 42}, {look, 34}]},
  {"spear-run-thrust", [ground], [{run, 40}], [{%{run | punching: true}, 2}, {run, 22}]},
  {"spear-run-stab", [ground], [{run, 20}], [{%{run | kicking: true}, 42}, {run, 34}]},
  {"spear-air-thrust", [ground], [{look, 40}, {%{look | jump: true}, 8}],
   [{slash, 2}, {look, 22}]},
  {"spear-air-plunge", [ground], [{look, 4}], [{charge, 16}, {look, 40}]},
  {"spear-slide-thrust", [ground], [{run, 45}, {slide, 6}],
   [{%{slide | punching: true}, 2}, {slide, 24}]},
  {"spear-slide-stab", [ground], [{run, 45}, {slide, 4}],
   [{%{slide | kicking: true}, 14}, {slide, 24}]},
  {"spear-roll-jab", [ground], [{go, 40}, {%{go | rolling: true}, 26}, {look, 6}],
   [{slash, 2}, {look, 24}]},
  {"spear-roll-vault", [ground], [{go, 40}, {%{go | rolling: true}, 26}, {look, 2}],
   [{charge, 36}, {look, 34}]},
  {"spear-rope-thrust", beam, [{hook, 16}, {swing, 40}],
   [{%{swing | punching: true}, 2}, {swing, 22}]},
  {"spear-rope-plunge", beam, [{hook, 16}, {swing, 30}],
   [{%{swing | kicking: true}, 16}, {swing, 34}]},
  {"hammer-walk", [ground], [{go, 40}], [{go, 28}]},
  {"hammer-swing", [ground], [{look, 40}], [{slash, 2}, {look, 45}]},
  {"hammer-swing-back", [ground], [{look, 40}, {slash, 2}, {look, 57}], [{slash, 2}, {look, 45}]},
  {"hammer-smash", [ground], [{look, 40}], [{charge, 52}, {look, 50}]},
  {"hammer-run-swing", [ground], [{run, 40}], [{%{run | punching: true}, 2}, {run, 44}]},
  {"hammer-run-ram", [ground], [{run, 20}], [{%{run | kicking: true}, 34}, {run, 40}]},
  # The charge is kept while a run begins, and only letting go strikes.
  {"hammer-charge-run", [ground], [{look, 30}, {charge, 60}],
   [{%{run | kicking: true}, 60}, {run, 30}]},
  {"sword-charge-run", [ground], [{look, 30}, {charge, 60}],
   [{%{run | kicking: true}, 60}, {run, 30}]},
  {"spear-charge-run", [ground], [{look, 30}, {charge, 60}],
   [{%{run | kicking: true}, 60}, {run, 30}]},
  {"hammer-air-chop", [ground], [{look, 40}, {%{look | jump: true}, 8}],
   [{slash, 2}, {look, 40}]},
  {"hammer-air-smash", [ground], [{look, 4}], [{charge, 16}, {look, 40}]},
  {"hammer-slide-sweep", [ground], [{run, 45}, {slide, 6}],
   [{%{slide | punching: true}, 2}, {slide, 40}]},
  {"hammer-slide-upswing", [ground], [{run, 45}, {slide, 4}],
   [{%{slide | kicking: true}, 14}, {slide, 40}]},
  {"hammer-roll-jab", [ground], [{go, 40}, {%{go | rolling: true}, 26}, {look, 6}],
   [{slash, 2}, {look, 34}]},
  {"hammer-roll-rise", [ground], [{go, 40}, {%{go | rolling: true}, 26}, {look, 2}],
   [{charge, 30}, {look, 44}]},
  {"hammer-rope-swing", beam, [{hook, 16}, {swing, 40}],
   [{%{swing | punching: true}, 2}, {swing, 42}]},
  {"hammer-rope-smash", beam, [{hook, 16}, {swing, 30}],
   [{%{swing | kicking: true}, 16}, {swing, 42}]},
  {"knife-walk", [ground], [{go, 40}], [{go, 28}]},
  {"knife-stab", [ground], [{look, 40}], [{slash, 2}, {look, 19}]},
  {"knife-stab-back", [ground], [{look, 40}, {slash, 2}, {look, 26}], [{slash, 2}, {look, 19}]},
  {"knife-throw", [ground], [{look, 40}], [{charge, 30}, {look, 32}]},
  {"knife-run-stab", [ground], [{run, 40}], [{%{run | punching: true}, 2}, {run, 22}]},
  {"knife-run-throw", [ground], [{run, 30}], [{%{run | kicking: true}, 3}, {run, 32}]},
  # Whoever aims slows down.
  {"knife-charge-run", [ground], [{run, 30}], [{%{run | kicking: true}, 50}, {run, 32}]},
  {"knife-air-stab", [ground], [{look, 40}, {%{look | jump: true}, 8}], [{slash, 2}, {look, 22}]},
  {"knife-air-throw", [ground], [{look, 28}], [{charge, 14}, {look, 28}]},
  {"knife-slide-stab", [ground], [{run, 45}, {slide, 6}],
   [{%{slide | punching: true}, 2}, {slide, 24}]},
  {"knife-slide-throw", [ground], [{run, 45}, {slide, 4}],
   [{%{slide | kicking: true}, 16}, {slide, 26}]},
  {"knife-roll-stab", [ground], [{go, 40}, {%{go | rolling: true}, 26}, {look, 6}],
   [{slash, 2}, {look, 24}]},
  {"knife-roll-throw", [ground], [{go, 40}, {%{go | rolling: true}, 26}, {look, 2}],
   [{charge, 24}, {look, 32}]},
  {"knife-rope-stab", beam, [{hook, 16}, {swing, 40}],
   [{%{swing | punching: true}, 2}, {swing, 22}]},
  {"knife-rope-throw", beam, [{hook, 16}, {swing, 26}],
   [{%{swing | kicking: true}, 22}, {swing, 32}]},
  {"bow-walk", [ground], [{go, 40}], [{go, 28}]},
  {"bow-shot", [ground], [{look, 40}], [{charge, 58}, {look, 34}]},
  {"bow-blow", [ground], [{look, 40}], [{slash, 2}, {look, 30}]},
  {"bow-run-shot", [ground], [{run, 30}], [{%{run | kicking: true}, 3}, {run, 32}]},
  {"bow-charge-run", [ground], [{run, 30}], [{%{run | kicking: true}, 70}, {run, 32}]},
  {"bow-run-blow", [ground], [{run, 30}], [{%{run | punching: true}, 2}, {run, 28}]},
  {"bow-air-shot", [ground], [{look, 28}], [{charge, 14}, {look, 28}]},
  {"bow-air-blow", [ground], [{look, 40}, {%{look | jump: true}, 8}], [{slash, 2}, {look, 28}]},
  {"bow-slide-shot", [ground], [{run, 45}, {slide, 4}],
   [{%{slide | kicking: true}, 18}, {slide, 26}]},
  {"bow-slide-blow", [ground], [{run, 45}, {slide, 6}],
   [{%{slide | punching: true}, 2}, {slide, 26}]},
  {"bow-roll-shot", [ground], [{go, 40}, {%{go | rolling: true}, 26}, {look, 2}],
   [{charge, 36}, {look, 32}]},
  {"bow-roll-blow", [ground], [{go, 40}, {%{go | rolling: true}, 26}, {look, 6}],
   [{slash, 2}, {look, 28}]},
  {"bow-rope-shot", beam, [{hook, 16}, {swing, 12}],
   [{%{swing | kicking: true}, 40}, {swing, 32}]},
  {"bow-rope-blow", beam, [{hook, 16}, {swing, 30}],
   [{%{swing | punching: true}, 2}, {swing, 28}]},
  {"crossbow-walk", [ground], [{go, 40}], [{go, 28}]},
  {"crossbow-aim-walk", [ground], [{charge, 100}], [{look, 16}, {run, 60}]},
  {"crossbow-blow", [ground], [{look, 40}], [{slash, 2}, {look, 26}]},
  {"crossbow-blow-back", [ground], [{look, 40}, {slash, 2}, {look, 32}],
   [{slash, 2}, {look, 28}]},
  {"crossbow-run-blow", [ground], [{run, 34}], [{%{run | punching: true}, 2}, {run, 26}]},
  {"crossbow-air-blow", [ground], [{look, 40}, {%{look | jump: true}, 8}],
   [{slash, 2}, {look, 28}]},
  {"crossbow-slide-blow", [ground], [{run, 45}, {slide, 6}],
   [{%{slide | punching: true}, 2}, {slide, 26}]},
  {"crossbow-roll-blow", [ground], [{go, 40}, {%{go | rolling: true}, 26}, {look, 6}],
   [{slash, 2}, {look, 28}]},
  {"crossbow-rope-blow", beam, [{hook, 16}, {swing, 40}],
   [{%{swing | punching: true}, 2}, {swing, 26}]},
  {"crossbow-load", [ground], [{look, 30}], [{charge, 78}, {look, 10}]},
  {"crossbow-shot", [ground], [{charge, 110}], [{slash, 2}, {look, 32}]},
  {"crossbow-run-load", [ground], [{run, 30}], [{%{run | kicking: true}, 78}, {run, 24}]},
  {"crossbow-run-shot", [ground], [{charge, 100}], [{%{run | punching: true}, 2}, {run, 28}]},
  {"crossbow-air-load", [ground], [{look, 1}], [{charge, 78}, {look, 8}]},
  {"crossbow-air-shot", [ground], [{charge, 100}],
   [{%{look | jump: true}, 10}, {slash, 2}, {look, 30}]},
  {"crossbow-slide-load", [ground], [{run, 45}, {slide, 4}],
   [{%{slide | kicking: true}, 34}, {slide, 10}]},
  {"crossbow-slide-shot", [ground], [{charge, 100}],
   [{slide, 14}, {%{slide | punching: true}, 2}, {slide, 26}]},
  {"crossbow-roll-load", [ground], [{go, 40}, {%{go | rolling: true}, 26}, {look, 2}],
   [{charge, 78}, {look, 8}]},
  {"crossbow-roll-shot", [ground], [{charge, 100}, {go, 40}, {%{go | rolling: true}, 26}],
   [{look, 24}, {slash, 2}, {look, 30}]},
  {"crossbow-rope-load", beam, [{hook, 16}, {swing, 8}],
   [{%{swing | kicking: true}, 78}, {swing, 8}]},
  {"crossbow-rope-shot", beam, [{hook, 16}, {%{swing | kicking: true}, 80}],
   [{swing, 20}, {%{swing | punching: true}, 2}, {swing, 30}]},
  {"round-walk", [ground], [{go, 40}], [{go, 28}]},
  {"round-block", [ground], [{look, 30}], [{block, 40}, {look, 20}]},
  {"round-block-walk", [ground], [{go, 30}], [{%{go | gadget_2: true}, 60}, {go, 20}]},
  {"round-block-run", [ground], [{run, 40}], [{%{run | gadget_2: true}, 34}, {run, 30}]},
  {"round-block-air", [ground], [{look, 24}], [{block, 34}, {look, 10}]},
  {"round-block-slide", [ground], [{run, 45}, {slide, 3}],
   [{%{slide | gadget_2: true}, 24}, {slide, 16}]},
  {"round-block-rope", beam, [{hook, 16}, {swing, 20}],
   [{%{swing | gadget_2: true}, 50}, {swing, 20}]},
  {"rapier-walk", [ground], [{go, 40}], [{go, 28}]},
  {"rapier-thrust", [ground], [{look, 40}], [{slash, 2}, {look, 20}]},
  {"rapier-thrust-back", [ground], [{look, 40}, {slash, 2}, {look, 26}],
   [{slash, 2}, {look, 20}]},
  {"rapier-lunge", [ground], [{look, 40}], [{charge, 42}, {look, 36}]},
  {"rapier-run-thrust", [ground], [{run, 40}], [{%{run | punching: true}, 2}, {run, 22}]},
  {"rapier-run-lunge", [ground], [{run, 20}], [{%{run | kicking: true}, 42}, {run, 34}]},
  {"rapier-air-thrust", [ground], [{look, 40}, {%{look | jump: true}, 8}],
   [{slash, 2}, {look, 22}]},
  {"rapier-air-dive", [ground], [{look, 4}], [{charge, 16}, {look, 40}]},
  {"rapier-slide-thrust", [ground], [{run, 45}, {slide, 6}],
   [{%{slide | punching: true}, 2}, {slide, 24}]},
  {"rapier-slide-rise", [ground], [{run, 45}, {slide, 4}],
   [{%{slide | kicking: true}, 14}, {slide, 24}]},
  {"rapier-roll-thrust", [ground], [{go, 40}, {%{go | rolling: true}, 26}, {look, 6}],
   [{slash, 2}, {look, 24}]},
  {"rapier-roll-lunge", [ground], [{go, 40}, {%{go | rolling: true}, 26}, {look, 2}],
   [{charge, 36}, {look, 36}]},
  {"rapier-rope-thrust", beam, [{hook, 16}, {swing, 40}],
   [{%{swing | punching: true}, 2}, {swing, 22}]},
  {"rapier-rope-lunge", beam, [{hook, 16}, {swing, 30}],
   [{%{swing | kicking: true}, 16}, {swing, 34}]},
  {"rapier-crawl-light", [ground], [{crawl, 40}], [{%{crawl | punching: true}, 2}, {crawl, 26}]},
  {"rapier-crawl-heavy", [ground], [{crawl, 40}], [{%{crawl | kicking: true}, 44}, {crawl, 32}]},
  {"greatsword-walk", [ground], [{go, 40}], [{go, 28}]},
  {"greatsword-light", [ground], [{look, 40}], [{slash, 2}, {look, 40}]},
  {"greatsword-light-back", [ground], [{look, 40}, {slash, 2}, {look, 52}],
   [{slash, 2}, {look, 40}]},
  {"greatsword-heavy", [ground], [{look, 40}], [{charge, 54}, {look, 48}]},
  {"greatsword-run-light", [ground], [{run, 40}], [{%{run | punching: true}, 2}, {run, 40}]},
  {"greatsword-run-heavy", [ground], [{run, 20}], [{%{run | kicking: true}, 46}, {run, 48}]},
  {"greatsword-air-light", [ground], [{look, 40}, {%{look | jump: true}, 8}],
   [{slash, 2}, {look, 40}]},
  {"greatsword-air-heavy", [ground], [{look, 4}], [{charge, 16}, {look, 40}]},
  {"greatsword-slide-light", [ground], [{run, 45}, {slide, 6}],
   [{%{slide | punching: true}, 2}, {slide, 40}]},
  {"greatsword-slide-heavy", [ground], [{run, 45}, {slide, 4}],
   [{%{slide | kicking: true}, 14}, {slide, 44}]},
  {"greatsword-roll-light", [ground], [{go, 40}, {%{go | rolling: true}, 26}, {look, 6}],
   [{slash, 2}, {look, 40}]},
  {"greatsword-roll-heavy", [ground], [{go, 40}, {%{go | rolling: true}, 26}, {look, 2}],
   [{charge, 32}, {look, 48}]},
  {"greatsword-rope-light", beam, [{hook, 16}, {swing, 40}],
   [{%{swing | punching: true}, 2}, {swing, 40}]},
  {"greatsword-rope-heavy", beam, [{hook, 16}, {swing, 30}],
   [{%{swing | kicking: true}, 16}, {swing, 48}]},
  {"greatsword-crawl-light", [ground], [{crawl, 40}],
   [{%{crawl | punching: true}, 2}, {crawl, 40}]},
  {"greatsword-crawl-heavy", [ground], [{crawl, 40}],
   [{%{crawl | kicking: true}, 56}, {crawl, 48}]},
  {"axe-walk", [ground], [{go, 40}], [{go, 28}]},
  {"axe-light", [ground], [{look, 40}], [{slash, 2}, {look, 24}]},
  {"axe-light-back", [ground], [{look, 40}, {slash, 2}, {look, 36}], [{slash, 2}, {look, 24}]},
  {"axe-heavy", [ground], [{look, 40}], [{charge, 44}, {look, 34}]},
  {"axe-run-light", [ground], [{run, 40}], [{%{run | punching: true}, 2}, {run, 24}]},
  {"axe-run-heavy", [ground], [{run, 20}], [{%{run | kicking: true}, 36}, {run, 34}]},
  {"axe-air-light", [ground], [{look, 40}, {%{look | jump: true}, 8}], [{slash, 2}, {look, 24}]},
  {"axe-air-heavy", [ground], [{look, 4}], [{charge, 16}, {look, 40}]},
  {"axe-slide-light", [ground], [{run, 45}, {slide, 6}],
   [{%{slide | punching: true}, 2}, {slide, 24}]},
  {"axe-slide-heavy", [ground], [{run, 45}, {slide, 4}],
   [{%{slide | kicking: true}, 14}, {slide, 28}]},
  {"axe-roll-light", [ground], [{go, 40}, {%{go | rolling: true}, 26}, {look, 6}],
   [{slash, 2}, {look, 24}]},
  {"axe-roll-heavy", [ground], [{go, 40}, {%{go | rolling: true}, 26}, {look, 2}],
   [{charge, 32}, {look, 34}]},
  {"axe-rope-light", beam, [{hook, 16}, {swing, 40}],
   [{%{swing | punching: true}, 2}, {swing, 24}]},
  {"axe-rope-heavy", beam, [{hook, 16}, {swing, 30}],
   [{%{swing | kicking: true}, 16}, {swing, 34}]},
  {"axe-crawl-light", [ground], [{crawl, 40}], [{%{crawl | punching: true}, 2}, {crawl, 24}]},
  {"axe-crawl-heavy", [ground], [{crawl, 40}], [{%{crawl | kicking: true}, 46}, {crawl, 34}]},
  {"twin-walk", [ground], [{go, 40}], [{go, 28}]},
  {"twin-light", [ground], [{look, 40}], [{slash, 2}, {look, 40}]},
  {"twin-light-back", [ground], [{look, 40}, {slash, 2}, {look, 52}], [{slash, 2}, {look, 40}]},
  {"twin-heavy", [ground], [{look, 40}], [{charge, 54}, {look, 48}]},
  {"twin-run-light", [ground], [{run, 40}], [{%{run | punching: true}, 2}, {run, 40}]},
  {"twin-run-heavy", [ground], [{run, 20}], [{%{run | kicking: true}, 46}, {run, 48}]},
  {"twin-air-light", [ground], [{look, 40}, {%{look | jump: true}, 8}], [{slash, 2}, {look, 40}]},
  {"twin-air-heavy", [ground], [{look, 4}], [{charge, 16}, {look, 40}]},
  {"twin-slide-light", [ground], [{run, 45}, {slide, 6}],
   [{%{slide | punching: true}, 2}, {slide, 40}]},
  {"twin-slide-heavy", [ground], [{run, 45}, {slide, 4}],
   [{%{slide | kicking: true}, 14}, {slide, 44}]},
  {"twin-roll-light", [ground], [{go, 40}, {%{go | rolling: true}, 26}, {look, 6}],
   [{slash, 2}, {look, 40}]},
  {"twin-roll-heavy", [ground], [{go, 40}, {%{go | rolling: true}, 26}, {look, 2}],
   [{charge, 32}, {look, 48}]},
  {"twin-rope-light", beam, [{hook, 16}, {swing, 40}],
   [{%{swing | punching: true}, 2}, {swing, 40}]},
  {"twin-rope-heavy", beam, [{hook, 16}, {swing, 30}],
   [{%{swing | kicking: true}, 16}, {swing, 48}]},
  {"twin-crawl-light", [ground], [{crawl, 40}], [{%{crawl | punching: true}, 2}, {crawl, 40}]},
  {"twin-crawl-heavy", [ground], [{crawl, 40}], [{%{crawl | kicking: true}, 56}, {crawl, 48}]},
  {"club-walk", [ground], [{go, 40}], [{go, 28}]},
  {"club-light", [ground], [{look, 40}], [{slash, 2}, {look, 24}]},
  {"club-light-back", [ground], [{look, 40}, {slash, 2}, {look, 36}], [{slash, 2}, {look, 24}]},
  {"club-heavy", [ground], [{look, 40}], [{charge, 44}, {look, 34}]},
  {"club-run-light", [ground], [{run, 40}], [{%{run | punching: true}, 2}, {run, 24}]},
  {"club-run-heavy", [ground], [{run, 20}], [{%{run | kicking: true}, 36}, {run, 34}]},
  {"club-air-light", [ground], [{look, 40}, {%{look | jump: true}, 8}], [{slash, 2}, {look, 24}]},
  {"club-air-heavy", [ground], [{look, 4}], [{charge, 16}, {look, 40}]},
  {"club-slide-light", [ground], [{run, 45}, {slide, 6}],
   [{%{slide | punching: true}, 2}, {slide, 24}]},
  {"club-slide-heavy", [ground], [{run, 45}, {slide, 4}],
   [{%{slide | kicking: true}, 14}, {slide, 28}]},
  {"club-roll-light", [ground], [{go, 40}, {%{go | rolling: true}, 26}, {look, 6}],
   [{slash, 2}, {look, 24}]},
  {"club-roll-heavy", [ground], [{go, 40}, {%{go | rolling: true}, 26}, {look, 2}],
   [{charge, 32}, {look, 34}]},
  {"club-rope-light", beam, [{hook, 16}, {swing, 40}],
   [{%{swing | punching: true}, 2}, {swing, 24}]},
  {"club-rope-heavy", beam, [{hook, 16}, {swing, 30}],
   [{%{swing | kicking: true}, 16}, {swing, 34}]},
  {"club-crawl-light", [ground], [{crawl, 40}], [{%{crawl | punching: true}, 2}, {crawl, 24}]},
  {"club-crawl-heavy", [ground], [{crawl, 40}], [{%{crawl | kicking: true}, 46}, {crawl, 34}]},
  {"staff-walk", [ground], [{go, 40}], [{go, 28}]},
  {"staff-light", [ground], [{look, 40}], [{slash, 2}, {look, 26}]},
  {"staff-light-back", [ground], [{look, 40}, {slash, 2}, {look, 38}], [{slash, 2}, {look, 26}]},
  {"staff-heavy", [ground], [{look, 40}], [{charge, 44}, {look, 36}]},
  {"staff-run-light", [ground], [{run, 40}], [{%{run | punching: true}, 2}, {run, 26}]},
  {"staff-run-heavy", [ground], [{run, 20}], [{%{run | kicking: true}, 36}, {run, 36}]},
  {"staff-air-light", [ground], [{look, 40}, {%{look | jump: true}, 8}],
   [{slash, 2}, {look, 26}]},
  {"staff-air-heavy", [ground], [{look, 4}], [{charge, 16}, {look, 40}]},
  {"staff-slide-light", [ground], [{run, 45}, {slide, 6}],
   [{%{slide | punching: true}, 2}, {slide, 26}]},
  {"staff-slide-heavy", [ground], [{run, 45}, {slide, 4}],
   [{%{slide | kicking: true}, 14}, {slide, 30}]},
  {"staff-roll-light", [ground], [{go, 40}, {%{go | rolling: true}, 26}, {look, 6}],
   [{slash, 2}, {look, 26}]},
  {"staff-roll-heavy", [ground], [{go, 40}, {%{go | rolling: true}, 26}, {look, 2}],
   [{charge, 32}, {look, 36}]},
  {"staff-rope-light", beam, [{hook, 16}, {swing, 40}],
   [{%{swing | punching: true}, 2}, {swing, 26}]},
  {"staff-rope-heavy", beam, [{hook, 16}, {swing, 30}],
   [{%{swing | kicking: true}, 16}, {swing, 36}]},
  {"staff-crawl-light", [ground], [{crawl, 40}], [{%{crawl | punching: true}, 2}, {crawl, 26}]},
  {"staff-crawl-heavy", [ground], [{crawl, 40}], [{%{crawl | kicking: true}, 46}, {crawl, 36}]},
  {"hands-crawl-light", [ground], [{crawl, 40}], [{%{crawl | punching: true}, 2}, {crawl, 26}]},
  {"sword-crawl-light", [ground], [{crawl, 40}], [{%{crawl | punching: true}, 2}, {crawl, 26}]},
  {"spear-crawl-light", [ground], [{crawl, 40}], [{%{crawl | punching: true}, 2}, {crawl, 26}]},
  {"hammer-crawl-light", [ground], [{crawl, 40}], [{%{crawl | punching: true}, 2}, {crawl, 34}]},
  {"knife-crawl-light", [ground], [{crawl, 40}], [{%{crawl | punching: true}, 2}, {crawl, 26}]},
  {"bow-crawl-light", [ground], [{crawl, 40}], [{%{crawl | punching: true}, 2}, {crawl, 26}]},
  {"crossbow-crawl-light", [ground], [{crawl, 40}],
   [{%{crawl | punching: true}, 2}, {crawl, 26}]},
  {"hands-crawl-heavy", [ground], [{crawl, 40}], [{%{crawl | kicking: true}, 44}, {crawl, 32}]},
  {"sword-crawl-heavy", [ground], [{crawl, 40}], [{%{crawl | kicking: true}, 44}, {crawl, 32}]},
  {"spear-crawl-heavy", [ground], [{crawl, 40}], [{%{crawl | kicking: true}, 44}, {crawl, 32}]},
  {"hammer-crawl-heavy", [ground], [{crawl, 40}], [{%{crawl | kicking: true}, 54}, {crawl, 40}]},
  {"knife-crawl-throw", [ground], [{crawl, 40}], [{%{crawl | kicking: true}, 30}, {crawl, 32}]},
  {"bow-crawl-shot", [ground], [{crawl, 40}], [{%{crawl | kicking: true}, 60}, {crawl, 32}]},
  {"crossbow-crawl-shot", [ground], [{crawl, 40}],
   [{%{crawl | kicking: true}, 80}, {crawl, 20}, {%{crawl | punching: true}, 2}, {crawl, 30}]},
  {"round-block-crawl", [ground], [{crawl, 40}], [{%{crawl | gadget_2: true}, 60}, {crawl, 20}]},
  {"round-crawl-block-open", [ground], [{%{crawl | gadget_2: true, forward: 0.0}, 30}],
   [{%{crawl | gadget_2: true, forward: 0.0}, 150}]},
  {"buckler-block-crawl", [ground], [{crawl, 40}],
   [{%{crawl | gadget_2: true}, 40}, {crawl, 20}]},
  {"tower-block-crawl", [ground], [{crawl, 40}], [{%{crawl | gadget_2: true}, 60}, {crawl, 20}]},
  # Two bashes in a row, or one in a movement that is over soon.
  {"round-bash", [ground], [{block, 30}],
   [{bash, 2}, {block, 46}, {bash, 2}, {block, 26}, {look, 14}]},
  {"buckler-bash", [ground], [{block, 30}], [{bash, 2}, {block, 34}, {look, 14}]},
  {"tower-bash", [ground], [{block, 30}], [{bash, 2}, {block, 34}, {look, 14}]},
  {"round-walk-bash", [ground], [{%{go | gadget_2: true}, 40}],
   [{%{go | gadget_2: true, punching: true}, 2}, {%{go | gadget_2: true}, 24}, {look, 14}]},
  {"round-bash-run", [ground], [{run, 40}],
   [
     {%{run | gadget_2: true}, 6},
     {%{run | gadget_2: true, punching: true}, 2},
     {%{run | gadget_2: true}, 30},
     {run, 14}
   ]},
  {"round-bash-air", [ground], [{block, 22}], [{bash, 2}, {block, 28}, {look, 6}]},
  {"round-bash-slide", [ground], [{run, 45}, {slide, 3}],
   [
     {%{slide | gadget_2: true}, 10},
     {%{slide | gadget_2: true, punching: true}, 2},
     {%{slide | gadget_2: true}, 24}
   ]},
  {"round-bash-crawl", [ground], [{%{crawl | gadget_2: true}, 50}],
   [{%{crawl | gadget_2: true, punching: true}, 2}, {%{crawl | gadget_2: true}, 34}, {crawl, 14}]},
  {"round-bash-rope", beam, [{hook, 16}, {%{swing | gadget_2: true}, 24}],
   [{%{swing | gadget_2: true, punching: true}, 2}, {%{swing | gadget_2: true}, 34}, {swing, 14}]},
  # With a hammer the shield is on the back. The sword brings it to the arm.
  {"round-back-swap", [ground], [{look, 30, "sword"}],
   [{look, 10}, {look, 45, "hammer"}, {look, 35, "sword"}]},
  {"buckler-back-swap", [ground], [{look, 30, "sword"}],
   [{look, 10}, {look, 45, "hammer"}, {look, 35, "sword"}]},
  {"tower-back-swap", [ground], [{look, 30, "sword"}],
   [{look, 10}, {look, 45, "hammer"}, {look, 35, "sword"}]},
  {"round-back-run-swap", [ground], [{run, 40, "sword"}],
   [{run, 8}, {run, 36, "hammer"}, {run, 30, "sword"}]},
  {"round-back-bow", [ground], [{look, 30, "bow"}], [{charge, 58}, {look, 34}]},
  {"round-back-walk", [ground], [{go, 40}], [{go, 28}]},
  {"tower-back-walk", [ground], [{go, 40}], [{go, 28}]},
  {"tower-back-run", [ground], [{run, 40}], [{run, 28}]},
  {"tower-back-crawl", [ground], [{crawl, 40}], [{crawl, 40}]},
  {"round-back-roll", [ground], [{go, 30}], [{%{go | rolling: true}, 26}, {look, 14}]},
  {"round-back-smash", [ground], [{look, 40}], [{charge, 52}, {look, 50}]},
  {"tower-back-swing", [ground], [{look, 40}], [{slash, 2}, {look, 45}]},
  {"round-back-struck", [ground], [{look, 30}], [{look, 150}]},
  {"round-block-open", [ground], [{block, 20}], [{block, 150}]},
  {"round-block-slash", [ground], [{look, 30}], [{block, 24}, {look, 3}, {slash, 2}, {look, 26}]},
  {"buckler-block", [ground], [{look, 30}], [{block, 40}, {look, 20}]},
  {"buckler-block-open", [ground], [{block, 20}], [{block, 150}]},
  {"tower-block", [ground], [{look, 30}], [{block, 50}, {look, 20}]},
  {"tower-block-walk", [ground], [{go, 30}], [{%{go | gadget_2: true}, 70}, {go, 20}]},
  {"tower-walk", [ground], [{go, 40}], [{go, 28}]},
  {"tower-block-slide", [ground], [{run, 45}, {slide, 3}],
   [{%{slide | gadget_2: true}, 24}, {slide, 16}]},
  {"tower-block-rope", beam, [{hook, 16}, {swing, 20}],
   [{%{swing | gadget_2: true}, 50}, {swing, 20}]},
  # The archer of the playground draws and shoots at the one who is filmed.
  {"archer-attack", [ground], [{look, 12}], [{look, 90}]}
]

# Where a move without water starts, if not at the wall.
starts = %{
  "bounce-floor" => {0.5, 4.0, 2.5},
  "bounce-wall" => {0.5, 0.0, 3.5},
  "swing" => {0.5, 2.0, 6.5},
  "swing-aside" => {-3.5, 2.0, 5.5},
  "swing-kick" => {0.5, 2.0, 6.5},
  "sword-air-stab" => {0.5, 11.0, 0.5},
  "sword-rope-slash" => {0.5, 2.0, 6.5},
  "sword-rope-cut" => {0.5, 2.0, 6.5},
  "spear-air-plunge" => {0.5, 11.0, 0.5},
  "spear-rope-thrust" => {0.5, 2.0, 6.5},
  "spear-rope-plunge" => {0.5, 2.0, 6.5},
  "hammer-air-smash" => {0.5, 11.0, 0.5},
  "hammer-rope-swing" => {0.5, 2.0, 6.5},
  "hammer-rope-smash" => {0.5, 2.0, 6.5},
  "knife-air-throw" => {0.5, 14.5, 0.5},
  "knife-rope-stab" => {0.5, 2.0, 6.5},
  "knife-rope-throw" => {0.5, 2.0, 6.5},
  "bow-air-shot" => {0.5, 14.5, 0.5},
  "bow-rope-shot" => {0.5, 2.0, 6.5},
  "bow-rope-blow" => {0.5, 2.0, 6.5},
  "crossbow-air-load" => {0.5, 14.5, 0.5},
  "crossbow-rope-blow" => {0.5, 2.0, 6.5},
  "crossbow-rope-load" => {0.5, 2.0, 6.5},
  "crossbow-rope-shot" => {0.5, 2.0, 6.5},
  "rapier-air-dive" => {0.5, 11.0, 0.5},
  "rapier-rope-thrust" => {0.5, 2.0, 6.5},
  "rapier-rope-lunge" => {0.5, 2.0, 6.5},
  "greatsword-air-heavy" => {0.5, 11.0, 0.5},
  "greatsword-rope-light" => {0.5, 2.0, 6.5},
  "greatsword-rope-heavy" => {0.5, 2.0, 6.5},
  "axe-air-heavy" => {0.5, 11.0, 0.5},
  "axe-rope-light" => {0.5, 2.0, 6.5},
  "axe-rope-heavy" => {0.5, 2.0, 6.5},
  "twin-air-heavy" => {0.5, 11.0, 0.5},
  "twin-rope-light" => {0.5, 2.0, 6.5},
  "twin-rope-heavy" => {0.5, 2.0, 6.5},
  "club-air-heavy" => {0.5, 11.0, 0.5},
  "club-rope-light" => {0.5, 2.0, 6.5},
  "club-rope-heavy" => {0.5, 2.0, 6.5},
  "staff-air-heavy" => {0.5, 11.0, 0.5},
  "staff-rope-light" => {0.5, 2.0, 6.5},
  "staff-rope-heavy" => {0.5, 2.0, 6.5},
  "round-bash-air" => {0.5, 14.5, 0.5},
  "round-bash-rope" => {0.5, 2.0, 6.5},
  "round-block-air" => {0.5, 14.5, 0.5},
  "tower-block-rope" => {0.5, 2.0, 6.5},
  "round-block-rope" => {0.5, 2.0, 6.5},
  "reel" => {0.5, 0.0, 6.5},
  "reel-cliff" => {0.5, 0.0, 5.5},
  "heavy-landing" => {0.5, 11.0, 0.5},
  "rolling-landing" => {0.5, 11.0, 0.5}
}

# How fast a move begins where nobody gets by running: with a loaded crossbow, after a leap from a rope.
fast = %{"crossbow-run-shot" => {0.0, 0.0, -9.0}, "crossbow-slide-shot" => {0.0, 0.0, -9.0}}

# Every block of a bounce is as bouncy as a trampoline.
{:ok, bouncy} = Providers.Surface.lower(%Surface{bounciness: 0.75}, %{})
bouncy = Surfaces.table([%{id: "bouncy", descriptor: bouncy}], %{"bouncy" => handles["stone"]})

terrain = fn name, boxes, water ->
  inside? = fn at, [low, high] ->
    Enum.zip_with([at, low, high], fn [v, a, b] -> v >= a and v < b end) |> Enum.all?()
  end

  block = fn at ->
    cond do
      Enum.any?(boxes, &inside?.(at, &1)) -> handles["stone"]
      water != nil and inside?.(at, water) -> handles["water"]
      true -> 0
    end
  end

  chunks =
    for x <- -1..0, y <- -1..0, z <- -1..0 do
      {{x, y, z},
       for by <- 0..15, bz <- 0..15, bx <- 0..15, into: <<>> do
         <<block.([x * 16 + bx, y * 16 + by, z * 16 + bz])::little-16>>
       end}
    end

  tables = if String.starts_with?(name, "bounce"), do: %{tables | surfaces: bouncy}, else: tables
  &Collision.sweep(chunks, &1, tables)
end

# An entry with a name after its count changes the weapon first.
listed = fn inputs ->
  Enum.flat_map(inputs, fn
    {input, count} -> List.duplicate({input, nil}, count)
    {input, count, name} -> [{input, weapons[name]} | List.duplicate({input, nil}, count - 1)]
  end)
end

# Somebody to land a strike on, which is never pushed away. Only then the next slash goes the other way.
# Each step gives the body, the projectiles and everybody else.
steps = fn body, inputs, world, others ->
  inputs
  |> then(listed)
  |> Enum.scan({body, Entities.new(), Map.new(others, &{elem(&1, 0), elem(&1, 1)})}, fn
    {input, weapon}, {body, entities, bodies} ->
      body = if weapon, do: State.hold(body, weapon), else: body
      before = Map.put(bodies, "player", body)
      # Whoever can decide gets no input.
      others =
        for {id, body} <- bodies, do: {id, body, if(id not in ["archer", "striker"], do: look)}

      {:ok, after_it} = Step.advance([{"player", body, input} | others], world)
      {entities, after_it} = Entities.advance(entities, before, after_it, world)
      {entities, after_it} = Entities.launch(entities, after_it)
      {next, bodies} = Map.pop!(after_it, "player")
      {next, entities, bodies}
  end)
end

lines =
  Enum.map_join(moves, ",\n", fn move ->
    {name, boxes, before, shown} = {elem(move, 0), elem(move, 1), elem(move, 2), elem(move, 3)}
    # A run up starts further away.
    from = if String.contains?(name, ["over", "scramble"]), do: 0.9, else: 0.5
    position = Map.get(starts, name, {0.5, 0.0, from})
    {water, position} = if tuple_size(move) == 5, do: elem(move, 4), else: {nil, position}
    world = terrain.(name, boxes, water)

    start = %{
      State.new(%{player | position: position, pitch: 0.0})
      | grounded: water == nil and elem(position, 1) == 0
    }

    kind = name |> String.split("-") |> hd()
    start = State.wear(start, [hook_gadget, shields[kind], nil])
    worn = if String.contains?(name, "-back"), do: weapons["hammer"], else: weapons["sword"]
    held = if shields[kind], do: worn, else: weapons[kind]
    start = if held, do: State.hold(start, held), else: start

    archer =
      %{
        player
        | position: {0.5, 0.0, -4.0},
          yaw: :math.pi(),
          abilities: [struct!(TestPlayground.Archer)]
      }
      |> State.new()
      |> State.hold(weapons["bow"])

    others =
      if name in [
           "sword-slash-back",
           "spear-thrust-back",
           "knife-stab-back",
           "rapier-thrust-back",
           "staff-light-back",
           "club-light-back",
           "twin-light-back",
           "axe-light-back",
           "greatsword-light-back",
           "crossbow-blow-back"
         ] do
        [{"dummy", %{State.new(%{player | position: {0.5, 0.0, -1.2}}) | grounded: true}, look}]
      else
        cond do
          name == "archer-attack" ->
            [{"archer", %{archer | grounded: true}, nil}]

          String.ends_with?(name, ["block-open", "back-struck"]) ->
            sparrer = struct!(TestPlayground.Sparrer, strikes: true, rest: 0.5)
            behind = String.ends_with?(name, "struck")

            striker = %{
              player
              | position: {0.5, 0.0, if(behind, do: 2.4, else: -1.4)},
                yaw: if(behind, do: 0.0, else: :math.pi()),
                abilities: [sparrer]
            }

            striker = striker |> State.new() |> State.hold(weapons["sword"])
            [{"striker", %{striker | grounded: true}, nil}]

          true ->
            []
        end
      end

    # The presses of a key count from the first step after a gadget was put on.
    run = fn shown, others ->
      {start, _, _} = List.last(steps.(start, [{look, 1} | before], world, others))
      start = %{start | velocity: Map.get(fast, name, start.velocity)}
      steps.(start, shown, world, others)
    end

    # A shot goes at somebody a few blocks ahead of where it leaves, if there is a ground to stand on.
    {shown, others} =
      with true <- String.contains?(name, ["throw", "shot"]) and boxes != beam,
           {shooter, _, _} <-
             Enum.find(run.(shown, others), fn {_, entities, _} -> entities.all != %{} end) do
        {x, y, z} = shooter.position
        dummy = %{State.new(%{player | position: {x, 0.0, z - 4.0}}) | grounded: true}
        dummy = %{dummy | yaw: :math.pi()}
        pitch = :math.atan2(0.95 - y - shooter.eye_height, 4.0)

        {for({input, count} <- shown, do: {%{input | pitch: pitch}, count}),
         [{"dummy", dummy, look}]}
      else
        _ -> {shown, others}
      end

    bashed? =
      &Enum.any?(&1.abilities, fn it ->
        it.ability == Wyram.Ability.Block and it.state.since == 0.0
      end)

    # Whoever is bashed stands right ahead then.
    others =
      with true <- String.contains?(name, "-bash") and boxes != beam,
           {%{position: {x, y, z}}, _, _} when y < 0.5 <-
             Enum.find(run.(shown, others), fn {state, _, _} -> bashed?.(state) end) do
        dummy = %{State.new(%{player | position: {x, 0.0, z - 1.2}}) | grounded: true}
        [{"dummy", %{dummy | yaw: :math.pi()}, look}]
      else
        _ -> others
      end

    taken = run.(shown, others)
    snapshots = for {state, _, _} <- taken, do: Map.put(State.snapshot(state), :id, "player")
    entities = for {_, entities, _} <- taken, do: Entities.snapshots(entities)

    target =
      for {_, _, others} <- taken,
          {id, body} <- others,
          id in ["archer", "striker"] or String.contains?(name, ["throw", "shot", "-bash"]),
          do: Map.put(State.snapshot(body), :id, id)

    Jason.encode!(%{
      name: name,
      boxes: boxes,
      water: water,
      snapshots: snapshots,
      entities: entities,
      target: target
    })
  end)

File.write!(destination, "[\n#{lines}\n]\n")
