defmodule Wyram.Engine.Play do
  @moduledoc """
  Hands the play input of a development session to the client and keeps what becomes of it.

  The client decides who holds the controls. A person can take them there at any moment, so this process
  never answers for the client. It forwards a request, waits for the first report and collects the rest.
  """
  use GenServer
  alias Wyram.Engine.{ClientPort, Paths, Trace}

  @kept 16
  # The control socket gives up after 5 seconds.
  @patience 4_000

  def start_link(_), do: GenServer.start_link(__MODULE__, [], name: __MODULE__)

  @doc "Send one command of the actor and return the first answer of the client."
  def request(actor, command) do
    GenServer.call(__MODULE__, {:request, actor, command}, @patience)
  catch
    :exit, {:timeout, _} -> %{ok: false, error: "client_timeout"}
  end

  @doc "What became of a script."
  def status(id), do: GenServer.call(__MODULE__, {:status, id})

  @doc "What the client reports. Called by the owner of its connection."
  def report(packet), do: GenServer.cast(__MODULE__, {:report, packet})

  @impl true
  def init(_), do: {:ok, %{next: 1, waiting: %{}, scripts: %{}}}

  @impl true
  def handle_call({:request, actor, command}, from, state) do
    id = state.next
    pictures = Path.join([Paths.data_dir(), "pictures", "play-#{id}"])
    packet = Map.merge(command, %{"type" => "play", "request" => id, "pictures" => pictures})

    if ClientPort.play(packet) == :ok do
      waiting = Map.put(state.waiting, id, {from, actor, command["command"]})
      {:noreply, %{state | next: id + 1, waiting: waiting}}
    else
      {:reply, %{ok: false, error: "client_unavailable"}, state}
    end
  end

  def handle_call({:status, id}, _from, state) do
    case state.scripts do
      %{^id => script} -> {:reply, Map.merge(%{ok: true, script: id}, script), state}
      _ -> {:reply, %{ok: false, error: "unknown_script"}, state}
    end
  end

  @impl true
  def handle_cast({:report, %{"request" => id, "outcome" => outcome} = report}, state) do
    {waiting, rest} = Map.pop(state.waiting, id)
    state = %{state | waiting: rest}
    {:noreply, state |> answer(waiting, id, outcome, report) |> follow(id, outcome, report)}
  end

  def handle_cast({:report, _}, state), do: {:noreply, state}

  defp answer(state, nil, _, _, _), do: state

  defp answer(state, {from, actor, command}, id, outcome, report) do
    ok = outcome != "refused"

    Trace.record(%{
      kind: :play,
      actor: actor,
      op: command,
      script: id,
      outcome: outcome,
      input: report["input"],
      ok: ok
    })

    reply = %{ok: ok, turn: report["turn"], error: report["reason"]}
    reply = if outcome == "started", do: Map.put(reply, :script, id), else: reply
    GenServer.reply(from, Map.reject(reply, fn {_, value} -> value == nil end))
    state
  end

  defp follow(state, id, "started", report) do
    script = %{state: "running", first_input: report["input"], pictures: []}
    scripts = state.scripts |> Map.put(id, script) |> Map.delete(id - @kept)

    %{state | scripts: scripts}
  end

  defp follow(state, id, outcome, report) when is_map_key(state.scripts, id) do
    update_in(state.scripts[id], fn script ->
      case outcome do
        "picture" ->
          %{script | pictures: script.pictures ++ [report["picture"]]}

        "picture_failed" ->
          %{script | pictures: script.pictures ++ [%{error: report["reason"]}]}

        outcome when outcome in ~w(finished interrupted) ->
          finish(script, id, outcome, report)

        _ ->
          script
      end
    end)
  end

  defp follow(state, _, _, _), do: state

  defp finish(script, id, outcome, report) do
    Trace.record(%{
      kind: :play_end,
      script: id,
      outcome: outcome,
      reason: report["reason"],
      input: report["input"]
    })

    Map.merge(script, %{state: outcome, reason: report["reason"], last_input: report["input"]})
  end
end
