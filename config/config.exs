import Config

config :logger, level: :info

# Every environment shares priv/native, so all of them use the same optimized build.
config :wyram_engine, Wyram.Engine.Native,
  path: "../../native/crates/wyram_nif",
  mode: :release
