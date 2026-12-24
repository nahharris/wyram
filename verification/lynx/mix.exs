defmodule WyramVerification.MixProject do
  use Mix.Project

  def project do
    [
      app: :wyram_verification,
      version: "0.1.0",
      elixir: "~> 1.20.4",
      deps: [{:lynx, "0.4.0"}]
    ]
  end
end
