defmodule Wyram.Engine.Native do
  @moduledoc "Packed voxel operations implemented in Rust."
  use Rustler, otp_app: :wyram_engine, crate: :wyram_nif
  alias Wyram.Engine.Surfaces

  # On Windows, Rustler misses changes in the crates that the NIF crate uses and keeps an old build.
  for file <-
        Path.wildcard(Path.expand("../../../../../native/crates/wyram_core/**/*.rs", __DIR__)),
      do: @external_resource(file)

  # On Windows, Rustler watches only the library's own crate. Without this, the game would
  # quietly keep an old library after a change in another crate that it is made of.
  @external_resource "../../native/Cargo.lock"
  @external_resource "../../native/crates/wyram_core/Cargo.toml"
  for source <- Path.wildcard("../../native/crates/wyram_core/src/**/*.rs") do
    @external_resource source
  end

  @spec generate_chunk(
          non_neg_integer(),
          integer(),
          integer(),
          integer(),
          non_neg_integer(),
          non_neg_integer(),
          non_neg_integer()
        ) :: binary()
  def generate_chunk(_seed, _cx, _cy, _cz, _surface, _soil, _rock),
    do: :erlang.nif_error(:nif_not_loaded)

  @spec read_block(binary(), non_neg_integer(), non_neg_integer(), non_neg_integer()) ::
          {:ok, non_neg_integer()} | {:error, String.t()}
  def read_block(_data, _x, _y, _z), do: :erlang.nif_error(:nif_not_loaded)

  @spec write_block(
          binary(),
          non_neg_integer(),
          non_neg_integer(),
          non_neg_integer(),
          non_neg_integer()
        ) ::
          {:ok, binary()} | {:error, String.t()}
  def write_block(_data, _x, _y, _z, _id), do: :erlang.nif_error(:nif_not_loaded)

  def compile_generator(_seed, _settings), do: :erlang.nif_error(:nif_not_loaded)
  def generate_world_chunks(_resource, _keys), do: :erlang.nif_error(:nif_not_loaded)
  def sample_world(_resource, _positions), do: :erlang.nif_error(:nif_not_loaded)

  @doc "How much the weather and the air of each biome count at a place. The weights add up to 1."
  @spec air_at(reference(), {integer(), integer(), integer()}) :: [float()]
  def air_at(_resource, _position), do: :erlang.nif_error(:nif_not_loaded)
  @doc "`submerged` holds the handles of submerged blocks, each with that of its liquid."
  def distant_tiles(_resource, _cell, _keys, _edits, _submerged),
    do: :erlang.nif_error(:nif_not_loaded)

  def structure_anchors(_resource, _min, _max), do: :erlang.nif_error(:nif_not_loaded)

  @doc """
  The rooms of the underworld in an area, and where ways down to them begin. `sealed` tells
  which ones have rock on every side.
  """
  def cave_rooms(_resource, _min, _max), do: :erlang.nif_error(:nif_not_loaded)

  def generator_spawn(_resource), do: :erlang.nif_error(:nif_not_loaded)
  def surface_heights(_resource, _positions), do: :erlang.nif_error(:nif_not_loaded)

  def read_blocks(_data, _positions), do: :erlang.nif_error(:nif_not_loaded)
  def compare_write_blocks(_data, _edits), do: :erlang.nif_error(:nif_not_loaded)
  def liquid_positions(_data, _ids), do: :erlang.nif_error(:nif_not_loaded)

  @doc """
  How deep bodies are in liquid: nil, or the handle of the liquid's source and the depth in blocks.

  `fills` lists `{block, source, part}` for each liquid block, with the part of its cell that it fills.
  """
  @spec immerse_bodies(
          [{{integer(), integer(), integer()}, binary()}],
          [{Wyram.Character.State.vector(), number(), number()}],
          [{pos_integer(), pos_integer(), float()}]
        ) :: {:ok, [{pos_integer(), float()} | nil]} | {:error, String.t()}
  def immerse_bodies(_chunks, _bodies, _fills), do: :erlang.nif_error(:nif_not_loaded)

  @doc """
  Moves bodies and looks along lines through packed chunks in one batch. `surfaces` says what the
  sides of blocks feel like; see `Wyram.Engine.Surfaces`. Blocks that it leaves out have ordinary sides.
  """
  @spec sweep_bodies(
          [{{integer(), integer(), integer()}, binary()}],
          [Wyram.Character.State.query()],
          [non_neg_integer()],
          Surfaces.table(),
          [{pos_integer(), pos_integer(), [pos_integer()]}]
        ) :: {:ok, [Wyram.Character.State.result()]} | {:error, String.t()}
  def sweep_bodies(chunks, queries, noncolliding \\ [], surfaces \\ %{}, connecting \\ []) do
    with {:ok, results} <- sweep_packed(chunks, queries, noncolliding, connecting) do
      {:ok,
       Enum.map(results, fn
         {position, blocked, unavailable, {x, y, z}} ->
           touched =
             {Surfaces.touch(x, surfaces), Surfaces.touch(y, surfaces),
              Surfaces.touch(z, surfaces)}

           {position, blocked, unavailable, touched}

         {_position, nil, _unavailable} = missed ->
           missed

         {position, {block, side, cell}, unavailable} ->
           {position, {Surfaces.touch({block, side, 0.0}, surfaces), cell}, unavailable}
       end)}
    end
  end

  @doc false
  def sweep_packed(_chunks, _queries, _noncolliding, _connecting),
    do: :erlang.nif_error(:nif_not_loaded)

  @doc "Requests 1 ms OS timers until the returned reference is garbage collected."
  @spec raise_timer_resolution() :: reference()
  def raise_timer_resolution, do: :erlang.nif_error(:nif_not_loaded)

  @doc """
  Lets this OS process go before background work, one step above other programs, until it ends.

  Windows prefers only the active window. A game that shares a busy computer would freeze without this:
  the engine has no window at all, and the client loses its own preference behind another window.
  """
  @spec prefer_process(non_neg_integer()) :: {:ok, {}} | {:error, String.t()}
  def prefer_process(_pid), do: :erlang.nif_error(:nif_not_loaded)

  @spec watch_process(non_neg_integer()) :: {:ok, reference()} | {:error, String.t()}
  def watch_process(_pid), do: :erlang.nif_error(:nif_not_loaded)
  @spec process_status(reference()) :: {:ok, nil | non_neg_integer()} | {:error, String.t()}
  def process_status(_watch), do: :erlang.nif_error(:nif_not_loaded)
end
