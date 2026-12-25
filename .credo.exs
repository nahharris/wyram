# Credo's own defaults, plus the development playground beside the engine's lib directory.
%{
  configs: [
    %{
      name: "default",
      files: %{
        included: ["test/", "apps/*/lib/", "apps/*/test/", "apps/*/playground/"],
        excluded: [~r"/_build/", ~r"/deps/"]
      }
    }
  ]
}
