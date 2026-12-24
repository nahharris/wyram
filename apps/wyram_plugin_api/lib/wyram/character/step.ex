defmodule Wyram.Character.Step do
  @moduledoc """
  One simulation step for many creatures at once. The owner injects terrain as a function that
  answers a batch of packed sweeps.

  Each phase gathers the questions of all creatures into one batch: what abilities ask, room for a
  new posture, and the sweep that moves the bodies. See `Wyram.Ability` for what runs in between.
  """
  alias Wyram.Character.{Actions, Flight, Posture, Query, Runner}

  # Creatures that still have a flat profile share the batches, but choose their moves in `Actions`.
  def advance(entries, collision) do
    {profiled, able} = Enum.split_with(entries, fn {_, body, _} -> body.profile != nil end)

    with {:ok, able} <- update(able, collision),
         {:ok, entries} <- postures(requests(profiled) ++ able, collision),
         {profiled, able} = Enum.split_with(entries, fn {_, body, _} -> body.profile != nil end),
         {:ok, profiled} <- Actions.choose(profiled, collision),
         prepared = Enum.map(profiled, &prepare/1) ++ Enum.map(able, &move/1),
         {:ok, results} <- query(collision, Enum.map(prepared, &elem(&1, 4))),
         {:ok, results} <- edges(prepared, results, collision) do
      bodies =
        Enum.zip(prepared, results)
        |> Map.new(fn {{id, _, body, input, _}, result} -> {id, settle(body, input, result)} end)

      Flight.ground(bodies, collision)
    end
  end

  defp update(entries, collision) do
    asked =
      Enum.map(entries, fn {id, body, input} ->
        {body, input} = Runner.begin(body, input)
        {body, queries} = Runner.queries(body, input)
        {id, body, input, queries}
      end)

    queries = Enum.flat_map(asked, fn {_, _, _, queries} -> Enum.map(queries, &elem(&1, 1)) end)

    with {:ok, answers} <- Query.answer(queries, collision) do
      {requests, []} =
        Enum.map_reduce(asked, answers, fn {id, body, input, queries}, answers ->
          {mine, others} = Enum.split(answers, length(queries))
          keys = Enum.map(queries, &elem(&1, 0))
          {body, posture} = Runner.update(body, input, Enum.zip(keys, mine))
          {wanted, query} = Posture.change(body, posture)
          {{id, body, wanted, input, query}, others}
        end)

      {:ok, requests}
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

  defp move({id, body, input}) do
    {next, sweep} = Runner.move(body, input)
    {id, body, next, input, sweep}
  end

  defp settle(%{profile: nil} = body, input, result), do: Runner.settle(body, input, result)
  defp settle(body, _input, result), do: Actions.finish(body, result)

  defp postures(requests, collision) do
    expanding =
      Enum.filter(requests, fn {_, body, wanted, _, _} -> wanted.height > body.height end)

    with {:ok, results} <- query(collision, Enum.map(expanding, &elem(&1, 4))) do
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
      Enum.filter(pairs, fn {{_, body, next, _, _}, _} ->
        body.profile != nil and Posture.edge_guard?(body, next)
      end)

    queries =
      Enum.map(guarded, fn {{_, _, next, _, _}, result} -> Posture.support_query(next, result) end)

    with {:ok, supports} <- query(collision, queries) do
      protected =
        Enum.zip(guarded, supports)
        |> Map.new(fn {{{id, body, next, _, _}, result}, support} ->
          {id, Posture.protect_edge(body, next, result, support)}
        end)

      {:ok, Enum.map(pairs, fn {{id, _, _, _, _}, result} -> Map.get(protected, id, result) end)}
    end
  end

  defp query(_collision, []), do: {:ok, []}
  defp query(collision, queries), do: collision.(queries)
end
