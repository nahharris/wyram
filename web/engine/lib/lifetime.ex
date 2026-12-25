defmodule Wyram.Web.Lifetime do
  @moduledoc """
  Which processes a page's world cannot outlive.

  The desktop engine restarts any crashed process and reads the world back from disk. A page
  keeps the world in two places that nothing can read back: the session store and the Wasm
  instance behind `Wyram.Web.Core`. It also has one client, which has already received its
  catalog and cannot take another. The session ends with any of these. Every other process
  restarts as on desktop and finds the store as it left it.
  """

  @doc """
  Starts `children` in order under one supervisor. It shuts down when a child whose id is in
  `fatal` stops for any reason, and when another child fails more often than a supervisor
  allows by default. The page then reports that the world stopped.
  """
  @spec start_link([Supervisor.child_spec() | module() | {module(), term()}], [term()]) ::
          Supervisor.on_start()
  def start_link(children, fatal) do
    children = Enum.map(children, &Supervisor.child_spec(&1, []))

    case fatal -- Enum.map(children, & &1.id) do
      [] -> :ok
      unknown -> raise ArgumentError, "no child to end the session with: #{inspect(unknown)}"
    end

    children
    |> Enum.map(fn child ->
      if child.id in fatal,
        do: Map.merge(child, %{restart: :temporary, significant: true}),
        else: child
    end)
    |> Supervisor.start_link(strategy: :one_for_one, auto_shutdown: :any_significant)
  end
end
