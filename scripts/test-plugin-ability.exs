# Plays the packaged test creature in the running engine: it jumps to a ceiling and crawls along it.
alias Wyram.Engine.{Characters, PluginManager, World}

true = PluginManager.plugin_versions() == %{"test_creature" => "0.1.0"}
rock = PluginManager.blocks()["test_creature:rock"]
ground = Enum.find(100..0//-1, &(World.get_block(0, &1, 0) == rock))

for x <- -1..6, z <- -1..1, do: {:ok, _} = World.set_block(x, ground + 3, z, rock)
:ok = Characters.teleport(0.5, ground + 1.5, 0.5, 0.0, 0.0)
Characters.connect()
epoch = Characters.snapshot().epoch

steer = fn sequence, jump ->
  Characters.input(%{
    "sequence" => sequence,
    "epoch" => epoch,
    "forward" => 0.0,
    "right" => if(jump, do: 1.0, else: 0.0),
    "yaw" => 0.0,
    "pitch" => 0.0,
    "running" => false,
    "jump" => jump,
    "jump_request" => if(jump, do: 1, else: 0)
  })

  Process.sleep(50)
  Characters.snapshot()
end

true = Enum.any?(1..40, &steer.(&1, false).grounded)
hanging = Enum.find(Stream.map(41..80, &steer.(&1, true)), &(&1.action != nil))
true = hanging != nil

# The body is 0.6 blocks tall, and the ceiling is two blocks above the ground. How many steps a wait
# covers depends on the computer.
up? = &(abs(Enum.at(&1.feet, 1) - (ground + 2.4)) < 0.001)
crawled = Enum.find(Stream.map(81..120, &steer.(&1, true)), &(&1.action == nil or up?.(&1)))
true = crawled.action.kind == :cling
true = hd(crawled.feet) > hd(hanging.feet)
IO.puts("Packaged plugin ability passed in the engine")
