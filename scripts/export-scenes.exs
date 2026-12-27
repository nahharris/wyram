# Writes what a client gets from the engine in each scene of `scenes.json`: every packet after its
# length, as on the wire. `compare-pictures.ps1` runs this in an empty world of the packed game.
alias Wyram.Engine.{
  ChunkStream,
  ChunkWire,
  ClientPort,
  DistantTerrain,
  DistantWire,
  Sky,
  World
}

defmodule Scenes do
  # The hour and the weather belong to the whole world, so they are read before the slow work.
  def hello(scene, layers) do
    %{"near" => near, "rings" => rings, "feet" => [x, y, z]} = scene
    true = rings >= DistantTerrain.least_rings(near)
    :ok = Sky.set_weather(scene["weather"])
    :ok = Sky.set_hour(scene["hour"])
    # Time stands still in a scene.
    sky = Map.merge(Sky.at({x, y + 1, z}), %{hour: scene["hour"], hours_per_second: 0.0})
    distant = %{near: near, shape: :ball, rings: rings, layers: layers}
    [ClientPort.hello(distant), Map.put(sky, :type, "sky")]
  end

  def export(%{"name" => name, "near" => near} = scene, hello, folder, bounds) do
    dig(scene["hollow"])
    [x, y, z] = scene["feet"]
    [cx, _, cz] = center = Enum.map([x, y + 1, z], &Integer.floor_div(floor(&1), 16))
    keys = ChunkStream.keys(List.to_tuple(center), bounds, near, :ball)
    {stream, []} = near |> DistantTerrain.new(scene["rings"]) |> DistantTerrain.move({cx, cz})

    ways = String.split(System.get_env("WYRAM_PICTURE_WAYS", ""), ",")

    for {way, detail} <- [{"full-detail", 22}, {"widest-detail", 44}], way in ways do
      start = System.monotonic_time(:millisecond)

      {fine, []} =
        stream
        |> DistantTerrain.resize(near, scene["rings"], detail)
        |> DistantTerrain.move({cx, cz})

      view = %{type: "view", distant: Map.put(hd(hello).distant, :detail, detail)}
      packets = tiles(fine)
      elapsed = System.monotonic_time(:millisecond) - start
      IO.puts("#{name} at #{detail}: #{length(fine.pending)} tiles in #{elapsed} ms")
      write(Path.join(folder, name <> ".detail-#{detail}.packets"), [view | packets])
    end

    tiles = tiles(stream)
    write(Path.join(folder, name <> ".packets"), hello ++ chunks(keys) ++ tiles)

    if scene["dig"] do
      dug = dig(scene["dig"])
      write(Path.join(folder, name <> ".dug.packets"), chunks(dug))
    end

    "#{name}: #{length(keys)} chunks, #{length(tiles)} packets of distant terrain"
  end

  def write(path, packets) do
    framed =
      for packet <- packets do
        bytes = if is_map(packet), do: Jason.encode!(packet), else: packet
        [<<IO.iodata_length(bytes)::32>>, bytes]
      end

    File.write!(path, framed)
  end

  def chunks(keys) do
    keys
    |> Enum.chunk_every(16)
    |> Enum.map(fn batch -> batch |> World.get_chunk_snapshots() |> ChunkWire.encode() end)
  end

  # Digs from the first to the last block of a box. Returns the chunks that changed.
  def dig(nil), do: []

  def dig([from, to]) do
    [xs, ys, zs] = Enum.zip_with(from, to, &Range.new/2)

    for x <- xs, y <- ys, z <- zs, uniq: true do
      {:ok, _} = World.set_block(x, y, z, 0)
      {Integer.floor_div(x, 16), Integer.floor_div(y, 16), Integer.floor_div(z, 16)}
    end
  end

  # The engine makes the tiles in the background and plans them by itself. They end in any order,
  # but two exports of a scene are the same.
  def tiles(stream, packets \\ [])

  def tiles(%{pending: [], tasks: tasks}, packets) when map_size(tasks) == 0,
    do: Enum.sort(packets)

  def tiles(stream, packets) do
    stream = DistantTerrain.dispatch(stream)

    receive do
      {ref, {:distant, _} = result} when is_reference(ref) ->
        {stream, tiles} = DistantTerrain.complete(stream, ref, result)
        tiles(stream, [IO.iodata_to_binary(DistantWire.encode(tiles)) | packets])

      {:DOWN, _, :process, _, reason} ->
        raise "Distant terrain is incomplete: #{inspect(reason)}"
    after
      60_000 -> raise "Distant terrain takes too long"
    end
  end
end

[definitions, folder | only] = System.argv()
# The pictures are drawn from the same list, whatever happens to the file meanwhile.
File.cp!(definitions, Path.join(folder, "scenes.json"))
bounds = World.generation().bounds
layers = bounds |> Tuple.to_list() |> Enum.map(&Integer.floor_div(&1, 16))

definitions
|> File.read!()
|> Jason.decode!()
|> Enum.filter(&(only == [] or &1["name"] in only))
|> Enum.map(&{&1, Scenes.hello(&1, layers)})
|> Task.async_stream(
  fn {scene, hello} -> Scenes.export(scene, hello, folder, bounds) end,
  max_concurrency: 4,
  timeout: :infinity
)
|> Enum.each(fn {:ok, line} -> IO.puts(line) end)
