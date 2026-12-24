defmodule Wyram.Engine.PathsTest do
  # These tests change the environment of the whole system, so nothing may run beside them.
  use ExUnit.Case, async: false
  alias Wyram.Engine.Paths

  setup do
    before = System.get_env("WYRAM_DATA_DIR")
    on_exit(fn -> restore(before) end)
    {:ok, before: before}
  end

  test "tests never fall back to the player's own game data" do
    System.delete_env("WYRAM_DATA_DIR")
    assert_raise RuntimeError, ~r/WYRAM_DATA_DIR/, fn -> Paths.data_dir() end

    System.put_env("WYRAM_DATA_DIR", "")
    assert_raise RuntimeError, ~r/WYRAM_DATA_DIR/, fn -> Paths.data_dir() end
  end

  test "tests refuse a data folder outside the project, however it is written", %{before: before} do
    home = Path.join(System.get_env("LOCALAPPDATA") || System.user_home!(), "Wyram")

    for path <- [home, String.replace(home, "/", "\\"), Path.join(before, "../../../../../../..")] do
      System.put_env("WYRAM_DATA_DIR", path)
      assert_raise RuntimeError, ~r/WYRAM_DATA_DIR/, fn -> Paths.data_dir() end
    end
  end

  test "tests use an isolated folder inside the project", %{before: before} do
    assert Paths.data_dir() == before
  end

  defp restore(nil), do: System.delete_env("WYRAM_DATA_DIR")
  defp restore(value), do: System.put_env("WYRAM_DATA_DIR", value)
end
