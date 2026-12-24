defmodule Wyram.Character.Step do
  @moduledoc """
  One simulation step for many creatures at once. The owner injects terrain as a function that
  answers a batch of packed sweeps.

  Each phase gathers the questions of all creatures into one batch: what abilities ask, room for a
  new posture, the sweep that moves the bodies, and what abilities ask and correct about the
  arrival. See `Wyram.Ability` for what runs in between.
  """
  alias Wyram.Character.{Actions, Flight, Posture, Query, Runner}

  # How many sweeps one terrain call takes.
  @batch 256
  # How often abilities can correct where one step ends.
  @corrections 2
  # The world ends this far from its origin on every axis. Terrain blocks there like a wall.
  @limit 1.0e6

  # Creatures that still have a flat profile share the batches, but choose their moves in `Actions`.
  def advance(entries, terrain) do
    collision = &sweep(&1, terrain)
    {profiled, able} = entries |> Enum.map(&inside/1) |> Enum.split_with(&profiled?/1)

    with {:ok, able} <- update(able, collision),
         {:ok, entries} <- postures(requests(profiled) ++ able, collision),
         {profiled, able} = Enum.split_with(entries, &profiled?/1),
         {:ok, profiled} <- Actions.choose(profiled, collision),
         profiled = Enum.map(profiled, &prepare/1),
         able = Enum.map(able, &move/1),
         sweeps = Enum.map(profiled, &elem(&1, 4)) ++ Enum.map(able, &elem(&1, 3)),
         {:ok, results} <- collision.(sweeps),
         {profiled_results, able_results} = Enum.split(results, length(profiled)),
         {:ok, profiled_results} <- edges(profiled, profiled_results, collision),
         {:ok, able} <- arrive(met(able, able_results), collision, @corrections),
         {:ok, bodies} <- profiled |> finish(profiled_results) |> Flight.ground(collision) do
      {:ok,
       Enum.reduce(able, bodies, fn {id, creature, input, _, contact}, bodies ->
         Map.put(bodies, id, Runner.settle(creature, input, contact))
       end)}
    end
  end

  defp profiled?({_, body, _}), do: body.profile != nil

  # Brings back a creature that is past the end of the world, where it could never move again.
  defp inside({_, %{position: {x, y, z}}, _} = entry)
       when abs(x) <= @limit and abs(y) <= @limit and abs(z) <= @limit,
       do: entry

  defp inside({id, %{position: {x, y, z}} = creature, input}),
    do: {id, %{creature | position: {inside(x), inside(y), inside(z)}}, input}

  defp inside(value), do: value |> max(-@limit) |> min(@limit)

  defp sweep([], _terrain), do: {:ok, []}

  defp sweep(sweeps, terrain) do
    case Enum.split(sweeps, @batch) do
      {batch, []} ->
        terrain.(batch)

      {batch, others} ->
        with {:ok, results} <- terrain.(batch),
             {:ok, rest} <- sweep(others, terrain),
             do: {:ok, results ++ rest}
    end
  end

  defp update(entries, collision) do
    asked =
      Enum.map(entries, fn {id, creature, input} ->
        {creature, input} = Runner.begin(creature, input)
        {creature, queries, asked} = Runner.queries(creature, input)
        {{id, creature, input}, queries, asked}
      end)

    with {:ok, asked} <- answer(asked, collision) do
      {:ok,
       Enum.map(asked, fn {{id, creature, input}, answers} ->
         {creature, posture} = Runner.update(creature, input, answers)
         {wanted, query} = Posture.change(creature, posture)
         {id, creature, wanted, input, query}
       end)}
    end
  end

  # Answers the questions of all creatures together and hands each creature its own.
  defp answer(asked, collision) do
    queries = Enum.flat_map(asked, &elem(&1, 1))

    with {:ok, answers} <- Query.answer(queries, collision) do
      {answered, []} =
        Enum.map_reduce(asked, answers, fn {entry, _, asked}, answers ->
          {mine, others} = Runner.deliver(asked, answers)
          {{entry, mine}, others}
        end)

      {:ok, answered}
    end
  end

  defp requests(entries) do
    entries
    |> Actions.begin()
    |> Enum.map(fn {id, body, input} ->
      {wanted, query} = Posture.request(body, input)
      {id, body, wanted, input, query}
    end)
  end

  defp prepare({id, body, input}) do
    {next, sweep} = Actions.prepare(body, input)
    {id, body, next, input, sweep}
  end

  defp finish(prepared, results) do
    prepared
    |> Enum.zip(results)
    |> Map.new(fn {{id, _, body, _, _}, result} -> {id, Actions.finish(body, result)} end)
  end

  defp move({id, creature, input}) do
    {next, sweep} = Runner.move(creature, input)
    {id, next, input, sweep}
  end

  defp met(moves, results, contact \\ &Runner.contact/2) do
    Enum.zip_with(moves, results, fn {id, creature, input, sweep}, result ->
      {id, creature, input, sweep, contact.(creature, result)}
    end)
  end

  # Abilities look at where a creature would end up. A correction is swept like any other move, and
  # then all of them look again. A creature that finds no place all agree on stays where it was, and
  # stands there only if there is still ground.
  defp arrive(moves, collision, corrections) do
    {looking, done} =
      Enum.split_with(moves, fn {_, creature, _, _, contact} ->
        Runner.arrives?(creature, contact)
      end)

    if looking == [], do: {:ok, moves}, else: look(looking, done, collision, corrections)
  end

  defp look(looking, done, collision, corrections) do
    asked =
      Enum.map(looking, fn {id, creature, input, sweep, contact} ->
        {creature, queries, asked} = Runner.arrival_queries(creature, input, contact)
        {{id, creature, input, sweep, contact}, queries, asked}
      end)

    with {:ok, asked} <- answer(asked, collision) do
      decided = Enum.map(asked, &decide(&1, corrections))
      kept = for {:keep, move} <- decided, do: move
      staying = for {:stay, move} <- decided, do: move
      moves = for {:again, move} <- decided, do: move

      with {:ok, results} <- collision.(Enum.map(staying ++ moves, &elem(&1, 3))),
           {below, results} = Enum.split(results, length(staying)),
           {:ok, moves} <- arrive(met(moves, results), collision, corrections - 1),
           do: {:ok, moves ++ met(staying, below, &Runner.stayed/2) ++ kept ++ done}
    end
  end

  # Gives the move with its contact when it is final, and with a new sweep when it isn't.
  defp decide({{id, creature, input, sweep, contact}, answers}, corrections) do
    case Runner.arrive(creature, input, contact, sweep, answers) do
      {:keep, creature} ->
        {:keep, {id, creature, input, sweep, contact}}

      {:again, creature, sweep} when corrections > 0 ->
        {:again, {id, creature, input, sweep}}

      refused ->
        {creature, sweep} = refused |> elem(1) |> Runner.stay()
        {:stay, {id, creature, input, sweep}}
    end
  end

  defp postures(requests, collision) do
    expanding =
      Enum.filter(requests, fn {_, body, wanted, _, _} -> wanted.height > body.height end)

    with {:ok, results} <- collision.(Enum.map(expanding, &elem(&1, 4))) do
      approvals =
        Enum.zip(expanding, results) |> Map.new(fn {{id, _, _, _, _}, result} -> {id, result} end)

      {:ok,
       Enum.map(requests, fn {id, body, wanted, input, _} ->
         result = Map.get(approvals, id, {body.position, {false, false, false}, false})
         {id, Posture.approve(body, wanted, result), input}
       end)}
    end
  end

  defp edges(prepared, results, collision) do
    pairs = Enum.zip(prepared, results)

    guarded =
      Enum.filter(pairs, fn {{_, body, next, _, _}, _} -> Posture.edge_guard?(body, next) end)

    queries =
      Enum.map(guarded, fn {{_, _, next, _, _}, result} -> Posture.support_query(next, result) end)

    with {:ok, supports} <- collision.(queries) do
      protected =
        Enum.zip(guarded, supports)
        |> Map.new(fn {{{id, body, next, _, _}, result}, support} ->
          {id, Posture.protect_edge(body, next, result, support)}
        end)

      {:ok, Enum.map(pairs, fn {{id, _, _, _, _}, result} -> Map.get(protected, id, result) end)}
    end
  end
end
