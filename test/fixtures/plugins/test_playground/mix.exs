defmodule TestPlayground.MixProject do
  use Mix.Project

  def project do
    [
      app: :test_playground,
      version: "0.1.0",
      elixir: "~> 1.20",
      compilers: [:wyram_prepare] ++ Mix.compilers() ++ [:wyram],
      wyram_plugin: TestPlayground,
      deps: [
        {:wyram_plugin_api, path: "../../../../apps/wyram_plugin_api"},
        {:wyram, path: "../../../../plugins/wyram", env: Mix.env()}
      ]
    ]
  end

  def application, do: [extra_applications: [:logger]]
end
