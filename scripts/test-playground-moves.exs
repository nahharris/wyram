# Runs inside the packaged playground. Use the game's character owner and issue one
# client packet per tick. Only the clock is manual, as in characters_test.exs.
defmodule Wyram.Playground.Moves do
  alias Wyram.Character.{Hit, State, Weapon}
  alias Wyram.Engine.{Characters, Collision, PluginManager}
  alias Wyram.Playground
  alias Wyram.Playground.Course

  @walk [forward: 1.0]
  @run [forward: 1.0, running: true]
  @jump [jump: true] ++ @run
  @crawl [forward: 1.0, crawling: true]
  @dive [pitch: -1.2] ++ @run

  # The keys that act once per press, and what counts them.
  @presses [jump: :jumps, gadget_1: :hooks, rolling: :rolls, punching: :punches, kicking: :kicks]

  def run do
    for course <- Playground.courses() do
      play(course, start(course.id), &finish(course.id, &1))
    end

    combinations()

    strikes([], :blunt, [
      ~w(punch shoulder leg_sweep uppercut crawling_punch air_kick rope_kick),
      ~w(kick flying_kick two_foot_kick rising_kick crawling_push stomp swing_kick)
    ])

    first_strikes()
    throws()
    shots()
    bolts()
    under_fire()
    behind_a_shield()
    shield_on_the_back()
    against_a_shield()
    bash_with_a_shield()

    for left <- [false, true] do
      strikes([weapon: weapon("short_sword"), left_handed: left], :cut, [
        ~w(slash passing_slash low_cut quick_stab crawling_slash air_slash rope_slash),
        ~w(big_slash leaping_cut rising_slash rising_cut crawling_stab downward_stab spinning_cut)
      ])

      strikes([weapon: weapon("spear"), left_handed: left], :pierce, [
        ~w(thrust spear_charge low_thrust short_jab crawling_thrust diving_thrust rope_thrust),
        ~w(overhead_stab driving_thrust sliding_stab vaulting_thrust crawling_lunge downward_plunge long_plunge)
      ])

      strikes([weapon: weapon("rapier"), left_handed: left], :pierce, [
        ~w(rapier_thrust rapier_pass rapier_low_thrust kneeling_thrust crawling_point falling_thrust
           rapier_rope_thrust),
        ~w(long_lunge running_lunge rising_thrust rising_lunge crawling_long_point point_dive swinging_lunge)
      ])

      strikes([weapon: weapon("greatsword"), left_handed: left], :cut, [
        ~w(great_slash great_passing_slash great_low_sweep great_short_stab crawling_great_slash falling_great_slash rope_great_slash),
        ~w(overhead_cleave leaping_cleave sliding_great_rise great_rise crawling_great_stab great_plunge round_cut)
      ])

      strikes([weapon: weapon("axe"), left_handed: left], :cut, [
        ~w(axe_chop axe_passing_chop low_chop axe_up_chop flat_chop steep_chop rope_chop),
        ~w(big_chop leaping_chop axe_hook axe_rise elbow_chop drop_chop round_chop)
      ])

      strikes([weapon: weapon("twin_axe"), left_handed: left], :cut, [
        ~w(twin_chop twin_passing_chop low_twin_chop short_twin_chop flat_twin_chop falling_twin_chop rope_twin_chop),
        ~w(twin_spin leap_spin sliding_twin_rise twin_rise long_twin_chop twin_drop rope_spin)
      ])

      strikes([weapon: weapon("club"), left_handed: left], :blunt, [
        ~w(club_knock passing_knock shin_knock knee_knock short_knock falling_knock rope_knock),
        ~w(big_blow leaping_blow upward_knock rising_blow ground_knock drop_blow round_blow)
      ])

      strikes([weapon: weapon("staff"), left_handed: left], :blunt, [
        ~w(staff_sweep staff_passing_sweep low_staff_sweep staff_poke low_staff_poke falling_staff_strike rope_staff_sweep),
        ~w(staff_spin staff_vault staff_flick staff_rise long_staff_poke staff_slam rope_staff_spin)
      ])

      strikes([weapon: weapon("battle_hammer"), left_handed: left], :blunt, [
        ~w(hammer_swing running_swing hammer_sweep hammer_jab crawling_hammer_jab hammer_chop rope_swing),
        ~w(overhead_smash ram upward_swing rising_swing crawling_ram ground_smash rope_smash)
      ])

      strikes([weapon: weapon("throwing_knife"), left_handed: left], :pierce, [
        ~w(knife_stab passing_stab low_stab rising_stab crawling_knife_stab falling_stab rope_stab),
        ~w(knife_throw running_throw sliding_throw rising_throw crawling_throw falling_throw rope_throw)
      ])

      strikes([weapon: weapon("bow"), left_handed: left], [:blunt, :pierce], [
        ~w(slash passing_slash low_cut quick_stab crawling_stab air_slash rope_slash),
        ~w(bow_shot running_bow_shot sliding_bow_shot rising_bow_shot crawling_bow_shot falling_bow_shot
           rope_bow_shot)
      ])

      strikes([weapon: weapon("crossbow"), left_handed: left], :blunt, [
        ~w(crossbow_jab crossbow_ram sliding_crossbow_sweep rising_crossbow_swing crawling_crossbow_jab
           falling_crossbow_chop rope_crossbow_swing)
      ])

      strikes(
        [weapon: weapon("crossbow"), left_handed: left],
        :pierce,
        [
          # Whoever aims with it is too slow to run or slide.
          ["crossbow_shot", nil, nil, "rising_crossbow_shot", "crawling_crossbow_shot"] ++
            ["falling_crossbow_shot", "rope_crossbow_shot"]
        ],
        &loaded/1
      )
    end
  end

  defp start("jump_gaps"), do: 7
  defp start("walls"), do: 4
  defp start("low_tunnels"), do: "bend"
  defp start("track"), do: "start"
  defp start("platforms"), do: 24
  defp start("ice"), do: "lane"
  defp start("edges"), do: "post"
  defp start("pool"), do: "shore"
  defp start("lava_pool"), do: "shore"
  defp start("dive"), do: 20
  defp start("bounce"), do: "chain"
  defp start("hook"), do: "smooth"
  defp start("swing"), do: "row"
  defp start("reel"), do: "cliff"
  defp start("combat"), do: "row"

  # `always` are keys that stay down all the way.
  # `change` can give the creatures something else before they come into the world.
  defp play(course, start, route, always \\ [], change \\ & &1) do
    IO.puts("Playing #{course.id} from #{start}")
    blocks = PluginManager.blocks()
    chunks = Course.terrain(course, &Map.fetch!(blocks, &1))
    tables = PluginManager.collision()
    collision = &Collision.sweep(chunks, &1, tables)
    player = Enum.find(PluginManager.character_definitions(), &(&1.id == "player"))
    dwarf = %{player | position: Course.start(course, start)}

    # Its creatures, where the course has them instead of the whole playground.
    placed = Map.new(PluginManager.placed(), &{&1.id, &1})

    others =
      for {id, _, at, _} <- course.creatures,
          do: change.(%{Map.fetch!(placed, id) | position: at})

    definitions = [dwarf | others]

    {:ok, owner} =
      Characters.start_link(
        name: nil,
        tick: false,
        definitions: definitions,
        weapons: PluginManager.weapons(),
        gadgets: PluginManager.gadgets(),
        items: PluginManager.items(),
        collision: collision
      )

    try do
      Characters.connect(owner)

      first = %{
        owner: owner,
        always: always,
        view: Characters.snapshot(owner),
        carried: %{},
        held: MapSet.new(),
        jumps: 0,
        hooks: 0,
        rolls: 0,
        punches: 0,
        kicks: 0
      }

      route.(until(first, [], & &1.grounded))
    after
      GenServer.stop(owner)
    end
  end

  defp tick(player, keys) do
    keys = player.always ++ if(is_function(keys), do: keys.(player.view), else: keys)
    {carried, keys} = Keyword.split(keys, [:weapon, :gadget_2_worn])
    player = equip(player, Map.new(carried))
    held = for {key, count} <- @presses, keys[key], into: MapSet.new(), do: {key, count}

    player =
      Enum.reduce(MapSet.difference(held, player.held), player, fn {_, count}, player ->
        Map.update!(player, count, &(&1 + 1))
      end)

    sequence = player.view.input_sequence + 1

    packet = %{
      "sequence" => sequence,
      "epoch" => player.view.epoch,
      "forward" => 0.0,
      "right" => 0.0,
      "yaw" => 0.0,
      "pitch" => 0.0,
      "jump" => false,
      "jump_request" => player.jumps,
      "gadget_1" => false,
      "gadget_1_request" => player.hooks,
      "roll_request" => player.rolls,
      "punch_request" => player.punches,
      "kick_request" => player.kicks,
      "running" => false
    }

    Characters.input(
      Map.merge(packet, Map.new(keys, fn {k, v} -> {Atom.to_string(k), v} end)),
      player.owner
    )

    send(player.owner, :tick)
    %{input_sequence: ^sequence, unavailable: false} = view = Characters.snapshot(player.owner)
    %{player | view: view, held: held}
  end

  # Lays the weapon into the first slot, which is selected, and wears the hook and the other gadget.
  defp equip(player, carried) do
    wanted = %{
      0 => item(PluginManager.weapons(), carried[:weapon]),
      36 => item(PluginManager.gadgets(), gadget("grappling_hook")),
      37 => item(PluginManager.gadgets(), carried[:gadget_2_worn])
    }

    for {slot, item} <- wanted,
        player.carried[slot] != item,
        do: Characters.take(item, slot, player.owner)

    %{player | carried: wanted}
  end

  # The number of the item that is a weapon or a gadget.
  defp item(_all, nil), do: nil

  defp item(all, place) do
    %{id: id} = Enum.at(all, place)
    Enum.find_index(PluginManager.items(), &(&1.id == id))
  end

  defp until(player, keys, done?, limit \\ 1000)
  defp until(player, _, _, 0), do: raise("Course stopped at #{inspect(player.view)}")

  defp until(player, keys, done?, limit) do
    next = tick(player, keys)
    if done?.(next.view), do: next, else: until(next, keys, done?, limit - 1)
  end

  defp height(%{feet: [_, y, _]}), do: y
  defp up(%{velocity: [_, y, _]}), do: y
  defp rope(view), do: Enum.find(view.shown, &(&1.kind == :rope)).data

  defp finish("jump_gaps", player) do
    player
    |> until(@run, &(&1.z < -0.8))
    |> until(@jump, &(&1.grounded and &1.z < -7 and height(&1) == 0))
  end

  defp finish("walls", player) do
    player
    |> until(@walk, &(&1.z < 0.6))
    |> until(@jump, &(&1.grounded and height(&1) == 4))
  end

  defp finish("low_tunnels", player) do
    player
    |> until(@crawl, &(&1.z < -4.0), 800)
    |> until([right: 1.0, crawling: true], &(&1.x > 21))
    |> until(@crawl, &(&1.z < -8.5))
    |> until([], &(&1.posture == :stand))
  end

  defp finish("track", player), do: until(player, @run, &(&1.grounded and &1.z < -120), 700)

  defp finish("platforms", player) do
    off = [right: 1.0, running: true]

    player
    |> until(off, &(not &1.grounded and height(&1) < 4))
    |> until([rolling: true] ++ off, &(&1.grounded and height(&1) == 0 and &1.mode == :roll))
  end

  defp finish("ice", player) do
    slide = [sneaking: true] ++ @run

    player
    |> until(@run, &(&1.z < -1))
    |> until(slide, &match?(%{kind: :slide}, &1.action))
    |> until(slide, &(&1.z < -30 and &1.action == nil))
    |> until(@run, &(&1.z < -60))
  end

  defp finish("edges", player) do
    player
    |> until(@walk, &(&1.z < 0.4))
    |> until([jump: true], &hanging?/1)
    |> until(@walk, &(&1.grounded and height(&1) == 3))
  end

  defp finish("pool", player) do
    # Line up with the one-block hole while there is still room to dive.
    player
    |> until(@walk, &(&1.z < -13))
    |> until(fn v -> [pitch: :math.atan2(-3.5 - v.y, 22 + v.z)] ++ @walk end, &(&1.z < -21))
    |> until([pitch: -0.1] ++ @run, &(&1.z < -32))
    |> until([pitch: 0.8] ++ @jump, &(&1.z < -39 and &1.grounded))
    |> until(@walk, &(&1.z < -41.5))
    |> until(@jump, &(&1.z < -43 and &1.grounded and height(&1) == 0))
  end

  defp finish("lava_pool", player) do
    player
    |> until(@walk, &match?(%{kind: :swim}, &1.action))
    |> until(@walk, &(&1.z < -13.5 and &1.grounded), 700)
    |> until([jump: true] ++ @walk, &(&1.z < -14 and &1.grounded and height(&1) == 0))
  end

  defp finish("dive", player) do
    until(player, @dive, &(height(&1) < -7 and match?(%{phase: :dive}, &1.action)))
  end

  defp finish("bounce", player) do
    edge = until(player, @run, &(&1.z < 0.4))

    bounced =
      Enum.reduce([-6, -15, -26], edge, fn stop, p ->
        until(
          p,
          &aim_for_trampoline(&1, stop),
          &(&1.transition == :bounce and up(&1) > 0 and abs(&1.z - stop) < 3)
        )
      end)

    until(bounced, @jump, &(&1.grounded and height(&1) == 4 and &1.z < -32))
  end

  defp finish("hook", player) do
    shot = tick(player, gadget_1: true)
    missed = until(shot, [], &(rope(&1).state == :ready))
    shoot(missed, 0.5)
  end

  defp finish("swing", player) do
    beams = [{28, -11.5}, {31, -31.5}, {28, -51.5}, {31, -71.5}, {28, -91.5}]

    last =
      Enum.reduce(beams, player, fn {y, z}, p ->
        p
        |> shoot_at(y, z)
        |> until(@walk, &(&1.mode == :swing and &1.z < z - 0.55 * rope(&1).length))
      end)

    # The first shot, and four times one tap that lets go and one that shoots.
    9 = last.hooks

    last
    |> tick(jump: true, forward: 1.0)
    |> until(@walk, &(&1.grounded and height(&1) == 14 and &1.z < -105))
  end

  defp finish("reel", player) do
    player
    |> shoot_at(23.7, 0)
    |> until([gadget_1: true] ++ @walk, &hanging?/1)
    |> until([jump: true] ++ @walk, &(&1.grounded and height(&1) == 24))
  end

  # The dwarf walks up to a dummy. Then each takes hits as a strike would give them.
  defp finish("combat", player) do
    player = until(player, @walk, &(&1.z < -1))
    home = Map.new(~w(light heavy plated below), &{&1, dummy(player, &1)})
    cut = %Hit{part: :head, kind: :cut, harm: 0.4, speed: 1.5, push: {0.0, 0.0, -6.0}}
    for id <- Map.keys(home), do: :ok = Characters.hit("dummy_" <> id, cut, player.owner)
    player = tick(player, [])

    # A push is divided by the weight, and plates stop a part of the harm but none of the push.
    for {id, harm, push} <- [{"light", 0.4, 12.0}, {"heavy", 0.4, 1.5}, {"plated", 0.1, 3.0}] do
      shown = struck(dummy(player, id))
      %{part: :head, kind: :cut, speed: 1.5, count: 1} = shown
      true = abs(shown.harm - harm) < 1.0e-9 and abs(shown.push - push) < 1.0e-9
    end

    player = Enum.reduce(1..40, player, fn _, p -> tick(p, []) end)
    moved = Map.new(home, fn {id, body} -> {id, body.z - dummy(player, id).z} end)
    true = moved["light"] > moved["plated"] and moved["plated"] > moved["heavy"]
    true = moved["heavy"] > 0.05

    # However often it is hit, it stands, and it goes back to its place.
    for _ <- 1..500, do: :ok = Characters.hit("dummy_light", %{cut | harm: 100}, player.owner)
    player = tick(player, [])
    %{count: 501} = struck(dummy(player, "light"))
    player = Enum.reduce(1..1_500, player, fn _, p -> tick(p, []) end)

    for {id, body} <- home do
      true = Enum.zip_with(dummy(player, id).feet, body.feet, &abs(&1 - &2)) |> Enum.max() < 0.01
    end

    player
  end

  defp dummy(player, id),
    do: State.snapshot(:sys.get_state(player.owner).bodies["dummy_" <> id])

  defp struck(view), do: Enum.find(view.shown, &(&1.kind == :hit)).data

  defp hanging?(v), do: match?(%{kind: :hang, phase: :hold}, v.action)

  # As in CoursesTest, steer toward the next pad by estimating the time to the floor.
  defp aim_for_trampoline(%{grounded: true}, _), do: @jump

  defp aim_for_trampoline(%{velocity: [_, vy, vz]} = v, stop) do
    left = (vy + :math.sqrt(max(0.0, vy * vy + 72 * height(v)))) / 36
    short = v.z + vz * left - stop

    [
      forward: min(1.0, max(-1.0, short)),
      running: true,
      jump: vy > 0 or height(v) + vy * 0.05 < 0
    ]
  end

  defp shoot_at(p, y, z), do: shoot(p, :math.atan2(y - p.view.y, p.view.z - z))

  # A tap lets go of the hook that is still out.
  defp shoot(p, pitch) do
    p = if rope(p.view).state == :ready, do: p, else: tap(p)
    p |> tick(gadget_1: true, pitch: pitch) |> until([], &(rope(&1).state == :attached), 40)
  end

  defp tap(p), do: p |> tick(gadget_1: true) |> tick([])

  # A light and a heavy attack on a dummy out of every movement, with the keys of a player. `prepare` is what
  # the player does first.
  defp strikes(always, kinds, attacks, prepare \\ & &1) do
    course = Playground.course("combat")
    slide = [sneaking: true] ++ @run

    # A kick lands when its key goes up, one step later than a punch.
    for {{{keys, early}, names}, kind} <-
          [{[punching: true], 0.0}, {[kicking: true], 0.35}]
          |> Enum.zip(attacks)
          |> Enum.zip(kinds(kinds)) do
      [stand, run, low, roll, lie, air, rope] = names

      down? =
        air in ~w(stomp downward_stab downward_plunge ground_smash point_dive great_plunge drop_chop twin_drop drop_blow staff_slam)

      play = fn start, name, route ->
        if name, do: play(course, start, &route.(prepare.(&1)), always)
      end

      strike = &strike(&1, &2, keys, &3, &4, &5, kind(&4, kind))

      play.("row", stand, fn player ->
        player = until(player, @walk, &(&1.z < -2.0))
        standing = until(player, [], &(abs(Enum.at(&1.velocity, 2)) < 0.01))
        strike.(standing, "heavy", [], stand, 1.0)
      end)

      play.("row", run, fn player ->
        running = until(player, @run, &(&1.z < -1.7))
        strike.(running, "heavy", @run, run, 1.1)
      end)

      play.("row", low, fn player ->
        sliding =
          player
          |> until(@run, &(&1.z < 1))
          |> until(slide, &(&1.z < -1.7 and match?(%{kind: :slide}, &1.action)))

        strike.(sliding, "heavy", slide, low, 1.0)
      end)

      play.("row", roll, fn player ->
        rolled =
          player
          |> until(@walk, &(&1.z < 0.8))
          |> until([rolling: true], &match?(%{kind: :roll}, &1.action))
          |> until([], &(&1.action == nil and &1.posture == :stand))

        strike.(rolled, "heavy", [], roll, 1.0)
      end)

      play.("row", lie, fn player ->
        near = until(player, @walk, &(&1.z < -2.0))
        lying = until(near, [crawling: true], &(&1.posture == :prone))
        strike.(lying, "heavy", [crawling: true], lie, 1.0)
      end)

      play.("platform", air, fn player ->
        edge = until(player, @run, &(not &1.grounded and &1.z < -0.2))
        # A kick ahead begins beside the dummy, and a stomp above it.
        # What is thrown leaves the hand only a moment later, so that begins higher.
        [place, height] =
          cond do
            down? -> [-3.5, 3.2]
            air == "falling_throw" -> [-2.2, 2.4]
            true -> [-2.2, 1.6]
          end

        steer = &[forward: min(1.0, max(-1.0, (&1.z - place) * 2)), running: true]
        falling = until(edge, steer, &(height(&1) < height))
        strike.(falling, "below", steer, air, 1.1)
      end)

      play.("swing", rope, fn player ->
        early = if rope == "rope_throw", do: 1.6, else: early
        held = player |> until(@walk, &(&1.z < 6.8)) |> shoot_at(13.5, -2.0)
        swinging = until(held, @walk, &(&1.mode == :swing and &1.z < early - 1.2))
        strike.(swinging, "swing", @walk, rope, 1.1)
      end)
    end
  end

  # A sword also stabs.
  @stabs ~w(quick_stab crawling_stab downward_stab great_short_stab crawling_great_stab great_plunge)
  defp kind(name, :cut) when name in @stabs, do: :pierce
  defp kind(_, kind), do: kind

  # Both strikes of a weapon on the body, from further away than anything shorter reaches. A tap on the
  # heavy one is worth two fifths of a full charge.
  defp first_strikes do
    for {weapon, id, kind, far, light, heavy} <- [
          {weapon("short_sword"), "wyram:short_sword", :cut, 2.9, {"slash", 0.25},
           {"big_slash", 0.2}},
          {weapon("spear"), "wyram:spear", :pierce, 3.9, {"thrust", 0.2},
           {"overhead_stab", 0.18}},
          {weapon("rapier"), "wyram:rapier", :pierce, 3.4, {"rapier_thrust", 0.18},
           {"long_lunge", 0.18}},
          {weapon("greatsword"), "wyram:greatsword", :cut, 3.65, {"great_slash", 0.42},
           {"overhead_cleave", 0.4}},
          {weapon("axe"), "wyram:axe", :cut, 2.65, {"axe_chop", 0.32}, {"big_chop", 0.24}},
          {weapon("twin_axe"), "wyram:twin_axe", :cut, 3.15, {"twin_chop", 0.42},
           {"twin_spin", 0.4}},
          {weapon("club"), "wyram:club", :blunt, 2.4, {"club_knock", 0.22}, {"big_blow", 0.18}},
          {weapon("staff"), "wyram:staff", :blunt, 3.65, {"staff_sweep", 0.22},
           {"staff_spin", 0.18}},
          {weapon("battle_hammer"), "wyram:battle_hammer", :blunt, 2.9, {"hammer_swing", 0.35},
           {"overhead_smash", 0.28}},
          {weapon("throwing_knife"), "wyram:throwing_knife", :pierce, 2.15, {"knife_stab", 0.2},
           {"knife_throw", 0.1}},
          {weapon("bow"), "wyram:bow", [:blunt, :pierce], 2.15, {"slash", 0.12},
           {"bow_shot", 0.12}}
        ],
        {keys, {name, harm}, kind} <-
          Enum.zip([[[punching: true], [kicking: true]], [light, heavy], kinds(kind)]) do
      %{id: ^id} = Enum.at(PluginManager.weapons(), weapon)
      armed = [weapon: weapon]

      play(Playground.course("combat"), "row", fn player ->
        standing = rest_at(player, far, armed)
        ^id = standing.view.weapon
        struck = strike(standing, "heavy", keys, armed, name, 1.0, kind)
        true = abs(struck(dummy(struck, "heavy")).harm - harm) < 0.001
      end)
    end

    # Plates stop the least of a blunt blow, so both attacks with the hammer harm them the most.
    play(Playground.course("combat"), "row", fn player ->
      for attack <- [0, 1] do
        harms =
          for %{style: style, projectile: shot} <- PluginManager.weapons() do
            settings = Enum.at(style.abilities, attack) || %{harm: 0.0}
            harm = settings.harm
            kind = Map.get_lazy(settings, :kind, fn -> shot.kind end)
            :ok = Characters.hit("dummy_plated", %Hit{kind: kind, harm: harm}, player.owner)
            struck(dummy(tick(player, []), "plated")).harm
          end

        IO.puts("  on plates: #{inspect(harms)}")

        best = Enum.max(harms)
        true = best == Enum.at(harms, weapon("battle_hammer"))
        1 = Enum.count(harms, &(&1 == best))
      end

      player
    end)

    # The sword doesn't get there. A slash also meets whoever stands beside its middle, a thrust doesn't.
    for {weapon, far, aside, hits?} <- [
          {weapon("short_sword"), 3.9, 0.0, false},
          {weapon("short_sword"), 2.7, 0.5, true},
          {weapon("spear"), 2.7, 0.5, false}
        ] do
      play(Playground.course("combat"), "row", fn player ->
        standing = rest_at(player, far, weapon: weapon)
        %{x: x, z: z} = dummy(standing, "heavy")
        yaw = :math.atan2(x - standing.view.x, standing.view.z - z) + aside
        keys = [weapon: weapon, yaw: yaw]
        struck = tick(standing, [punching: true] ++ keys)
        struck = Enum.reduce(1..5, struck, fn _, player -> tick(player, keys) end)
        ^hits? = hit?(struck, "heavy")
      end)
    end
  end

  # Full throws, from further away than any blade reaches. The knife stays in the body, falls out of it later,
  # and one thrown at the ground stays in there.
  defp throws do
    play(Playground.course("combat"), "row", fn player ->
      armed = [weapon: weapon("throwing_knife")]
      standing = rest_at(player, 2.9, armed)
      back = until(standing, [forward: -1.0] ++ armed, &(dummy(player, "heavy").z - &1.z < -7))
      standing = until(back, armed, &(abs(Enum.at(&1.velocity, 2)) < 0.01))
      aim = &(aim(player, "heavy").(&1) ++ armed)
      drawn = Enum.reduce(1..25, standing, fn _, p -> tick(p, &(aim.(&1) ++ [kicking: true])) end)
      %{part: 1.0, away: false} = draw(drawn.view)
      # The knife leaves the hand when the arm is ahead.
      swinging = Enum.reduce(1..3, drawn, fn _, p -> tick(p, aim) end)
      [] = entities(player)
      thrown = tick(swinging, aim)
      %{away: true} = draw(thrown.view)
      [%{state: :flying, kind: "wyram:throwing_knife"}] = entities(player)
      landed = until(thrown, armed, fn _ -> hit?(player, "heavy") end, 40)
      %{kind: :pierce, harm: harm, count: 1} = struck(dummy(landed, "heavy"))
      IO.puts("  a full throw: harm #{Float.round(harm, 3)}")
      true = harm > 0.25
      [%{state: :in_creature, on: "dummy_heavy"}] = entities(player)

      down = [pitch: -1.2] ++ armed
      again = Enum.reduce(1..60, landed, fn _, p -> tick(p, [kicking: true] ++ down) end)
      again = Enum.reduce(1..40, again, fn _, p -> tick(p, down) end)
      [:held, :in_creature] = player |> entities() |> Enum.map(& &1.state) |> Enum.sort()

      later = Enum.reduce(1..600, again, fn _, p -> tick(p, armed) end)
      [:held, :lying] = player |> entities() |> Enum.map(& &1.state) |> Enum.sort()
      later
    end)
  end

  # A second of drawing is worth more than two shots without it.
  defp shots do
    play(Playground.course("combat"), "row", fn player ->
      armed = [weapon: weapon("bow")]
      standing = rest_at(player, 6.0, armed)
      aim = &(aim(player, "heavy").(&1) ++ armed)
      drawn = Enum.reduce(1..55, standing, fn _, p -> tick(p, &(aim.(&1) ++ [kicking: true])) end)
      %{part: 1.0, pulls: true} = draw(drawn.view)
      landed = drawn |> tick(aim) |> until(armed, fn _ -> hit?(player, "heavy") end, 40)
      %{kind: :pierce, harm: harm, count: 1} = struck(dummy(landed, "heavy"))
      IO.puts("  a full draw: harm #{Float.round(harm, 3)}")
      true = harm > 0.43
      landed
    end)
  end

  # A crossbow stays loaded, gives one shot, and nothing without the next load.
  defp bolts do
    play(Playground.course("combat"), "row", fn player ->
      armed = [weapon: weapon("crossbow")]
      standing = player |> rest_at(6.0, armed) |> loaded(armed)
      aim = &(aim(player, "heavy").(&1) ++ armed)
      waited = Enum.reduce(1..60, standing, fn _, p -> tick(p, aim) end)
      %{part: 1.0, pulls: false} = draw(waited.view)
      shot = tick(waited, &(aim.(&1) ++ [punching: true]))
      landed = until(shot, armed, fn _ -> hit?(player, "heavy") end, 40)
      %{kind: :pierce, harm: harm, count: 1} = struck(dummy(landed, "heavy"))
      IO.puts("  a bolt: harm #{Float.round(harm, 3)}")
      true = harm > 0.58
      count = length(entities(player))
      again = landed |> tick(aim) |> tick(&(aim.(&1) ++ [punching: true]))
      last = Enum.reduce(1..10, again, fn _, p -> tick(p, aim) end)
      ^count = length(entities(player))
      last
    end)
  end

  # The archer shoots at whoever comes near, and by the same rules. A wall stops its arrows.
  defp under_fire do
    play(Playground.course("combat"), "archer", fn player ->
      waited = Enum.reduce(1..150, player, fn _, p -> tick(p, []) end)
      [] = arrows(player)

      near = until(waited, @walk, &(&1.z < 14.0))
      hit = until(near, [], fn _ -> arrows(player) != [] end)
      hit = until(hit, [], &(Enum.at(&1.velocity, 2) > 1.0), 40)
      1.0 = hit.view.health
      # One in four breaks instead.
      stuck? = &match?(%{state: :in_creature, on: "player"}, &1)
      hit = until(hit, [], fn _ -> Enum.any?(entities(player), stuck?) end, 1000)

      :ok = Characters.play_mode(:survival, player.owner)
      hurt = until(hit, [], &(&1.health < 1.0))
      IO.puts("  an arrow of the archer: health #{Float.round(hurt.view.health, 3)}")
      true = hurt.view.health < 0.65
      :ok = Characters.play_mode(:creative, player.owner)

      behind = until(hurt, [right: -1.0], &(&1.x < 60.6))
      behind = until(behind, @walk, &(&1.z < 12.6))
      behind = Enum.reduce(1..60, behind, fn _, p -> tick(p, []) end)
      count = length(arrows(player))
      covered = Enum.reduce(1..250, behind, fn _, p -> tick(p, []) end)
      true = length(arrows(player)) <= count
      covered
    end)
  end

  @shields ~w(buckler round_shield tower_shield)

  # Every blow of every weapon on a creature behind every shield. A quarter lands from ahead, all of it from
  # behind, and after a heavy one the next lands whole until the shield is up again.
  defp behind_a_shield do
    for shield <- @shields do
      worn = Enum.at(PluginManager.gadgets(), gadget(shield))
      change = &if(&1.id == "dummy_blocker", do: %{&1 | gadget: worn}, else: &1)

      route = fn player ->
        blocks? = &match?(%{id: "wyram:block", part: 1.0}, &1.pose)
        blocked = until(player, @walk, fn _ -> blocks?.(dummy(player, "blocker")) end)

        hits =
          for %{style: style, projectile: shot} <- PluginManager.weapons(),
              settings <- style.abilities,
              do: {settings, shot}

        blocked =
          Enum.reduce(hits, blocked, fn {settings, shot}, player ->
            harm = Map.get(settings, :harm, 0.4)
            kind = Map.get_lazy(settings, :kind, fn -> shot.kind end)
            hit = %Hit{kind: kind, harm: harm, way: {0.0, 0.0, -1.0}}

            player
            |> lands(hit, harm / 4)
            |> lands(%{hit | way: {0.0, 0.0, 1.0}}, harm)
            |> lands(%{hit | way: nil}, harm)
            |> lands(%{hit | heavy: true}, harm / 4)
            |> lands(hit, harm)
            |> until([], fn _ -> blocks?.(dummy(player, "blocker")) end, 90)
          end)

        near =
          until(
            blocked,
            @walk ++ [weapon: weapon("short_sword")],
            &(&1.z - dummy(player, "blocker").z < 1.9)
          )

        IO.puts("  a slash on #{shield}")

        slashed =
          strike(
            near,
            "blocker",
            [punching: true],
            [weapon: weapon("short_sword")],
            "slash",
            0.5,
            :cut
          )

        true = struck(dummy(slashed, "blocker")).harm < 0.1
        slashed
      end

      play(yard(89.5), "yard", route, [], change)
    end
  end

  # With every weapon for both hands the same creature has each shield on the back, also while it holds the key.
  defp shield_on_the_back do
    both = Enum.filter(PluginManager.weapons(), &Weapon.both_hands?/1)
    true = length(both) >= 3

    for shield <- @shields, %{id: id} = held <- both do
      IO.puts("  #{shield} on the back, with #{id}")
      worn = Enum.at(PluginManager.gadgets(), gadget(shield))

      change =
        &if(&1.id == "dummy_blocker", do: %{&1 | gadget: worn, weapon: held}, else: &1)

      play(yard(89.5), "yard", &guarded_behind/1, [], change)
    end
  end

  defp guarded_behind(player) do
    player = Enum.reduce(1..30, player, fn _, player -> tick(player, []) end)
    true = dummy(player, "blocker").pose == nil

    # It looks along Z.
    for heavy <- [false, true], reduce: player do
      player ->
        hit = %Hit{kind: :cut, harm: 0.4, heavy: heavy}

        player
        |> lands(%{hit | way: {0.0, 0.0, 1.0}}, 0.24)
        |> lands(%{hit | way: {0.0, 0.0, -1.0}}, 0.4)
        |> lands(%{hit | way: {0.0, -1.0, 0.0}}, 0.4)
        |> lands(%{hit | way: nil}, 0.4)
    end
  end

  defp lands(player, hit, harm) do
    :ok = Characters.hit("dummy_blocker", hit, player.owner)
    player = tick(player, [])
    true = abs(struck(dummy(player, "blocker")).harm - harm) < 1.0e-6
    player
  end

  # The striker comes no closer, so the player walks up to it behind each shield.
  defp against_a_shield do
    for shield <- [nil | @shields] do
      keys = [gadget_2: true, gadget_2_worn: shield && gadget(shield), yaw: 0.0]

      play(yard(95.5), "yard", fn player ->
        # Creative has no harm and in Survival health comes back, so this player is one of the other creatures.
        player = tick(player, keys)
        :sys.replace_state(player.owner, &put_in(&1.bodies["player"].play_mode, :mortal))
        up = Enum.reduce(1..40, player, fn _, p -> tick(p, keys) end)
        near = until(up, @walk ++ keys, &(&1.z < -1.4))
        light = until(near, keys, &(&1.health < 1.0))
        first = 1.0 - light.view.health
        heavy = until(light, keys, &(&1.health < light.view.health - 0.05))
        second = light.view.health - heavy.view.health

        IO.puts(
          "  behind #{shield || "nothing"}: harm #{Float.round(first, 3)}, #{Float.round(second, 3)}"
        )

        if shield do
          true = first < 0.1 and second < 0.2
          "wyram:block_open" = heavy.view.pose.id
          until(heavy, keys, &match?(%{id: "wyram:block", part: 1.0}, &1.pose), 100)
        else
          true = first > 0.2 and second > 0.4
          heavy
        end
      end)
    end
  end

  # Every shield on a creature that stands ahead, in either hand and in every movement that the attacks have.
  defp bash_with_a_shield do
    for shield <- @shields, left <- [false, true] do
      IO.puts("Bashing with #{shield}")
      worn = [gadget_2_worn: gadget(shield), weapon: weapon("short_sword"), left_handed: left]
      up = [gadget_2: true] ++ worn
      slide = [sneaking: true] ++ @run
      course = Playground.course("combat")
      # Any of them is up after 25 steps.
      ready = fn player, keys ->
        Enum.reduce(1..25, player, fn _, p -> tick(p, keys ++ up) end)
      end

      bash = fn player, id, others, name ->
        others = if is_function(others), do: &(others.(&1) ++ up), else: others ++ up
        strike(player, id, [punching: true], others, name, 1.0)
      end

      row = &play(course, "row", &1, worn)

      row.(fn player ->
        near = until(player, @walk, &(&1.z < -2.0))
        near |> ready.([]) |> bash.("heavy", [], "bash")
      end)

      row.(fn player ->
        lying =
          player
          |> until(@walk, &(&1.z < -2.0))
          |> until([crawling: true], &(&1.posture == :prone))

        lying |> ready.(crawling: true) |> bash.("heavy", [crawling: true], "bash_crawl")
      end)

      row.(fn player ->
        sliding =
          player
          |> until(@run, &(&1.z < 1.8))
          |> until(slide ++ up, &(&1.z < -1.7 and match?(%{kind: :slide}, &1.action)))

        bash.(sliding, "heavy", slide, "bash_slide")
      end)

      # Only the quick one is up before it has slowed the run down.
      if shield == "buckler" do
        row.(fn player ->
          running = until(player, @run, &(&1.z < -1.0))
          raised = Enum.reduce(1..5, running, fn _, player -> tick(player, @run ++ up) end)
          bash.(raised, "heavy", @run, "bash_run")
        end)
      end

      play(
        course,
        "platform",
        fn player ->
          edge = until(player, @walk, &(not &1.grounded and &1.z < -0.2))
          steer = &[forward: min(1.0, max(-1.0, (&1.z + 2.2) * 2))]
          falling = until(edge, &(steer.(&1) ++ up), &(height(&1) < 1.6))
          bash.(falling, "below", steer, "bash_air")
        end,
        worn
      )

      play(
        course,
        "swing",
        fn player ->
          held = player |> until(@walk, &(&1.z < 6.8)) |> shoot_at(13.5, -2.0)
          swinging = until(held, @walk ++ up, &(&1.mode == :swing and &1.z < -1.2))
          bash.(swinging, "swing", @walk, "bash_rope")
        end,
        worn
      )
    end
  end

  # The yard with its start in front of one of the two.
  defp yard(x) do
    course = Playground.course("combat")
    %{course | starts: [{"yard", {x, 0.0, 2.5}} | List.keydelete(course.starts, "yard", 0)]}
  end

  defp arrows(player), do: Enum.filter(entities(player), &(&1.kind == "wyram:arrow"))

  defp loaded(player, others \\ []) do
    loaded? = &Enum.any?(&1.shown, fn it -> it.kind == :draw and it.data.part == 1.0 end)
    player |> until([kicking: true] ++ others, loaded?, 150) |> tick(others)
  end

  # The kinds of harm of the left and the right button.
  defp kinds([_, _] = kinds), do: kinds
  defp kinds(kind), do: [kind, kind]

  # Its place in the list that the client gets.
  defp weapon(id), do: Enum.find_index(PluginManager.weapons(), &(&1.id == "wyram:" <> id))

  defp gadget(id), do: Enum.find_index(PluginManager.gadgets(), &(&1.id == "wyram:" <> id))

  defp entities(player), do: Wyram.Entities.snapshots(:sys.get_state(player.owner).entities)
  defp draw(view), do: Enum.find(view.shown, &(&1.kind == :draw)).data

  # Stands so far from the heavy dummy, until a weapon that was just drawn is ready.
  defp rest_at(player, far, keys) do
    near = until(player, @walk ++ keys, &(dummy(player, "heavy").z - &1.z > -far))
    standing = until(near, keys, &(abs(Enum.at(&1.velocity, 2)) < 0.01))
    Enum.reduce(1..60, standing, fn _, player -> tick(player, keys) end)
  end

  # Aims at a dummy like a player and strikes. Finds the pose of this attack, and one hit that is at
  # least this much faster.
  defp strike(player, id, keys, others, name, speed, kind \\ :blunt) do
    others = if is_function(others), do: others, else: fn _ -> others end

    count = hits(player, id) + 1
    aim = aim(player, id)
    pressed = tick(player, &(aim.(&1) ++ keys ++ others.(&1)))
    released = tick(pressed, &(aim.(&1) ++ others.(&1)))
    "wyram:" <> shown = released.view.pose.id
    ^name = String.replace_suffix(shown, "_left", "")

    # What is thrown leaves the hand a moment later, and goes where the player looks then.
    after_it = if name =~ "throw", do: &(aim.(&1) ++ others.(&1)), else: others

    # A stomp lands on its way down.
    struck = until(released, after_it, fn _ -> hits(player, id) >= count end, 15)
    struck = Enum.reduce(1..10, struck, fn _, struck -> tick(struck, others) end)
    %{count: ^count, kind: ^kind, harm: harm, speed: gain} = struck(dummy(struck, id))
    IO.puts("  #{name}: harm #{Float.round(harm, 3)}, speed #{Float.round(gain, 2)}")
    true = harm > 0 and gain >= speed
    struck
  end

  defp aim(player, id) do
    fn view ->
      dummy = dummy(player, id)
      {dx, dy, dz} = {dummy.x - view.x, dummy.y - 0.3 - view.y, dummy.z - view.z}
      [yaw: :math.atan2(dx, -dz), pitch: :math.atan2(dy, :math.sqrt(dx * dx + dz * dz))]
    end
  end

  defp hit?(player, id), do: hits(player, id) > 0

  defp hits(player, id),
    do: Enum.find_value(dummy(player, id).shown, 0, &(&1.kind == :hit && &1.data.count))

  defp combinations do
    # A longer run-up to the first swing, with a trampoline and deep water beyond it.
    course = %Course{
      id: "run to dive",
      starts: [{"run", {2.5, 12.0, 10.5}}],
      boxes: [
        {0..4, 0..11, 0..12, "wyram:stone"},
        {0..4, 24..24, -11..-11, "wyram:wood"},
        {0..4, -1..-1, -40..-17, "wyram:trampoline"},
        {0..4, -16..-1, -90..-41, "wyram:water"}
      ]
    }

    play(course, "run", fn p ->
      running = until(p, @run, &(&1.z < 1 and &1.grounded))
      [_, _, speed] = running.view.velocity
      true = speed < -9
      jumped = until(running, @jump, &(up(&1) > 5))
      pitch = :math.atan2(24.5 - jumped.view.y, jumped.view.z + 10.5)

      swung =
        jumped
        |> tick([gadget_1: true, pitch: pitch] ++ @run)
        |> until(@run, &(&1.mode == :swing and &1.z < -13))

      released = tick(swung, @jump)
      :ready = rope(released.view).state

      released
      |> until(@run, &(&1.transition == :bounce and up(&1) > 0))
      |> until(@dive, &(height(&1) < -2 and match?(%{phase: :dive}, &1.action)))
    end)

    cliff = Playground.course("reel")

    course = %{
      cliff
      | id: "reel to swing",
        boxes:
          cliff.boxes ++
            [
              {0..4, 36..36, -20..-20, "wyram:wood"},
              {0..4, 39..39, -40..-40, "wyram:wood"}
            ]
    }

    play(course, "cliff", fn p ->
      top = finish("reel", p)
      free = tap(top)
      :ready = rope(free.view).state
      first = free |> until(@walk, &(&1.z < -6.5)) |> shoot_at(36.5, -19.5)
      swung = until(first, @walk, &(&1.mode == :swing and &1.z < -24))
      next = shoot_at(swung, 39.5, -39.5)
      true = next.hooks == swung.hooks + 2
      false = next.view.grounded
      [_, _, z] = rope(next.view).hook
      true = z < -38
      until(next, @walk, &(&1.mode == :swing and not &1.grounded))
    end)
  end
end

Wyram.Playground.Moves.run()
