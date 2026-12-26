defmodule Wyram.ShapeContractsTest do
  use ExUnit.Case, async: false

  alias Wyram.Capability.{Collision, Geometry}
  alias Wyram.Plugin.{Compiler, Descriptor, SourceLocation}
  alias Wyram.Plugin.Providers.Geometry, as: Provider
  alias Wyram.Shape.{Layer, Spray}

  defmodule Project do
    def project, do: Process.get(:shape_test_project)
  end

  @context %{source: %SourceLocation{file: "shapes.ex", line: 1}}

  test "sprays have no settings and layers measure 1 to 7 eighths" do
    assert {:ok, %{geometry: %{primitive: :spray}}} = lower(%Spray{})

    for height <- 1..7 do
      assert {:ok, %{geometry: geometry}} = lower(%Layer{height: height})
      assert geometry == %{primitive: :layer, height: height}
      assert Descriptor.valid_field?(:geometry, geometry)
    end

    for height <- [nil, 0, 8, -1, 2.0, "2"] do
      assert {:error, [error]} = lower(%Layer{height: height})
      assert error.message =~ "layer height"
      refute Descriptor.valid_field?(:geometry, %{primitive: :layer, height: height})
    end

    assert {:error, [_]} = lower(Map.put(%Spray{}, :height, 2))
    assert {:error, [_]} = lower(Map.put(%Layer{height: 2}, :width, 2))
    refute Descriptor.valid_field?(:geometry, %{primitive: :spray, height: 2})
    refute Descriptor.valid_field?(:geometry, %{primitive: :layer})
  end

  test "ground cover is a cutout without height or solid collision" do
    %{shape: {:one_of, shapes}} = Provider.config_schema()
    assert Wyram.Shape.GroundCover in shapes
    shape = "%Wyram.Shape.GroundCover{}"
    cover = compile!(shape, ":none")
    assert cover.geometry == %{primitive: :ground_cover}
    assert Descriptor.valid?(cover)
    refute Descriptor.valid?(%{cover | collision: %{primitive: :cube}})
    refute Descriptor.valid_field?(:geometry, %{primitive: :ground_cover, height: 1})
    assert refused(shape, nil) =~ "Collision{shape: :none}"
    glass = "%Wyram.Capability.Material{color: {1, 2, 3}, mode: :blended, opacity: 90}"
    assert refused(shape, ":none", glass) =~ "opaque or emissive"
  end

  test "a layer is solid at its own height and a spray lets bodies through" do
    assert %{geometry: %{primitive: :layer, height: 7}, collision: %{primitive: :layer}} =
             compile!("%Wyram.Shape.Layer{height: 7}", nil)

    assert %{collision: %{primitive: :layer}} =
             compile!("%Wyram.Shape.Layer{height: 2}", "%Wyram.Shape.Cube{}")

    assert %{geometry: %{primitive: :spray}, collision: %{primitive: :none}} =
             compile!("%Wyram.Shape.Spray{}", ":none")
  end

  test "a shape with the wrong collision or material is refused with the reason" do
    assert refused("%Wyram.Shape.Layer{height: 2}", ":none") =~ "layer geometry requires solid"
    assert refused("%Wyram.Shape.Spray{}", nil) =~ "Collision{shape: :none}"

    glass = "%Wyram.Capability.Material{color: {1, 2, 3}, mode: :blended, opacity: 90}"
    assert refused("%Wyram.Shape.Spray{}", ":none", glass) =~ "opaque or emissive"

    # Catalogs reach the engine compiled, so it checks the same.
    spray = compile!("%Wyram.Shape.Spray{}", ":none")
    layer = compile!("%Wyram.Shape.Layer{height: 2}", nil)
    assert Descriptor.valid?(spray) and Descriptor.valid?(layer)
    refute Descriptor.valid?(%{spray | collision: %{primitive: :cube}})
    refute Descriptor.valid?(%{layer | collision: %{primitive: :cube}})
    refute Descriptor.valid?(%{layer | collision: %{primitive: :none}})
    refute Descriptor.valid?(%{layer | geometry: %{primitive: :cube}})
    liquid = %{flow_ms: 200, max_level: 7}
    refute Descriptor.valid?(Map.put(spray, :liquid, liquid))
  end

  defp lower(shape), do: Provider.lower(%Geometry{shape: shape}, @context)

  defp refused(shape, collision, material \\ nil) do
    assert {:error, [error | _]} = compile(shape, collision, material)
    error.message
  end

  defp compile!(shape, collision) do
    assert {:ok, %{catalog: %{blocks: [block]}}} = compile(shape, collision, nil)
    block.descriptor
  end

  defp compile(shape, collision, material) do
    capabilities =
      ["%#{inspect(Geometry)}{shape: #{shape}}"] ++
        if(collision, do: ["%#{inspect(Collision)}{shape: #{collision}}"], else: []) ++
        List.wrap(material)

    source = """
    defmodule ShapeTest do
      use Wyram.Plugin
      defblock Thing do
        #{Enum.map_join(capabilities, "\n    ", &"capability #{&1}")}
      end
    end
    """

    directory = Path.join(System.tmp_dir!(), "wyram-shape-#{System.unique_integer([:positive])}")
    File.mkdir_p!(directory)
    on_exit(fn -> File.rm_rf!(directory) end)

    Process.put(:shape_test_project,
      app: :shape_test,
      version: "0.1.0",
      wyram_plugin: ShapeTest,
      deps: []
    )

    Mix.Project.push(Project)
    previous = Code.compiler_options(ignore_module_conflict: true)

    try do
      for {module, bytes} <- Code.compile_string(source, "shapes.ex"),
          do: File.write!(Path.join(directory, Atom.to_string(module) <> ".beam"), bytes)

      Compiler.compile_entry(ShapeTest,
        catalog_path: Path.join(directory, "catalog.term"),
        compile_path: directory,
        dependencies: %{}
      )
    after
      Code.compiler_options(previous)
      Mix.Project.pop()
    end
  end
end
