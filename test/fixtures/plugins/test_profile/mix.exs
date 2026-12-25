defmodule TestProfile.MixProject do
  use Mix.Project

  # Lets the packaging test stop a build before it produces anything.
  if System.get_env("WYRAM_TEST_PROFILE_STOP") == "1", do: raise("stopped on request")

  def project do
    [
      app: :test_profile,
      version: "0.1.0",
      elixir: "~> 1.20",
      elixirc_paths: elixirc_paths(Mix.env()),
      compilers: [:wyram_prepare] ++ Mix.compilers() ++ [:wyram],
      wyram_plugin: TestProfile,
      deps: [{:wyram_plugin_api, path: "../../../../apps/wyram_plugin_api"}]
    ]
  end

  def application, do: [extra_applications: [:logger]]

  # Developer code lives in dev/. A production build never compiles it.
  defp elixirc_paths(:prod), do: ["lib", "prod"]
  defp elixirc_paths(_env), do: ["lib", "dev"]
end
