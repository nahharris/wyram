defmodule Wyram.Web.SessionStore do
  @moduledoc """
  One store per page VM. Start it before the engine and keep it alive until
  the page ends. The browser supervisor ends the session with it
  (`Wyram.Web.Lifetime`), so a new empty table cannot silently replace it.
  """
  use GenServer

  @spec start_link(term()) :: GenServer.on_start()
  def start_link(options), do: GenServer.start_link(__MODULE__, options, name: __MODULE__)

  # Distant tiles probe many unloaded regions, most of them untouched.
  # A miss needs neither a round trip to the owner nor a new entry.
  @spec get(term()) :: term() | nil
  def get(key) do
    case :ets.lookup(__MODULE__, key) do
      [] -> nil
      [{_, value}] -> value
    end
  end

  @doc "Stores a value, or forgets the key for `nil`."
  @spec put(term(), term()) :: :ok
  def put(key, value), do: GenServer.call(__MODULE__, {:put, key, value})

  @impl true
  def init(_), do: {:ok, :ets.new(__MODULE__, [:named_table, :set, :protected])}

  @impl true
  def handle_call({:put, key, value}, _from, table) do
    if is_nil(value), do: :ets.delete(table, key), else: :ets.insert(table, {key, value})
    {:reply, :ok, table}
  end
end
