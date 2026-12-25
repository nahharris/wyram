defmodule Wyram.Web.MixProject do
  use Mix.Project

  def project do
    [
      app: :wyram_web,
      version: "0.1.0",
      elixir: "~> 1.20",
      elixirc_paths: ["lib", Path.expand("../session/lib", __DIR__), "_build/engine"],
      deps: [
        {:popcorn, "1.0.2"},
        {:jason, "1.4.5"},
        {:wyram_plugin_api, path: "../../apps/wyram_plugin_api"},
        {:wyram, path: "../../plugins/wyram"}
      ]
    ]
  end

  def application do
    [mod: {Wyram.Engine.Application, []}, extra_applications: [:logger, :crypto]]
  end
end
