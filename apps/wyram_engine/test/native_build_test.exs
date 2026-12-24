defmodule Wyram.Engine.NativeBuildTest do
  use ExUnit.Case, async: true
  alias Wyram.Engine.Native

  test "a change in any Rust source of the library makes it compile again" do
    watched =
      for {:external_resource, files} <- Native.__info__(:attributes), file <- files, do: file

    native = Path.expand("../../../native", __DIR__)
    crates = "crates/{wyram_core,wyram_nif}"

    needed =
      for pattern <- ["Cargo.lock", "#{crates}/Cargo.toml", "#{crates}/src/**/*.rs"],
          file <- Path.wildcard(Path.join(native, pattern)),
          do: "../../native/" <> Path.relative_to(file, native)

    assert "../../native/crates/wyram_core/src/worldgen/mod.rs" in needed
    assert needed -- watched == []
  end
end
