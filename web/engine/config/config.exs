import Config

# The validated lookup tables replace the plugin compiler's intermediate artifact.
config :popcorn, exclude_priv: [{:wyram, "wyram/catalog.term"}]
