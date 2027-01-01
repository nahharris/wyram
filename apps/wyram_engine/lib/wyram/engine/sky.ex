defmodule Wyram.Engine.Sky do
  @moduledoc """
  Owns the world's time of day and answers what the sky is like above a place.

  Only the time is saved, beside a world that has edits; the weather follows from it.
  """
  use GenServer
  require Logger
  alias Wyram.Engine.{Atmosphere, Native, Weather, World, WorldSave}

  @hour 60
  @day 24 * @hour
  @morning 8 * @hour
  @save_every 60_000
  @changing "changing"
  @chosen %{
    "clear" => %{clouds: 0.15, rain: 0.0, storm: 0.0, fog: 0.0},
    "cloudy" => %{clouds: 0.75, rain: 0.0, storm: 0.0, fog: 0.0},
    "fog" => %{clouds: 0.5, rain: 0.0, storm: 0.0, fog: 1.0},
    "rain" => %{clouds: 1.0, rain: 0.8, storm: 0.0, fog: 0.0},
    "storm" => %{clouds: 1.0, rain: 1.0, storm: 1.0, fog: 0.0}
  }

  def start_link(options) do
    name = Keyword.get(options, :name, __MODULE__)
    GenServer.start_link(__MODULE__, options, if(name, do: [name: name], else: []))
  end

  @doc """
  Hour of the day, how fast it passes, and the weather and the air at a place.

  Weather and air change smoothly between the biomes of a realm and between realms. In the
  skies, the rain clouds of the land below stay where they are. `cloud_heights` are those of
  the rain clouds, the scattered ones and the veils.
  """
  def at({x, y, z}, server \\ __MODULE__), do: GenServer.call(server, {:at, {x, y, z}})

  @doc "Lets up to a day pass at once."
  @spec pass(number(), GenServer.server()) :: :ok | {:error, :invalid_time}
  def pass(hours, server \\ __MODULE__)

  def pass(hours, server) when is_number(hours) and hours >= 0 and hours <= 24,
    do: GenServer.call(server, {:pass, hours})

  def pass(_, _), do: {:error, :invalid_time}

  if Mix.env() != :prod do
    @doc "Waits until the day next reaches `hour`."
    @spec set_hour(number(), GenServer.server()) :: :ok | {:error, :invalid_time}
    def set_hour(hour, server \\ __MODULE__)

    def set_hour(hour, server) when is_number(hour) and hour >= 0 and hour < 24,
      do: GenServer.call(server, {:set_hour, hour})

    def set_hour(_, _), do: {:error, :invalid_time}
  end

  @doc "Keeps one weather everywhere until the game ends, or lets it change again."
  @spec set_weather(String.t(), GenServer.server()) :: :ok | {:error, :unknown_weather}
  def set_weather(name, server \\ __MODULE__) do
    if name == @changing or is_map_key(@chosen, name),
      do: GenServer.call(server, {:set_weather, name}),
      else: {:error, :unknown_weather}
  end

  @impl true
  def init(options) do
    # Stopping saves the time.
    Process.flag(:trap_exit, true)
    generation = Keyword.get_lazy(options, :generation, &World.generation/0)
    directory = Keyword.get_lazy(options, :directory, &World.directory/0)
    now = Keyword.get(options, :now, fn -> System.monotonic_time(:millisecond) end)
    Process.send_after(self(), :save, @save_every)

    {:ok,
     %{
       generation: generation,
       directory: directory,
       now: now,
       started: now.(),
       time: WorldSave.read_time(directory) || @morning,
       weather: @changing
     }}
  end

  @impl true
  def handle_call({:at, place}, _from, state) do
    sky = observe(state, place, time(state))
    {:reply, if(Map.has_key?(sky, :wind), do: shelter(sky, place), else: sky), state}
  end

  def handle_call(:snapshot, _from, state) do
    {:reply, {state.generation, time(state), state.weather}, state}
  end

  def handle_call({:pass, hours}, _from, state),
    do: {:reply, :ok, %{state | time: state.time + hours * @hour}}

  if Mix.env() != :prod do
    def handle_call({:set_hour, hour}, _from, state) do
      ahead = hour - hour(time(state))
      ahead = if ahead < 0, do: ahead + 24, else: ahead
      {:reply, :ok, %{state | time: state.time + ahead * @hour}}
    end
  end

  def handle_call({:set_weather, name}, _from, state),
    do: {:reply, :ok, %{state | weather: name}}

  def snapshot, do: GenServer.call(__MODULE__, :snapshot)
  def preset(name), do: @chosen[name]

  def packet(place) do
    {g, t, name} = snapshot()
    sky = observe(%{generation: g, weather: name}, place, t)

    if Map.get(g, :atmosphere),
      do: Map.merge(shelter(sky, place), Atmosphere.grid(g, place, t, @chosen[name])),
      else: sky
  end

  # Shelter changes at the observer, leaving regional currents unchanged.
  defp shelter(%{wind: [u, v, w]} = sky, {x, y, z}) do
    {x, y, z} = {floor(x), floor(y), floor(z)}
    speed = max(0.1, :math.sqrt(u * u + w * w))
    upwind = for d <- 1..4, do: {x - round(d * u / speed), y, z - round(d * w / speed), y + 1}
    {_, cells} = World.weather_snapshot([{x, y + 1, z, y + 16} | upwind])
    wall = Enum.any?(upwind, fn {a, b, c, _} -> Map.get(cells, {a, b, c}, 0) != 0 end)
    roof = Enum.any?(1..16, fn h -> Map.get(cells, {x, y + h, z}, 0) != 0 end)
    scale = if wall, do: 0.16, else: 1.0
    Map.merge(sky, %{wind: [u * scale, if(roof, do: 0.0, else: v), w * scale], sheltered: roof})
  end

  defp observe(state, place, time) do
    shares = shares(state.generation, place)
    air = shares |> weigh(state.generation.air) |> Weather.blend()

    sky =
      state
      |> weather(shares, place, time)
      |> Map.merge(%{
        biome: dominant(state.generation, shares),
        hour: hour(time),
        hours_per_second: 1 / @hour,
        weather: state.weather,
        haze: air.haze,
        tint: [air.red, air.green, air.blue],
        cloud_heights: state.generation.clouds
      })

    if Map.get(state.generation, :atmosphere) do
      Map.merge(sky, Atmosphere.at(state.generation, place, time, @chosen[state.weather]))
    else
      sky
    end
  end

  @impl true
  def handle_info(:save, state) do
    Process.send_after(self(), :save, @save_every)
    save(state)
    {:noreply, state}
  end

  def handle_info(_, state), do: {:noreply, state}

  @impl true
  def terminate(_reason, state), do: save(state)

  defp save(state) do
    with {:error, reason} <- WorldSave.write_time(state.directory, time(state)),
         do: Logger.error("The world's time is not saved: #{inspect(reason)}")
  end

  defp time(state), do: state.time + (state.now.() - state.started) / 1000
  defp hour(time), do: time / @hour - 24 * floor(time / @day)

  defp weather(%{weather: name}, _, _, _time) when is_map_key(@chosen, name),
    do: Weather.clouded(@chosen[name])

  defp weather(%{generation: %{skies: skies} = generation}, shares, place, time) do
    {x, _, z} = place
    arrival = time - x / 6 + 37 * :math.sin(z / 670)
    now = Enum.map(generation.weather, &Weather.at(&1, generation.seed, arrival))

    if skies != nil and in_skies?(skies.biomes, shares) do
      land =
        generation |> shares(put_elem(place, 1, skies.below)) |> weigh(now) |> Weather.blend()

      now
      |> Enum.zip_with(skies.biomes, &if(&2, do: Weather.above(&1, land), else: &1))
      |> then(&weigh(shares, &1))
      |> Weather.blend()
    else
      shares |> weigh(now) |> Weather.blend()
    end
  end

  defp in_skies?(biomes, shares),
    do: biomes |> Enum.zip(shares) |> Enum.any?(fn {sky, share} -> sky and share >= 0.001 end)

  # Use the weights already sampled for weather, even when weather is overridden.
  defp dominant(%{biome_names: names}, shares) do
    {_, index} = shares |> Enum.with_index() |> Enum.max_by(&elem(&1, 0))
    Enum.at(names, index)
  end

  defp dominant(_, _), do: nil

  defp weigh(shares, values),
    do: values |> Enum.zip(shares) |> Enum.reject(fn {_, weight} -> weight < 0.001 end)

  # How much each biome counts at a place.
  defp shares(%{resource: nil}, _place), do: [1.0]

  defp shares(%{resource: resource}, {x, y, z}),
    do: Native.air_at(resource, {floor(x), floor(y), floor(z)})
end
