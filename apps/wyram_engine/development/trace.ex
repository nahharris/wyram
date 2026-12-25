defmodule Wyram.Engine.Trace do
  @moduledoc """
  Recent development events. The control service owns the table. Writers never
  send to a reader's mailbox or wait for a socket. Each slot holds at most one
  event, even if an older writer resumes after the ring has wrapped.
  """

  alias Wyram.Ability.Jump
  alias Wyram.Character.{Profile, Step}

  def step(entries, collision, input) do
    if enabled?("abilities") do
      {result, [profile]} = Profile.record(:deep, fn -> Step.advance(entries, collision) end)
      record(%{kind: :abilities, epoch: input.epoch, input: input.sequence, profile: profile})
      result
    else
      Step.advance(entries, collision)
    end
  end

  def open(capacity) when capacity in 1..4096 do
    table = :ets.new(__MODULE__, [:named_table, :public, :set])
    :ets.insert(table, [{:cursor, 0}, {:capacity, capacity}, {:focus, "off"}])
    :ets.insert(table, for(slot <- 0..(capacity - 1), do: {slot, 0, nil}))
  end

  def capture(focus)
      when focus in ~w(off jump set_sky set_block player_edit teleport abilities collision packets) do
    :ets.insert(__MODULE__, {:focus, focus})
    %{ok: true, focus: focus}
  end

  def capture(_), do: %{ok: false, error: "invalid_focus"}

  def enabled?(focus) do
    :ets.lookup(__MODULE__, :focus) == [{:focus, focus}]
  rescue
    ArgumentError -> false
  end

  def intervention(actor, op, request, result) do
    event = %{kind: :intervention, actor: actor, op: op, ok: result.ok, error: result[:error]}
    # Only known scalar arguments can be captured, including on a rejected command.
    fields =
      for {key, value} <- Map.take(request, ~w(x y z block hour weather yaw pitch)),
          is_number(value) or (is_binary(value) and byte_size(value) <= 128),
          into: %{},
          do: {key, value}

    event =
      if op in ~w(set_block player_edit) and result.ok do
        chunk = Enum.map(~w(x y z), &Integer.floor_div(request[&1], 16))
        Map.merge(event, %{chunk: chunk, revision: result.revision})
      else
        event
      end

    record(event, op, fields)
  end

  def rejected(%{"sequence" => seq, "epoch" => epoch}, current, previous)
      when is_integer(epoch) and is_integer(seq) do
    reason =
      cond do
        epoch != current -> :obsolete_epoch
        seq <= previous -> :obsolete_input
        true -> :malformed
      end

    record(%{kind: :rejected_input, actor: "player", epoch: epoch, input: seq, reason: reason})
  end

  def rejected(_, _, _), do: :ok

  # The owner sees a sequence gap when the native queue drops older packets.
  # A packet accepted since the last step can also be replaced inside the owner.
  def input(previous, current, player) do
    if enabled?("packets") do
      record(%{kind: :received_input, epoch: current.epoch, input: current.sequence})
    end

    if previous.sequence > player.input_sequence do
      record(%{
        kind: :coalesced_input,
        epoch: current.epoch,
        input: previous.sequence,
        replaced_by: current.sequence
      })
    end

    if current.sequence > previous.sequence + 1 do
      record(%{
        kind: :input_gap,
        epoch: current.epoch,
        first: previous.sequence + 1,
        last: current.sequence - 1,
        received: current.sequence
      })
    end
  end

  # Only the character owner writes the pending press. Observe the ability's
  # actual launch and early window, never a cue left over from an earlier tick.
  def jump({_, before}, {_, count}, input, previous, player) do
    table = :ets.whereis(__MODULE__)

    if input.sequence > previous.input_sequence and enabled?("packets") do
      record(%{
        kind: :step_input,
        epoch: input.epoch,
        input: input.sequence,
        snapshot: player.sequence,
        unavailable: player.unavailable
      })
    end

    if table != :undefined and not player.unavailable do
      pending = :ets.lookup(table, :buffered)

      if count > before or pending != [] do
        outcome = decision(player.abilities)
        resolve(table, pending, player, if(count > before, do: :superseded, else: outcome))

        if count > before do
          event = %{
            kind: :jump,
            actor: "player",
            epoch: player.epoch,
            input: input.sequence,
            press: count,
            snapshot: player.sequence,
            outcome: outcome
          }

          id =
            record(event, "jump", %{
              grounded_before: previous.grounded,
              velocity: Tuple.to_list(player.velocity),
              held: input.jump_held
            })

          case outcome do
            :buffered -> :ets.insert(table, {:buffered, player.epoch, id})
            :takeoff -> mark(table, player, id)
            :rejected -> :ok
          end
        end
      end
    end
  rescue
    ArgumentError -> :ok
  end

  defp decision(abilities) do
    case Enum.find(abilities, &(&1.ability == Jump)) do
      %{failed: false, state: %{launch: true}} -> :takeoff
      %{failed: false, state: %{early: early}} when early > 1.0e-9 -> :buffered
      _ -> :rejected
    end
  end

  defp resolve(table, [{:buffered, epoch, cause}], player, result) do
    outcome = if player.epoch == epoch, do: result, else: :obsolete_epoch

    if outcome != :buffered do
      :ets.delete(table, :buffered)

      id =
        record(%{
          kind: :jump_result,
          cause: cause,
          epoch: epoch,
          snapshot: player.sequence,
          outcome: outcome
        })

      if outcome == :takeoff, do: mark(table, player, id)
    end
  end

  defp resolve(_, [], _, _), do: :ok

  defp mark(table, player, id), do: :ets.insert(table, {:jump, player.epoch, player.sequence, id})

  # Carry the marker through coalescing. The client reports the sequence it
  # actually presented, which need not be the one on which the press was spent.
  def annotate(batch) do
    case :ets.lookup(__MODULE__, :jump) do
      [{:jump, epoch, sequence, id}] ->
        Enum.map(batch, fn
          %{id: "player", epoch: ^epoch, sequence: seq} = player when seq >= sequence ->
            Map.put(player, :trace_jump, id)

          other ->
            other
        end)

      [] ->
        batch
    end
  rescue
    ArgumentError -> batch
  end

  def acknowledge(%{"epoch" => epoch, "jump_frame" => [id, snapshot, frame]})
      when is_integer(id) and id > 0 and is_integer(snapshot) and is_integer(frame) and frame > 0 do
    table = :ets.whereis(__MODULE__)
    slot = rem(id, :ets.lookup_element(table, :capacity, 2))

    with [{_, ^id, %{outcome: :takeoff, epoch: ^epoch, snapshot: original} = decision}]
         when original <= snapshot <-
           :ets.lookup(table, slot),
         true <- id > :ets.lookup_element(table, :ack, 2, 0) do
      :ets.insert(table, {:ack, id})
      :ets.delete_object(table, {:jump, epoch, original, id})

      record(%{
        kind: :present,
        cause: Map.get(decision, :cause, id),
        epoch: epoch,
        frame: frame,
        snapshot: snapshot,
        coalesced: snapshot != original
      })
    end
  rescue
    ArgumentError -> :ok
  end

  def acknowledge(_), do: :ok

  def record(event, focus \\ nil, detail \\ nil) do
    table = :ets.whereis(__MODULE__)
    id = :ets.update_counter(table, :cursor, 1)
    slot = rem(id, :ets.lookup_element(table, :capacity, 2))

    event =
      if focus == :ets.lookup_element(table, :focus, 2),
        do: Map.put(event, :detail, detail),
        else: event

    entry = Map.merge(event, %{id: id, time_us: System.monotonic_time(:microsecond)})

    :ets.select_replace(table, [
      {{slot, :"$1", :_}, [{:<, :"$1", id}], [{{slot, id, {:const, entry}}}]}
    ])

    id
  rescue
    # The session can close while a development client is still rendering.
    ArgumentError -> nil
  end

  def read(since, kind, cause)
      when is_integer(since) and since >= 0 and
             (is_nil(kind) or is_binary(kind)) and (is_nil(cause) or is_integer(cause)) do
    table = :ets.whereis(__MODULE__)
    last = :ets.lookup_element(table, :cursor, 2)
    capacity = :ets.lookup_element(table, :capacity, 2)
    first = max(since + 1, last - capacity + 1)

    retained =
      for id <- first..last//1,
          {_, ^id, event} <- :ets.lookup(table, rem(id, capacity)),
          do: event

    events =
      Enum.filter(retained, fn event ->
        (is_nil(kind) or Atom.to_string(event.kind) == kind) and
          (is_nil(cause) or event.id == cause or event[:cause] == cause)
      end)

    %{ok: true, events: events, cursor: last, lost: max(0, last - since - length(retained))}
  end

  def read(_, _, _), do: %{ok: false, error: "invalid_request"}
end
