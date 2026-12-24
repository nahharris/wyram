defmodule Wyram.Character.Step do
  @moduledoc """
  One simulation step for many creatures at once. The owner injects terrain as a function that
  answers a batch of packed sweeps.

  Each phase gathers the questions of all creatures into one batch: what abilities ask, room for a
  new posture, the sweep that moves the bodies, and what abilities ask and correct about the
  arrival. See `Wyram.Ability` for what runs in between.
  """
  alias Wyram.Character.{Posture, Query, Runner}

  # How many sweeps one terrain call takes.
  @batch 256
  # How often abilities can correct where one step ends.
  @corrections 2

  def advance(entries, terrain) do
    collision = &sweep(&1, terrain)

    with {:ok, wishes} <- update(entries, collision),
         {:ok, entries} <- postures(wishes, collision),
         moves = Enum.map(entries, &move/1),
         {:ok, results} <- collision.(Enum.map(moves, &elem(&1, 3))),
         {:ok, moves} <- arrive(met(moves, results), collision, @corrections) do
      {:ok,
       Map.new(moves, fn {id, creature, input, _, contact} ->
         {id, Runner.settle(creature, input, contact)}
       end)}
    end
  end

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

  defp move({id, creature, input}) do
    {next, sweep} = Runner.move(creature, input)
    {id, next, input, sweep}
  end

  defp met(moves, results) do
    Enum.zip_with(moves, results, fn {id, creature, input, sweep}, result ->
      {id, creature, input, sweep, Runner.contact(creature, result)}
    end)
  end

  # Abilities look at where a creature would end up. A correction is swept like any other move, and
  # then all of them look again. A creature that finds no place all agree on stays where it was.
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

    with {:ok, asked} <- answer(asked, collision),
         {kept, moves} = asked |> Enum.map(&decide(&1, corrections)) |> Enum.split_with(&kept?/1),
         {:ok, results} <- collision.(Enum.map(moves, &elem(&1, 3))),
         {:ok, moves} <- arrive(met(moves, results), collision, corrections - 1),
         do: {:ok, moves ++ kept ++ done}
  end

  # Gives the move with its contact when it is final, and without one when it needs a new sweep.
  defp decide({{id, creature, input, sweep, contact}, answers}, corrections) do
    case Runner.arrive(creature, input, contact, sweep, answers) do
      {:keep, creature} ->
        {id, creature, input, sweep, contact}

      {:redirect, creature, sweep} when corrections > 0 ->
        {id, creature, input, sweep}

      refused ->
        {creature, contact} = refused |> elem(1) |> Runner.stay()
        {id, creature, input, sweep, contact}
    end
  end

  defp kept?(move), do: tuple_size(move) == 5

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
end
