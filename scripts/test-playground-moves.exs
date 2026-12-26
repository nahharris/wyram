# Runs inside the packaged playground. Use the game's character owner and issue one
# client packet per tick. Only the clock is manual, as in characters_test.exs.
defmodule Wyram.Playground.Moves do
  alias Wyram.Character.{Hit, State}
  alias Wyram.Engine.{Characters, Collision, PluginManager}
  alias Wyram.Playground
  alias Wyram.Playground.Course

  @walk [forward: 1.0]
  @run [forward: 1.0, running: true]
  @jump [jump: true] ++ @run
  @crawl [forward: 1.0, crawling: true]
  @dive [pitch: -1.2] ++ @run

  def run do
    for course <- Playground.courses() do
      play(course, start(course.id), &finish(course.id, &1))
    end

    combinations()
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

  defp play(course, start, route) do
    IO.puts("Playing #{course.id} from #{start}")
    blocks = PluginManager.blocks()
    chunks = Course.terrain(course, &Map.fetch!(blocks, &1))
    tables = PluginManager.collision()
    collision = &Collision.sweep(chunks, &1, tables)
    player = Enum.find(PluginManager.character_definitions(), &(&1.id == "player"))
    dwarf = %{player | position: Course.start(course, start)}

    # Its creatures, where the course has them instead of the whole playground.
    placed = Map.new(PluginManager.placed(), &{&1.id, &1})
    others = for {id, _, at, _} <- course.creatures, do: %{Map.fetch!(placed, id) | position: at}
    definitions = [dwarf | others]

    {:ok, owner} =
      Characters.start_link(
        name: nil,
        tick: false,
        definitions: definitions,
        collision: collision
      )

    try do
      Characters.connect(owner)

      first = %{
        owner: owner,
        view: Characters.snapshot(owner),
        jump: false,
        hook: false,
        roll: false,
        jumps: 0,
        hooks: 0,
        rolls: 0
      }

      route.(until(first, [], & &1.grounded))
    after
      GenServer.stop(owner)
    end
  end

  defp tick(player, keys) do
    keys = if is_function(keys), do: keys.(player.view), else: keys
    jump = Keyword.get(keys, :jump, false)
    hook = Keyword.get(keys, :hook, false)
    roll = Keyword.get(keys, :rolling, false)
    jumps = player.jumps + if(jump and not player.jump, do: 1, else: 0)
    hooks = player.hooks + if(hook and not player.hook, do: 1, else: 0)
    rolls = player.rolls + if(roll and not player.roll, do: 1, else: 0)
    sequence = player.view.input_sequence + 1

    packet = %{
      "sequence" => sequence,
      "epoch" => player.view.epoch,
      "forward" => 0.0,
      "right" => 0.0,
      "yaw" => 0.0,
      "pitch" => 0.0,
      "jump" => jump,
      "jump_request" => jumps,
      "hook" => hook,
      "hook_request" => hooks,
      "roll_request" => rolls,
      "running" => false
    }

    Characters.input(
      Map.merge(packet, Map.new(keys, fn {k, v} -> {Atom.to_string(k), v} end)),
      player.owner
    )

    send(player.owner, :tick)
    %{input_sequence: ^sequence, unavailable: false} = view = Characters.snapshot(player.owner)
    player = %{player | view: view, jump: jump, hook: hook, roll: roll}
    %{player | jumps: jumps, hooks: hooks, rolls: rolls}
  end

  defp until(player, keys, done?, limit \\ 400)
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
    shot = tick(player, hook: true)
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

    5 = last.hooks

    last
    |> tick(jump: true, forward: 1.0)
    |> until(@walk, &(&1.grounded and height(&1) == 14 and &1.z < -105))
  end

  defp finish("reel", player) do
    player
    |> shoot_at(23.7, 0)
    |> until([reeling: true] ++ @walk, &hanging?/1)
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

  defp shoot(p, pitch) do
    p |> tick(hook: true, pitch: pitch) |> until([], &(rope(&1).state == :attached), 40)
  end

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
        |> tick([hook: true, pitch: pitch] ++ @run)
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
      free = until(top, [hook: true], &(rope(&1).state == :ready))
      first = free |> until(@walk, &(&1.z < -6.5)) |> shoot_at(36.5, -19.5)
      swung = until(first, @walk, &(&1.mode == :swing and &1.z < -24))
      next = shoot_at(swung, 39.5, -39.5)
      true = next.hooks == swung.hooks + 1
      false = next.view.grounded
      [_, _, z] = rope(next.view).hook
      true = z < -38
      until(next, @walk, &(&1.mode == :swing and not &1.grounded))
    end)
  end
end

Wyram.Playground.Moves.run()
