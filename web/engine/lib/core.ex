defmodule Wyram.Web.Core do
  @moduledoc """
  One outstanding call into this session's Wasm instance. Region, streaming and simulation
  processes wait for their own batch. The renderer never waits for the bridge.
  """
  use GenServer

  @spec start_link(term()) :: GenServer.on_start()
  def start_link(_), do: GenServer.start_link(__MODULE__, nil, name: __MODULE__)

  # The generated Native functions specify each operation's argument and result types.
  @spec invoke(String.t(), [term()]) :: term()
  def invoke(op, args) do
    GenServer.call(__MODULE__, {op, :erlang.term_to_binary(args)}, :infinity)
    |> :erlang.binary_to_term()
  end

  @impl true
  def init(nil), do: {:ok, nil}

  @impl true
  def handle_call({op, args}, _from, state) do
    result =
      Popcorn.JS.run!("({op, args}) => self.invoke(op, args)", %{op: op, args: args},
        timeout: 60_000
      )

    {:reply, result, state}
  end
end
