# Builds or checks the playground before the game opens it. See scripts/playground.ps1.
alias Wyram.Engine.{Paths, PluginManager}
alias Wyram.Playground

{options, _, []} = OptionParser.parse(System.argv(), strict: [course: :string, reset: :boolean])
worlds = Path.join(Paths.data_dir(), "worlds")
plugins = Path.join(Paths.data_dir(), "plugins")

try do
  if options[:reset], do: Playground.reset(worlds)

  {:ok, %{world: world}} =
    PluginManager.init(directory: plugins, worlds: worlds, world: Playground.world_name())

  case Playground.prepare(world, options[:course]) do
    :built ->
      IO.puts("Built the playground in #{world.directory}")

    :kept ->
      IO.puts("Opening the playground with your edits. Add -Reset to restore it.")

    :outdated ->
      IO.puts("The courses have changed since this playground was built. Add -Reset to get them.")
  end
rescue
  error in ArgumentError ->
    IO.puts(:stderr, "Playground: #{Exception.message(error)}")
    System.halt(1)
end
