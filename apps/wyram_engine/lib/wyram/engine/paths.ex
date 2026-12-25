defmodule Wyram.Engine.Paths do
  @moduledoc "User data and native executable locations."

  @doc """
  Where worlds, plugins and settings live: `WYRAM_DATA_DIR`, or the player's own folder.

  Tests never use the player's folder. There `WYRAM_DATA_DIR` must name a folder inside the
  project, and anything else raises before the engine opens a file.
  """
  def data_dir do
    configured = System.get_env("WYRAM_DATA_DIR")

    case Application.get_env(:wyram_engine, :data_must_be_inside) do
      nil ->
        configured || Path.join(System.get_env("LOCALAPPDATA") || System.user_home!(), "Wyram")

      project ->
        isolated!(configured, project)
    end
  end

  def client_executable do
    System.get_env("WYRAM_CLIENT") ||
      Path.expand("native/target/debug/wyram_client.exe", File.cwd!())
  end

  defp isolated!(configured, project) do
    if configured in [nil, ""] or not inside?(configured, project) do
      raise "tests must not open real game data: set WYRAM_DATA_DIR to a folder inside " <>
              "#{project}, such as .tools/data, or use mise run test"
    end

    configured
  end

  defp inside?(path, folder), do: List.starts_with?(parts(path), parts(folder))

  # Windows ignores case and accepts both separators.
  defp parts(path) do
    path = Path.expand(path)
    path = if match?({:win32, _}, :os.type()), do: String.downcase(path), else: path
    Path.split(path)
  end
end
