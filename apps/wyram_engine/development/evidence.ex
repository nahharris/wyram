defmodule Wyram.Engine.Evidence do
  @moduledoc """
  Session queries join recorded facts only. The chunk coordinate and exact
  revision identify an edit. A delayed GPU receipt identifies a frame by its
  issue number. Neither query assumes the latest sample is the right one.
  """
  alias Wyram.Engine.Trace

  @window 2 * 1024 * 1024

  def committed(key, revision) do
    Trace.record(%{
      kind: :region_edit,
      chunk: Tuple.to_list(key),
      revision: revision,
      owner: inspect(self())
    })
  end

  def player_edit(result, {x, y, z}, block) do
    chunk = Enum.map([x, y, z], &Integer.floor_div(&1, 16))
    event = %{kind: :player_edit, actor: "player", at: [x, y, z], block: block, chunk: chunk}

    case result do
      {:ok, revision} ->
        Trace.record(Map.merge(event, %{ok: true, revision: revision}))

      {:error, rule} when is_atom(rule) ->
        Trace.record(Map.merge(event, %{ok: false, error: rule}))

      _ ->
        :ok
    end

    result
  end

  # Record the snapshot that completed writing, never the region's newer
  # in-memory revision. Bound the lookup by the trace, even for a large save.
  def persisted(result, chunks) do
    if :ets.whereis(Trace) != :undefined do
      for event <- Trace.read(0, "region_edit", nil).events,
          %{revision: rev} <- [chunks[List.to_tuple(event.chunk)]],
          rev == event.revision do
        Trace.record(%{
          kind: :save,
          chunk: event.chunk,
          revision: rev,
          cause: event.id,
          outcome: if(result == :ok, do: :saved, else: :failed)
        })
      end
    end

    result
  rescue
    ArgumentError -> result
  end

  def edit(id) when is_integer(id) and id > 0 do
    history = Trace.read(0, nil, nil)

    case Enum.find(history.events, &(&1.id == id)) do
      %{kind: kind, ok: false, error: rule} = e
      when kind == :player_edit or
             (kind == :intervention and e.op in ["set_block", "player_edit"]) ->
        %{ok: true, decision: :rejected, rule: rule, event: id}

      %{chunk: chunk, revision: rev, kind: kind}
      when kind in [:intervention, :player_edit, :region_edit] ->
        edits = Enum.filter(history.events, &(&1[:chunk] == chunk and &1[:revision] == rev))
        owner = Enum.find(edits, &(&1.kind == :region_edit))
        save = Enum.find(Enum.reverse(edits), &(&1.kind == :save))
        native = tail("WYRAM_CLIENT_EVENTS")
        stages = Enum.filter(native.rows, &(&1["chunk"] == chunk and &1["revision"] == rev))
        present = Enum.find(stages, &(&1["kind"] in ["present", "present_empty"]))

        %{
          ok: true,
          decision: :accepted,
          event: id,
          chunk: chunk,
          revision: rev,
          owner: owner && owner.owner,
          engine: edits,
          native: stages,
          lost: history.lost,
          persistence: if(save, do: save.outcome, else: :unavailable),
          presentation: if(present, do: present["frame_id"], else: :unavailable),
          presentation_kind: if(present, do: present["kind"], else: :unavailable),
          capture: Map.delete(native, :rows)
        }

      _ ->
        %{ok: false, error: "edit_unavailable", lost: history.lost}
    end
  end

  def edit(_), do: %{ok: false, error: "invalid_request"}

  def frame(request) do
    capture = tail("WYRAM_CLIENT_METRICS")
    id = request["frame_id"]

    row =
      if is_nil(id),
        do: List.last(capture.rows),
        else: Enum.find(capture.rows, &(&1["frame_id"] == id))

    if row do
      receipt =
        Enum.find_value(capture.rows, fn later ->
          Enum.find(later["timing_results"] || [], &(&1["frame_id"] == row["frame_id"]))
        end)

      # Never expose a legacy collection-time value as this frame's GPU time.
      frame = Map.drop(row, ["timing_results", "gpu_render_ms"])

      missing = %{
        frame_id: row["frame_id"],
        status: row["timing"] || "unavailable",
        render_ms: nil,
        reason: "No matching receipt in the retained capture"
      }

      %{ok: true, frame: frame, gpu: receipt || missing, capture: Map.delete(capture, :rows)}
    else
      %{ok: false, error: "frame_unavailable", capture: Map.delete(capture, :rows)}
    end
  end

  def packets(request) do
    capture = tail("WYRAM_CLIENT_EVENTS")

    all =
      Enum.filter(capture.rows, fn event ->
        Enum.all?(
          ~w(kind sequence epoch),
          &(not Map.has_key?(request, &1) or request[&1] == event[&1])
        )
      end)

    %{
      ok: true,
      events: Enum.take(all, -128),
      omitted: max(0, length(all) - 128),
      capture: Map.delete(capture, :rows)
    }
  end

  # The session owns the file names. Readers never request paths, follow
  # appenders indefinitely or decode an incomplete write.
  defp tail(variable) do
    missing = %{rows: [], state: :unavailable}

    with path when is_binary(path) <- System.get_env(variable),
         {:ok, %{size: size}} when size > 0 <- File.stat(path),
         {:ok, file} <- File.open(path, [:read, :raw, :binary]) do
      try do
        start = max(size - @window, 0)

        case :file.pread(file, start, size - start) do
          {:ok, data} ->
            lines = :binary.split(data, "\n", [:global]) |> Enum.drop(-1)
            lines = if start > 0, do: Enum.drop(lines, 1), else: lines
            rows = for line <- lines, {:ok, row} when is_map(row) <- [Jason.decode(line)], do: row

            %{
              rows: rows,
              state: :available,
              truncated: start > 0,
              invalid: length(lines) - length(rows)
            }

          _ ->
            missing
        end
      after
        File.close(file)
      end
    else
      _ -> missing
    end
  end
end
