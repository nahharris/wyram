defmodule Wyram.Character.Step do
  @moduledoc """
  One simulation step for many creatures at once. The owner injects terrain as a function that
  answers a batch of packed sweeps and rays. Each entry is an ID, a creature and its input, or nil for a
  creature that decides for itself.

  Each phase gathers the questions of all creatures into one batch: what abilities ask, room for a
  new posture, the sweep that moves the bodies, and what abilities ask and correct about the
  arrival. See `Wyram.Ability` for what runs in between. Creatures that walk against a low lip share
  two more batches that bring them up, and strikes that touch somebody share one that asks whether the
  line is clear. Without any there are none.
  """
  alias Wyram.Ability.Vector
  alias Wyram.Character.{Breath, Lip, Posture, Query, Runner, State, Strikes, Survival}
  alias Wyram.Character.Profile, warn: false

  # How many sweeps and rays one terrain call takes.
  @batch 256
  # How often abilities can correct where one step ends.
  @corrections 2
  # How far a creature sees others on each axis. `Query` reaches as far.
  @sight 64
  # The world ends this far from its origin on every axis. Terrain blocks there like a wall.
  @limit 1.0e6

  defmacrop instrument(kind, items, call) do
    if Mix.env() == :prod do
      call
    else
      quote do
        if Process.get(:wyram_step_profile) do
          Profile.measure(unquote(kind), unquote(items), fn -> unquote(call) end)
        else
          unquote(call)
        end
      end
    end
  end

  defmacrop profile(entries, do: work) do
    if Mix.env() == :prod do
      work
    else
      quote do
        if Process.get(:wyram_step_profile) do
          Profile.step(unquote(entries), fn -> unquote(work) end)
        else
          unquote(work)
        end
      end
    end
  end

  def advance(entries, terrain) do
    profile entries do
      collision = &sweep(&1, terrain)
      {entries, waiting} = Enum.split_with(entries, fn {_, body, _} -> is_nil(body.respawn) end)
      entries = Enum.map(entries, &inside/1)

      with {:ok, wishes} <- update(entries, collision),
           {:ok, ready} <- postures(wishes, collision),
           moves = Enum.map(ready, &move/1),
           {:ok, results} <- collision.(Enum.map(moves, &elem(&1, 3))),
           {:ok, moves} <- climb(met(moves, results), collision),
           {:ok, moves} <- arrive(moves, collision, @corrections),
           {:ok, submerged} <- Breath.submerged(moves, collision),
           settled = Map.new(moves, &settle(&1, entries, submerged)),
           {:ok, bodies} <- Strikes.land(settled, collision) do
        # Strikes land where the step left everyone. Whoever died comes back only then, so that nobody is
        # struck at the start for a place they already left. Those still waiting take no part.
        bodies = Map.new(bodies, fn {id, body} -> {id, Survival.respawn(body, collision)} end)

        {:ok,
         Enum.reduce(waiting, bodies, fn {id, body, _}, acc ->
           Map.put(acc, id, Survival.respawn(State.freeze(body), collision))
         end)}
      end
    end
  end

  # Where terrain is missing the step did not happen. Abilities forget what they made of it, so that no
  # press of a key is lost.
  defp settle({id, _, input, _, %{unavailable: true} = contact}, entries, _submerged) do
    {_, creature, _} = List.keyfind(entries, id, 0)
    {id, Runner.settle(creature, input, contact, false)}
  end

  defp settle({id, creature, input, _, contact}, _entries, submerged),
    do: {id, Runner.settle(creature, input, contact, Map.get(submerged, id, false))}

  # Brings back a creature that is past the end of the world, where it could never move again.
  defp inside({_, %{position: {x, y, z}}, _} = entry)
       when abs(x) <= @limit and abs(y) <= @limit and abs(z) <= @limit,
       do: entry

  defp inside({id, %{position: {x, y, z}} = creature, input}),
    do: {id, %{creature | position: {inside(x), inside(y), inside(z)}}, input}

  defp inside(value), do: value |> max(-@limit) |> min(@limit)

  @doc false
  # Any number of sweeps and rays, in as many terrain calls as that takes.
  def batched(questions, terrain), do: sweep(questions, terrain)

  defp sweep([], _terrain), do: {:ok, []}

  defp sweep(sweeps, terrain) do
    case Enum.split(sweeps, @batch) do
      {batch, []} ->
        instrument(:batch, batch, terrain.(batch))

      {batch, others} ->
        with {:ok, results} <- instrument(:batch, batch, terrain.(batch)),
             {:ok, rest} <- sweep(others, terrain),
             do: {:ok, results ++ rest}
    end
  end

  defp update(entries, collision) do
    asked =
      Enum.map(entries, fn {id, creature, input} ->
        {creature, input} = Runner.begin(creature, input, fn -> others(id, creature, entries) end)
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

  # Who else is near a creature, for its decisions.
  defp others(id, %{position: position}, entries) do
    near =
      for {other, body, input} <- entries,
          other != id,
          {x, y, z} = Vector.sub(body.position, position),
          abs(x) <= @sight and abs(y) <= @sight and abs(z) <= @sight do
        {x * x + y * y + z * z,
         %{
           id: other,
           position: body.position,
           velocity: body.velocity,
           radius: body.radius,
           height: body.height,
           played: input != nil
         }}
      end

    near |> Enum.sort() |> Enum.map(&elem(&1, 1))
  end

  # Answers the questions of all creatures together and hands each creature its own.
  defp answer(asked, collision) do
    queries = Enum.flat_map(asked, &elem(&1, 1))

    with {:ok, answers} <- instrument(:answer, queries, Query.answer(queries, collision)) do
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

  defp met(moves, results, contact \\ &Runner.contact/3) do
    Enum.zip_with(moves, results, fn {id, creature, input, sweep}, result ->
      {id, creature, input, sweep, contact.(creature, sweep, result)}
    end)
  end

  # Walking goes up a low lip by itself. Abilities then see the arrival on top of it.
  defp climb(moves, collision) do
    {lips, others} =
      Enum.split_with(moves, fn {_, creature, _, _, contact} -> Lip.meets?(creature, contact) end)

    if lips == [], do: {:ok, moves}, else: climb(lips, others, collision)
  end

  defp climb(lips, others, collision) do
    sweeps = Enum.map(lips, &elem(&1, 3))

    with {:ok, risen} <- collision.(Enum.map(sweeps, &Lip.rise/1)),
         across = Enum.zip_with(sweeps, risen, &Lip.across/2),
         {:ok, results} <- collision.(across) do
      climbed =
        Enum.zip_with([lips, across, results], fn [move, way, result] ->
          {id, creature, input, sweep, contact} = move
          {id, creature, input, sweep, Lip.contact(creature, sweep, contact, way, result)}
        end)

      {:ok, climbed ++ others}
    end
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

      sweeps = Enum.map(staying ++ moves, &elem(&1, 3))

      with {:ok, results} <- collision.(Enum.map(staying, &here/1) ++ sweeps),
           {here, results} = Enum.split(results, length(staying)),
           {below, results} = Enum.split(results, length(staying)),
           {:ok, moves} <- climb(met(moves, results), collision),
           {:ok, moves} <- arrive(moves, collision, corrections - 1),
           do:
             {:ok, moves ++ met(staying, Enum.zip(here, below), &Runner.stayed/3) ++ kept ++ done}
    end
  end

  # Tells how deep a creature that stays is in a liquid.
  defp here({_, _, _, {from, _, radius, height}}), do: {from, {0.0, 0.0, 0.0}, radius, height}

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
         result =
           Map.get(approvals, id, {body.position, {false, false, false}, false, {nil, nil, nil}})

         {id, Posture.approve(body, wanted, result), input}
       end)}
    end
  end
end
