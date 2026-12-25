defmodule Wyram.Engine.Sky do
  @moduledoc """
  Owns the world's time of day and answers what the sky is like above a place.

  Only the time is saved, beside a world that has edits; the weather follows from it.
  """
  use GenServer
  require Logger
  alias Wyram.Engine.{Native, Weather, World, WorldSave}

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

  @doc "Hour of the day, how fast it passes, and the weather above a column of the world."
  def at({x, z}, server \\ __MODULE__), do: GenServer.call(server, {:at, {x, z}})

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
    time = time(state)

    sky =
      Map.merge(weather(state, place, time), %{
        hour: hour(time),
        hours_per_second: 1 / @hour,
        weather: state.weather
      })

    {:reply, sky, state}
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

  defp weather(%{weather: name}, _place, _time) when is_map_key(@chosen, name), do: @chosen[name]

  defp weather(%{generation: generation}, place, time) do
    generation
    |> weights(place)
    |> Enum.zip(generation.weather)
    |> Enum.reject(fn {weight, _} -> weight < 0.001 end)
    |> Enum.map(fn {weight, climate} -> {Weather.at(climate, generation.seed, time), weight} end)
    |> Weather.blend()
  end

  defp weights(%{resource: nil}, _place), do: [1.0]

  defp weights(%{resource: resource}, {x, z}) do
    {:ok, [%{weights: weights}]} = Native.sample_world(resource, [{floor(x), floor(z)}])
    weights
  end
end
