import Config

config :logger, level: :info

# Every environment shares priv/native, so all of them use the same optimized build.
config :wyram_engine, Wyram.Engine.Native,
  path: "../../native/crates/wyram_nif",
  mode: :release

# Tests must never open the player's own worlds, plugins or settings.
if config_env() == :test do
  config :wyram_engine, data_must_be_inside: Path.expand("..", __DIR__)
end
