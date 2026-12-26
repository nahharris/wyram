defmodule Wyram.Playground do
  @moduledoc """
  A flat world with a course for every move, for development only.

  To add a course, write a module in `courses/` with a `course/0` function and add it to
  the end of `@courses`. It then gets its own place in the playground, and tests can use
  it through `course/1` and `Wyram.Playground.Course.terrain/2`.

  `scripts/playground.ps1` gives the playground a data directory of its own, so it never
  shares a world with the normal game.
  """
  alias Wyram.Engine.{RegionSave, WorldSave}
  alias Wyram.Playground.{Course, Courses}

  # The order fixes where each course stands, so add new ones at the end.
  @courses [
    Courses.JumpGaps,
    Courses.Walls,
    Courses.LowTunnels,
    Courses.Track,
    Courses.Platforms,
    Courses.Ice,
    Courses.Edges,
    Courses.Pool,
    Courses.LavaPool,
    Courses.Dive,
    Courses.Bounce,
    Courses.Hook,
    Courses.Swing,
    Courses.Reel,
    Courses.Combat
  ]
  @name "playground"
  @gap 6
  @region_side 4

  @doc "The name of the playground's world."
  @spec world_name() :: String.t()
  def world_name, do: @name

  @doc "Every course, in its own coordinates."
  @spec courses() :: [Course.t()]
  def courses, do: Enum.map(@courses, & &1.course())

  @doc "One course in its own coordinates."
  @spec course(String.t()) :: Course.t()
  def course(id), do: find(courses(), id)

  @doc "Every course where it stands in the playground, side by side from left to right."
  @spec layout() :: [Course.t()]
  def layout do
    {placed, _} =
      Enum.map_reduce(courses(), 0, fn course, left ->
        first..last//_ = Course.width(course)
        {Course.move(course, {left - first, 0, 0}), left + last - first + 1 + @gap}
      end)

    placed
  end

  @doc """
  Makes an opened world ready to play, starting at the named course.

  A new world is built. An existing one keeps its edits, and is `:outdated` when the
  courses have changed since it was built.
  """
  @spec prepare(map(), String.t() | nil) :: :built | :kept | :outdated
  def prepare(world, start \\ nil) do
    if world.name != @name do
      raise ArgumentError,
            "the playground was made with blocks that are missing now; rebuild it with -Reset"
    end

    check!(world.directory)
    ids = &Map.fetch!(world.metadata.blocks, &1)
    {x, y, z} = Course.start(if(start, do: find(layout(), start), else: hd(layout())))
    generator = Course.ground({floor(x), floor(y), floor(z)}, ids)
    result = if world.saved, do: compare(world.directory), else: build(world.directory, ids)
    # The world opens only once this file exists, so an interrupted build starts over.
    :ok = WorldSave.write(world.directory, %{world.metadata | generator: generator})
    result
  end

  @doc """
  The registry of a game with the creatures of the courses, if this is the playground.

  They aren't saved, so they stand in their places again whenever it opens. A creature whose plugin
  is missing is left out.
  """
  @spec populate(map(), map()) :: map()
  def populate(registry, %{name: @name}) do
    placed =
      for %{creatures: creatures} <- layout(),
          {id, creature, position, yaw} <- creatures,
          %{} = definition <- [registry.content[{:character, creature}]],
          do: %{definition | id: id, position: position, yaw: yaw, pitch: 0.0}

    models = Enum.map(placed, & &1.model)
    poses = Enum.flat_map(placed, &Map.values(&1.poses))

    Map.merge(registry, %{
      placed: placed,
      character_models: add(registry, :character_models, :model, models),
      character_poses: add(registry, :character_poses, :pose, poses)
    })
  end

  def populate(registry, _world), do: registry

  defp add(registry, key, kind, ids) do
    known = Map.fetch!(registry, key)
    ids = Enum.uniq(ids) -- Enum.map(known, & &1.id)
    known ++ Enum.map(ids, &Map.fetch!(registry.content, {kind, &1}))
  end

  @doc "Deletes the playground in a directory of worlds, so that it is built again."
  @spec reset(Path.t()) :: :ok
  def reset(worlds) do
    directory = Path.join(worlds, @name)
    check!(directory)
    File.rm_rf!(directory)
    :ok
  end

  defp build(directory, ids) do
    File.rm_rf!(directory)
    :ok = RegionSave.write_atomic(marker(directory), fingerprint())

    layout()
    |> Course.changed_chunks(ids)
    |> Enum.group_by(fn {{cx, _, cz}, _} ->
      {Integer.floor_div(cx, @region_side), Integer.floor_div(cz, @region_side)}
    end)
    |> Enum.each(fn {region, chunks} ->
      chunks = Map.new(chunks, fn {key, data} -> {key, %{data: data, revision: 1}} end)
      save = %{chunks: chunks, pending: [], clean: true}
      :ok = RegionSave.write(RegionSave.path(directory, region), save)
    end)

    :built
  end

  defp compare(directory),
    do: if(File.read!(marker(directory)) == fingerprint(), do: :kept, else: :outdated)

  # Only a directory that this module made may be changed or deleted.
  defp check!(directory) do
    if File.exists?(directory) and not File.exists?(marker(directory)),
      do: raise(ArgumentError, "#{directory} is not a playground, so it is left alone")
  end

  # Records which courses the world was built from.
  defp marker(directory), do: Path.join(directory, "courses")

  defp fingerprint do
    layout()
    |> Enum.map(& &1.boxes)
    |> :erlang.term_to_binary([:deterministic])
    |> then(&:crypto.hash(:sha256, &1))
    |> Base.encode16(case: :lower)
  end

  defp find(courses, id) do
    Enum.find(courses, &(&1.id == id)) ||
      raise ArgumentError,
            "there is no course #{inspect(id)}; choose from #{Enum.map_join(courses, ", ", & &1.id)}"
  end
end
