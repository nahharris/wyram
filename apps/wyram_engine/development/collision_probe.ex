defmodule Wyram.Engine.CollisionProbe do
  @moduledoc """
  Explains what stopped a body: the packed cell, its owner and revision, and the native batch.

  Native reports the block, side and covered area of a contact, but no cell. The cell is found again in
  the same snapshots that native read, never in a second read of the world, since an edit between the
  two would give the hit another revision. It is the first cell in native's order with the reported
  block, side and area. Native replaces its choice only for a larger area, so no earlier cell can have
  the same one. A contact without such a cell is reported as `unidentified`, never guessed.

  `run/1` answers one deliberate sweep. While the trace has the `collision` focus, `sweep/3` also
  records the moves that the game itself makes. It returns what native returned.
  """
  alias Wyram.Character.Definition

  alias Wyram.Engine.{
    Characters,
    ChunkData,
    Collision,
    PluginManager,
    StreamSupervisor,
    Surfaces,
    Trace,
    World
  }

  @limit 1_000_000.0
  # The tolerances of native/crates/wyram_core/src/span.rs.
  @epsilon 1.0e-9
  @touching 2.0e-9
  # Below the five seconds that a control client waits for its answer.
  @wait_ms 3_000
  @moves 4
  @again_ms 1_000
  @recent {__MODULE__, :recent}
  @neighbors [{1, 0, 0}, {-1, 0, 0}, {0, 1, 0}, {0, -1, 0}, {0, 0, 1}, {0, 0, -1}]

  @limitations [
    "Chunks of different regions are read one region after another, not at one instant.",
    "Reading loads or generates missing regions, so a chunk that was never loaded is not unavailable.",
    "A contact names the block that covers most of the body's side. Others may touch it as well.",
    "Live events hold sweeps that blocked sideways or upward, at most four per batch. A batch does not say whether a sweep was a move or an ability's question: compare its position with the next snapshot.",
    "A repeated live contact is recorded at most once a second."
  ]
  @not_measured [
    "native time without decoding and immersion",
    "native time per query",
    "wait for a dirty scheduler",
    "wait for region owners"
  ]

  @doc "Answers `from` (the feet), `by`, and an optional `radius` and `height`, with JSON-ready evidence."
  @spec run(term()) :: map()
  def run(request) do
    case query(request) do
      {:ok, query} -> deliberate(query)
      :error -> %{ok: false, error: "invalid_request"}
    end
  end

  defp query(%{"from" => from, "by" => by} = request) do
    body = Definition.player().body
    radius = Map.get(request, "radius", body.radius)
    height = Map.get(request, "height", elem(body.postures.stand, 0))

    if vector?(from, @limit) and vector?(by, 8) and within?(radius, 0.1, 2) and
         within?(height, 0.1, 8),
       do: {:ok, {floats(from), floats(by), radius / 1, height / 1}},
       else: :error
  end

  defp query(_), do: :error

  defp vector?([_, _, _] = values, most), do: Enum.all?(values, &within?(&1, -most, most))
  defp vector?(_, _), do: false
  defp within?(value, low, high), do: is_number(value) and value >= low and value <= high
  defp floats(values), do: values |> Enum.map(&(&1 / 1)) |> List.to_tuple()

  defp deliberate(query) do
    blocks = PluginManager.collision()
    keys = Collision.keys([query], blocks)

    answer =
      case fetch(keys) do
        {:ok, snapshots} -> answer(query, snapshots, blocks)
        {:missing, owner, why} -> unloaded(query, owner, why)
      end

    Map.merge(answer, %{
      request: request(query),
      limitations: @limitations,
      not_measured: @not_measured
    })
  end

  defp request({from, by, radius, height}),
    do: %{from: Tuple.to_list(from), by: Tuple.to_list(by), radius: radius, height: height}

  defp answer(query, snapshots, blocks) do
    {result, batch} = native(snapshots, [query], blocks)

    evidence = %{
      batch: batch,
      chunks: for({key, chunk} <- snapshots, do: Map.put(place(key), :revision, chunk.revision)),
      input_sha256: digest(snapshots, query, blocks)
    }

    case result do
      {:ok, [result]} -> Map.merge(explain(query, result, snapshots, blocks), evidence)
      {:error, _} -> Map.merge(evidence, %{outcome: "error", sweep: nil, contacts: []})
    end
    |> Map.put(:ok, batch.status == "ok")
  end

  defp unloaded(query, owner, why) do
    query
    |> unanswered(owner, why)
    |> Map.merge(%{ok: true, batch: not_called([query]), chunks: [], input_sha256: nil})
  end

  # Everything that native reads. The same digest means the same question.
  defp digest(snapshots, query, blocks) do
    data = for {key, chunk} <- snapshots, do: {key, chunk.data}

    input =
      {data, query, blocks.noncolliding, blocks.surfaces, blocks.immersion,
       Map.get(blocks, :connecting, []), Map.get(blocks, :passages)}

    :sha256
    |> :crypto.hash(:erlang.term_to_binary(input, [:deterministic]))
    |> Base.encode16(case: :lower)
  end

  # One region at a time, as the game does, so a silent owner is known by name.
  defp fetch(keys) do
    deadline = now() + @wait_ms

    keys
    |> Enum.group_by(&owner/1)
    |> Enum.reduce_while({:ok, []}, fn {owner, owned}, {:ok, loaded} ->
      task = Task.Supervisor.async_nolink(StreamSupervisor, World, :get_chunk_snapshots, [owned])

      case Task.yield(task, max(deadline - now(), 0)) || Task.shutdown(task, :brutal_kill) do
        {:ok, snapshots} -> {:cont, {:ok, loaded ++ snapshots}}
        {:exit, _} -> {:halt, {:missing, owner, "exit"}}
        nil -> {:halt, {:missing, owner, "timeout"}}
      end
    end)
  end

  @doc "Sweeps through these chunks for the game, and records what was blocked while that is in focus."
  @spec sweep([tuple()], [Wyram.Character.State.query()], Collision.blocks()) ::
          {:ok, [Wyram.Character.State.result()]} | {:error, term()}
  def sweep(keys, queries, blocks) do
    if Trace.enabled?("collision"),
      do: watch(keys, queries, blocks),
      else: Collision.sweep(World.get_chunks(keys), queries, blocks)
  end

  defp watch(keys, queries, blocks) do
    snapshots = load(keys, queries)
    {result, batch} = native(snapshots, queries, blocks)

    case result do
      {:ok, results} -> observe(batch, queries, results, snapshots, blocks)
      {:error, _} -> record(batch, [], 0)
    end

    result
  end

  # The game's own answer to a silent owner stays with `Collision.sweep/1`.
  defp load(keys, queries) do
    World.get_chunk_snapshots(keys)
  catch
    :exit, reason ->
      moves = for {{_, _, _, _}, _} = entry <- Enum.with_index(queries), do: entry
      {owner, why} = silent(reason)

      moves
      |> Enum.take(@moves)
      |> Enum.map(fn {query, index} -> live(unanswered(query, owner, why), query, index) end)
      |> then(&record(not_called(queries), &1, max(length(moves) - @moves, 0)))

      exit(reason)
  end

  defp silent({why, {GenServer, :call, [_, {:chunk_snapshots, [key | _]}, _]}}),
    do: {owner(key), if(why == :timeout, do: "timeout", else: "exit")}

  defp silent(_), do: {nil, "exit"}

  defp observe(batch, queries, results, snapshots, blocks) do
    stopped =
      for {{query, result}, index} <- Enum.with_index(Enum.zip(queries, results)),
          stopped?(query, result),
          do: {query, result, index}

    if stopped != [] do
      stopped
      |> Enum.take(@moves)
      |> Enum.map(fn {query, result, index} ->
        query |> explain(result, snapshots, blocks) |> live(query, index)
      end)
      |> then(&record(batch, &1, max(length(stopped) - @moves, 0)))
    end
  end

  # A body that stands on the ground is blocked downward on every step.
  defp stopped?({:ray, _, _}, _), do: false

  defp stopped?({_, {dx, dy, dz}, _, _}, result) do
    {_, {x, y, z}, unavailable, _} = swept(result)
    moves = dx != 0 or dy != 0 or dz != 0
    moves and (unavailable or x or z or (y and dy > 0))
  end

  defp live(explanation, query, index),
    do: Map.merge(explanation, %{query: index, actor: actor(query), request: request(query)})

  # The table still has the bodies from before this step, where their own sweeps start.
  defp actor({from, _, radius, height}) do
    if self() == Process.whereis(Characters) do
      feet = Tuple.to_list(from)

      Enum.find_value(Characters.latest(), fn body ->
        if body.feet == feet and body.radius == radius and body.height == height, do: body.id
      end)
    end
  end

  # A body against a wall asks the same several times per step, which would push out older history.
  defp record(batch, moves, omitted) do
    now = now()
    cause = {batch.status, batch.error, Enum.map(moves, &cause/1)}
    recent = Process.get(@recent, %{})

    case recent do
      %{^cause => {since, repeats}} when now - since < @again_ms ->
        Process.put(@recent, %{recent | cause => {since, repeats + 1}})

      _ ->
        {_, repeats} = Map.get(recent, cause, {now, 0})
        kept = Map.filter(recent, fn {_, {since, _}} -> now - since < @again_ms end)
        Process.put(@recent, Map.put(kept, cause, {now, 0}))

        Trace.record(%{
          kind: :collision,
          batch: batch,
          moves: moves,
          omitted: omitted,
          repeats: repeats
        })
    end
  end

  defp cause(move) do
    contacts = for contact <- move.contacts, do: Map.take(contact, [:axis, :cell, :revision])
    {move.actor, move.outcome, contacts, move.missing}
  end

  defp native(snapshots, queries, blocks) do
    chunks = for {key, chunk} <- snapshots, do: {key, chunk.data}
    started = System.monotonic_time(:microsecond)
    result = Collision.sweep(chunks, queries, blocks)
    elapsed = System.monotonic_time(:microsecond) - started

    {status, error} =
      case result do
        {:ok, _} -> {"ok", nil}
        {:error, reason} -> {"error", String.slice(reason, 0, 128)}
      end

    {result, batch(queries, length(snapshots), status, error, elapsed)}
  end

  defp not_called(queries), do: batch(queries, 0, "not_called", nil, nil)

  defp batch(queries, chunks, status, error, elapsed) do
    rays = Enum.count(queries, &match?({:ray, _, _}, &1))

    %{
      id: System.unique_integer([:positive, :monotonic]),
      operation: "sweep_packed",
      status: status,
      error: error,
      bodies: length(queries) - rays,
      rays: rays,
      chunks: chunks,
      elapsed_us: elapsed
    }
  end

  defp unanswered(_query, owner, why) do
    missing = %{reason: "owner_unavailable", detail: why, cell: nil, chunk: nil}
    owner = if owner, do: Tuple.to_list(owner)

    %{
      outcome: "unavailable",
      sweep: nil,
      contacts: [],
      missing: Map.merge(missing, %{owner: owner, revision: nil})
    }
  end

  @doc """
  Explains the result of one body's sweep with the snapshots that native swept it through.

  `outcome` is `clear`, `blocked` or `unavailable`. Missing terrain never comes with a contact.
  """
  @spec explain(tuple(), tuple(), [{tuple(), map()}], Collision.blocks()) :: map()
  def explain({from, by, radius, height}, result, snapshots, blocks) do
    {to, blocked, unavailable, touched} = swept(result)

    look = %{
      chunks: Map.new(snapshots),
      noncolliding: blocks.noncolliding,
      shapes:
        Map.new(Map.get(blocks, :connecting, []), fn {id, width, holds} ->
          {id, {width, holds}}
        end),
      surfaces: blocks.surfaces,
      body: {{-radius, radius}, {0.0, height}, {-radius, radius}}
    }

    contacts = if unavailable, do: [], else: contacts(from, by, to, blocked, touched, look)

    %{
      outcome: outcome(unavailable, blocked),
      sweep: %{
        position: Tuple.to_list(to),
        blocked: Tuple.to_list(blocked),
        unavailable: unavailable
      },
      contacts: contacts,
      missing: if(unavailable, do: missing(from, by, look))
    }
  end

  # The result without how deep the body is in a liquid, and what slows it.
  defp swept({result, slowing}) when is_float(slowing), do: swept(result)
  defp swept({{_, _, _, _} = result, _immersion}), do: result
  defp swept({_, _, _, _} = result), do: result

  defp outcome(true, _), do: "unavailable"
  defp outcome(false, {false, false, false}), do: "clear"
  defp outcome(false, _), do: "blocked"

  defp contacts(from, _by, from, {true, true, true}, {nil, nil, nil} = touched, look) do
    case Enum.find(cells(from, {0.0, 0.0, 0.0}, look), &inside?(&1, from, look)) do
      nil -> for axis <- 0..2, do: contact(axis, from, true, elem(touched, axis), look)
      cell -> [Map.merge(solid(cell, look), %{reason: "inside", axis: nil, side: nil, seam: nil})]
    end
  end

  # Native moves along x, then z, then y, and looks for the contact after each of them.
  defp contacts({_, fy, fz}, by, {tx, _, tz} = to, blocked, touched, look) do
    for {axis, at} <- [{0, {tx, fy, fz}}, {2, {tx, fy, tz}}, {1, to}], elem(blocked, axis) do
      contact(axis, at, elem(by, axis) > 0, elem(touched, axis), look)
    end
  end

  defp contact(axis, at, _forward, nil, _look) do
    edge = abs(elem(at, axis)) >= @limit
    %{reason: if(edge, do: "world_edge", else: "unidentified"), axis: name(axis)}
  end

  defp contact(axis, at, forward, touch, look) do
    case Enum.find(beside(axis, at, forward, look), &touched?(&1, axis, at, forward, touch, look)) do
      nil ->
        %{reason: "unidentified", axis: name(axis), side: touch.side, block: touch.block}

      cell ->
        Map.merge(solid(cell, look), %{
          reason: "solid",
          axis: name(axis),
          side: touch.side,
          area: touch.area,
          seam: seam(cell, axis, forward)
        })
    end
  end

  defp solid(cell, look) do
    {id, revision} = packed(cell, look)

    block =
      case look.surfaces do
        %{^id => %{nil => %{block: block}}} -> block
        _ -> nil
      end

    cell
    |> chunk()
    |> place()
    |> Map.merge(%{cell: Tuple.to_list(cell), id: id, block: block, revision: revision})
    |> Map.put(:local, cell |> Tuple.to_list() |> Enum.map(&Integer.mod(&1, 16)))
  end

  # Whether the side that the body met lies between two chunks, or even two owners.
  defp seam(cell, axis, forward) do
    before = put_elem(cell, axis, elem(cell, axis) + if(forward, do: -1, else: 1))

    cond do
      owner(chunk(before)) != owner(chunk(cell)) -> "region"
      chunk(before) != chunk(cell) -> "chunk"
      true -> "none"
    end
  end

  defp touched?(cell, axis, at, forward, touch, look) do
    with {:ok, id, bounds} <- filled(cell, look),
         true <- against?(axis, at, forward, elem(bounds, axis), look) do
      [a, b] = Enum.map(List.delete([0, 1, 2], axis), &covers(&1, at, elem(bounds, &1), look))
      a > 0 and b > 0 and Surfaces.touch({id, touch.side, a * b}, look.surfaces) == touch
    else
      _ -> false
    end
  end

  defp against?(axis, at, forward, {low, high}, look) do
    {first, last} = ends(axis, at, look)
    abs(if(forward, do: low - last, else: first - high)) <= @touching
  end

  defp covers(axis, at, {low, high}, look) do
    {first, last} = ends(axis, at, look)

    if last > low + @epsilon and first < high - @epsilon,
      do: min(high, last) - max(low, first),
      else: 0.0
  end

  defp inside?(cell, at, look) do
    case filled(cell, look) do
      {:ok, _, bounds} -> Enum.all?(0..2, &(covers(&1, at, elem(bounds, &1), look) > 0))
      _ -> false
    end
  end

  defp ends(axis, at, look) do
    {low, high} = elem(look.body, axis)
    {elem(at, axis) + low, elem(at, axis) + high}
  end

  # The one layer of cells that the body rests against.
  defp beside(axis, at, forward, look) do
    {first, last} = ends(axis, at, look)
    layer = if forward, do: floor(last + @touching), else: floor(first - @touching)
    ranges = put_elem(ranges(at, {0.0, 0.0, 0.0}, look), axis, layer..layer)
    in_order(ranges)
  end

  defp cells(at, by, look), do: at |> ranges(by, look) |> in_order()

  # Native goes through x, then y, then z.
  defp in_order({xs, ys, zs}), do: for(x <- xs, y <- ys, z <- zs, do: {x, y, z})

  defp ranges(at, by, look) do
    List.to_tuple(
      for axis <- 0..2 do
        {low, high} = elem(look.body, axis)
        from = elem(at, axis)
        to = from + (elem(by, axis) |> max(-@limit - from) |> min(@limit - from))
        floor(min(from, to) + low + @epsilon)..floor(max(from, to) + high - @epsilon)//1
      end
    )
  end

  defp filled(cell, look) do
    case packed(cell, look) do
      nil -> :missing
      {0, _} -> :empty
      {id, _} -> if id in look.noncolliding, do: :empty, else: filled(cell, id, look)
    end
  end

  # A connecting block takes up its middle and reaches to the neighbors that it holds on to, as in
  # native/crates/wyram_core/src/shape.rs.
  defp filled({x, y, z} = cell, id, look) do
    case look.shapes do
      # A layer. Bodies pass sprays, the other shape without neighbors, so none gets here.
      %{^id => {code, []}} when code > 16 ->
        {:ok, id, {{x / 1, x + 1.0}, {y / 1, y + (code - 16) / 8}, {z / 1, z + 1.0}}}

      %{^id => {width, holds}} ->
        reaches = Enum.map(@neighbors, &reach(cell, &1, holds, look))

        if :missing in reaches do
          :missing
        else
          [east, west, up, down, south, north] = reaches

          {:ok, id,
           {middle(x, width, west, east), middle(y, width, down, up),
            middle(z, width, north, south)}}
        end

      _ ->
        {:ok, id, {{x / 1, x + 1.0}, {y / 1, y + 1.0}, {z / 1, z + 1.0}}}
    end
  end

  defp reach(cell, step, holds, look) do
    case packed(next(cell, step), look) do
      nil -> :missing
      {id, _} -> id in holds
    end
  end

  defp middle(at, width, low, high),
    do: {at + if(low, do: 0, else: 8 - width) / 16, at + if(high, do: 16, else: 8 + width) / 16}

  defp next({x, y, z}, {dx, dy, dz}), do: {x + dx, y + dy, z + dz}

  # The handle in a cell and the revision of the chunk it was read from.
  defp packed({x, y, z} = cell, look) do
    with %{data: data, revision: revision} <- Map.get(look.chunks, chunk(cell)) do
      index = (Integer.mod(y, 16) * 16 + Integer.mod(z, 16)) * 16 + Integer.mod(x, 16)

      {data
       |> ChunkData.full()
       |> binary_part(index * 2, 2)
       |> :binary.decode_unsigned(:little), revision}
    end
  end

  # The first cell on the way without an answer, in native's order.
  defp missing({x, y, z}, _by, _look)
       when abs(x) > @limit or abs(y) > @limit or abs(z) > @limit,
       do: gap("outside_world", nil)

  defp missing(from, by, look) do
    way = cells(from, by, look)

    case Enum.find(way, &(packed(&1, look) == nil)) || neighbor(way, look) do
      nil -> gap("unidentified", nil)
      cell -> gap("chunk_missing", cell)
    end
  end

  defp neighbor(way, look) do
    Enum.find_value(way, fn cell ->
      if filled(cell, look) == :missing,
        do: @neighbors |> Enum.map(&next(cell, &1)) |> Enum.find(&(packed(&1, look) == nil))
    end)
  end

  defp gap(reason, nil),
    do: %{reason: reason, detail: nil, cell: nil, chunk: nil, owner: nil, revision: nil}

  defp gap(reason, cell),
    do: Map.merge(gap(reason, nil), Map.put(place(chunk(cell)), :cell, Tuple.to_list(cell)))

  defp place(key), do: %{chunk: Tuple.to_list(key), owner: key |> owner() |> Tuple.to_list()}

  defp chunk({x, y, z}),
    do: {Integer.floor_div(x, 16), Integer.floor_div(y, 16), Integer.floor_div(z, 16)}

  # Regions are 4 by 4 columns of chunks and are registered under these coordinates.
  defp owner({cx, _, cz}), do: {Integer.floor_div(cx, 4), Integer.floor_div(cz, 4)}

  defp name(axis), do: elem({"x", "y", "z"}, axis)
  defp now, do: System.monotonic_time(:millisecond)
end
