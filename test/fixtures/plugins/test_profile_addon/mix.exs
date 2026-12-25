defmodule TestProfileAddon.MixProject do
  use Mix.Project

  def project do
    [
      app: :test_profile_addon,
      version: "0.1.0",
      elixir: "~> 1.20",
      compilers: [:wyram_prepare] ++ Mix.compilers() ++ [:wyram],
      wyram_plugin: TestProfileAddon,
      deps: [
        {:wyram_plugin_api, path: "../../../../apps/wyram_plugin_api"},
        {:test_profile, path: "../test_profile", env: Mix.env()}
      ]
    ]
  end

  def application, do: [extra_applications: [:logger]]
end
