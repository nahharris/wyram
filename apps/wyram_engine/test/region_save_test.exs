defmodule Wyram.Engine.RegionSaveTest do
  use ExUnit.Case, async: true
  alias Wyram.Engine.RegionSave

  @moduletag :tmp_dir

  defp chunk(revision, byte), do: %{revision: revision, data: :binary.copy(<<byte, 0>>, 4096)}

  test "a region file restores chunks, pending liquids and how it was closed", %{tmp_dir: dir} do
    path = Path.join(dir, "regions/r.-1.2.bin")

    save = %{
      chunks: %{{-4, -12, 8} => chunk(3, 7), {-1, 19, 11} => chunk(1, 9)},
      pending: [{-60, 4, 130}],
      clean: true
    }

    assert {:ok, nil} = RegionSave.read(path)
    assert :ok = RegionSave.write(path, save)
    assert {:ok, ^save} = RegionSave.read(path)
    assert File.ls!(Path.dirname(path)) == ["r.-1.2.bin"]
    assert File.stat!(path).size < 1_000
  end

  test "a chunk of a single block is saved as full data, which every version reads", %{
    tmp_dir: dir
  } do
    path = Path.join(dir, "r.0.0.bin")
    save = %{chunks: %{{0, 1, 0} => %{data: <<7, 0>>, revision: 1}}, pending: [], clean: true}
    :ok = RegionSave.write(path, save)
    assert {:ok, %{chunks: %{{0, 1, 0} => saved}}} = RegionSave.read(path)
    assert saved == chunk(1, 7)
  end

  test "a damaged region file is reported instead of being treated as empty", %{tmp_dir: dir} do
    path = Path.join(dir, "r.0.0.bin")
    :ok = RegionSave.write(path, %{chunks: %{{0, 0, 0} => chunk(1, 1)}, pending: [], clean: true})
    <<head::binary-size(20), _::binary>> = File.read!(path)

    for bytes <- [head, "", "not a region", :erlang.term_to_binary({:wyram_region, 1, %{}})] do
      File.write!(path, bytes)
      assert {:error, :invalid_region_save} = RegionSave.read(path)
    end
  end

  test "a saved chunk that ends within a byte is refused", %{tmp_dir: dir} do
    path = Path.join(dir, "r.0.0.bin")
    data = <<0::size(65_535)>>
    save = %{chunks: %{{0, 0, 0} => %{data: data, revision: 1}}, pending: [], clean: true}
    File.write!(path, :erlang.term_to_binary({:wyram_region, 1, save}))
    assert {:error, :invalid_region_save} = RegionSave.read(path)
  end
end
