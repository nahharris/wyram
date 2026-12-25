Code.require_file("metrics.exs", __DIR__)
Code.require_file("world_run.exs", __DIR__)

defmodule Wyram.Bench.RouteSession do
  @moduledoc "Drive the real client and wait for settled frames on the versioned world route."
  alias Wyram.Bench.WorldRun
  alias Wyram.Engine.{Characters, ClientPort, Native}
  @tick 50
  @patience_ms 180_000
  @pitch -0.35

  def move(x, y, z) do
    :ok = ClientPort.teleport(x, y, z, 0.0, @pitch)
    Process.put(:flight, {Characters.snapshot().epoch, 1_000_000, WorldRun.grounded()})
  end

  def now, do: System.system_time(:microsecond) / 1000

  # The player hovers meanwhile, because gravity never waits.
  def wait_until_drawn(capture, phase, right? \\ fn _ -> true end) do
    wait_until_drawn(capture, phase, right?, now())
  end

  defp wait_until_drawn(capture, phase, right?, since) do
    steer(%{})
    Process.sleep(@tick)
    frame = last_frame(capture)

    cond do
      # Older frames may still show the previous phase.
      frame && frame["at_ms"] >= since && right?.(frame) && WorldRun.finished?(frame) ->
        :ok

      now() > since + @patience_ms ->
        raise "#{phase} never finished; last frame: #{inspect(frame)}"

      true ->
        wait_until_drawn(capture, phase, right?, since)
    end
  end

  # The client writes a few frames at a time, so this lags a little. The numbers come
  # from the times inside the frames.
  defp last_frame(capture) do
    with {:ok, %{size: size}} when size > 0 <- File.stat(capture),
         {:ok, file} <- :file.open(capture, [:read, :binary, :raw]) do
      from = max(0, size - 262_144)
      {:ok, bytes} = :file.pread(file, from, size - from)
      :ok = :file.close(file)

      # The last part is incomplete or empty, and so may be the first.
      case bytes |> String.split("\n") |> Enum.drop(-1) |> List.last() do
        nil -> nil
        line -> line |> Jason.decode() |> decoded()
      end
    else
      _ -> nil
    end
  end

  defp decoded({:ok, frame}), do: frame
  defp decoded(_), do: nil

  def hover_until(time) do
    if now() < time do
      steer(%{})
      Process.sleep(@tick)
      hover_until(time)
    end
  end

  def steer(controls) do
    {epoch, sequence, asked} = Process.get(:flight)
    asked = WorldRun.ask_to_fly(asked, Characters.snapshot().mode)
    Process.put(:flight, {epoch, sequence + 1, asked})

    %{
      "forward" => 0.0,
      "right" => 0.0,
      "yaw" => 0.0,
      "pitch" => @pitch,
      "running" => true,
      "jump" => false,
      "flight_request" => asked.requests
    }
    |> Map.merge(controls)
    |> Map.merge(%{"sequence" => sequence, "epoch" => epoch})
    |> Characters.input()
  end

  # The client writes the last frames while it closes.
  def wait_for_exit(client, deadline) do
    case Native.process_status(client) do
      {:ok, status} when is_integer(status) ->
        :ok

      {:ok, nil} ->
        if now() > deadline, do: raise("the game window did not close")
        Process.sleep(@tick)
        wait_for_exit(client, deadline)
    end
  end

  def client_pid do
    client = System.fetch_env!("WYRAM_CLIENT") |> String.to_charlist()
    port = Enum.find(Port.list(), &(Port.info(&1, :name) == {:name, client}))
    if is_nil(port), do: raise("the game window did not open")
    {:os_pid, pid} = Port.info(port, :os_pid)
    to_string(pid)
  end
end
