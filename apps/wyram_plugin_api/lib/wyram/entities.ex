defmodule Wyram.Entities do
  @moduledoc """
  All entities of a world, moved together in fixed steps after the creatures.

  Like `Wyram.Character.Step` this is pure. The owner of the creatures calls `launch/2` and `advance/4` and
  brings terrain as a function that answers a batch of rays and sweeps.

  In a step each entity that moves falls, goes along a straight line, and meets the first thing on it. A
  creature counts with its own way in the same step, so neither can pass through the other, however fast they
  are. An entity at rest is asked only now and then whether the block that holds it is still there.
  """
  alias Wyram.Ability.Vector
  alias Wyram.Character.{Body, Contact, Hit, Ray, Runner, State, Step}
  alias Wyram.Entity
  alias Wyram.Entity.{Projectile, Shot}

  @dt State.tick_ms() / 1000
  @most 256
  # Five minutes, and how long the pieces of a broken one are there, in steps.
  @lasts round(300 / @dt)
  @pieces round(2.5 / @dt)
  # How often one at rest looks whether its block is still there, in steps.
  @looks 10
  # How far a block holds something beyond its side, and how far from the side it stays, in blocks.
  @into 0.06
  @skin 0.001
  # Slower than this on the ground it comes to rest, in blocks per second.
  @rest 0.2
  # How often it can meet a block in one step.
  @meets 3
  # Further from everyone who plays, nothing moves, as in places that aren't loaded.
  @near 160.0
  # Whoever moves further in one step was put there.
  @jump 6.0
  # How much wider than a body the space is that a projectile meets, in blocks.
  @wide 0.05

  defstruct all: %{}, next: 1, now: 0, seed: 0, revision: 0

  @type t :: %__MODULE__{
          all: %{pos_integer() => Entity.t()},
          next: pos_integer(),
          now: non_neg_integer(),
          seed: term(),
          revision: non_neg_integer()
        }
  @type bodies :: %{String.t() => State.t()}

  @doc "No entities. `seed` decides which projectiles survive."
  @spec new(term()) :: t()
  def new(seed \\ 0), do: %__MODULE__{seed: seed}

  @doc "The most entities there are at once. Beyond that the oldest one vanishes."
  def most, do: @most

  @doc """
  Turns what the abilities of these creatures shot in this step into projectiles. Gives the creatures back
  without those shots, so that each leaves once.
  """
  @spec launch(t(), bodies()) :: {t(), bodies()}
  def launch(entities, bodies) do
    Enum.reduce(bodies, {entities, bodies}, fn
      {_, %{combat: %{shots: []}}}, both ->
        both

      {id, %{combat: %{shots: shots}} = body}, {entities, bodies} ->
        shots = if body.respawn == nil and not body.unavailable, do: shots, else: []

        entities =
          Enum.reduce(shots, entities, fn {_, shot}, all -> shoot(all, id, body, shot) end)

        {entities, Map.put(bodies, id, put_in(body.combat.shots, []))}
    end)
  end

  defp shoot(entities, by, body, shot) do
    case shot.projectile || (body.combat.weapon && body.combat.weapon.projectile) do
      nil ->
        entities

      kind ->
        look = Vector.look(body.yaw, body.pitch)
        {x, y, z} = body.position

        add(entities, %Entity{
          id: entities.next,
          kind: kind,
          position: {x, y + body.eye_height, z},
          velocity: Shot.velocity(shot, look, body.velocity),
          way: look,
          until: entities.now + @lasts,
          shot: %{
            by: by,
            left: false,
            speed: shot.speed,
            harm: shot.harm,
            push: shot.push,
            lift: shot.lift
          }
        })
    end
  end

  defp add(%{all: all} = entities, entity) do
    revision = entities.revision + 1
    all = Map.put(all, entity.id, %{entity | revision: revision})

    all =
      if map_size(all) > @most, do: Map.delete(all, all |> Map.keys() |> Enum.min()), else: all

    %{entities | all: all, next: entity.id + 1, revision: revision}
  end

  @doc """
  One step. `before` are the creatures as they were before their own step, and `bodies` as that left them.
  Gives the creatures back with the hits that they take in the next step. Where terrain can't be read nothing
  moves.
  """
  @spec advance(t(), bodies(), bodies(), (list() -> {:ok, list()} | {:error, term()})) ::
          {t(), bodies()}
  def advance(%{all: all} = entities, _before, bodies, _terrain) when all == %{},
    do: {%{entities | now: entities.now + 1}, bodies}

  def advance(entities, before, bodies, terrain) do
    entities = %{entities | now: entities.now + 1}

    kept =
      for {id, entity} <- entities.all,
          stays?(entity, entities.now, bodies),
          into: %{},
          do: {id, entity}

    entities = changed(entities, map_size(kept) != map_size(entities.all), kept)

    # In the order in which they left, so that a step always gives the same result.
    acting =
      kept
      |> Map.values()
      |> Enum.sort_by(& &1.id)
      |> Enum.map(&let_go(&1, entities.now, before, bodies))
      |> Enum.filter(&acts?(&1, entities.now, bodies))

    questions = Enum.flat_map(acting, &questions/1)

    with true <- questions != [],
         {:ok, answers} <- Step.batched(questions, terrain),
         {moved, bodies} = answer(acting, questions, answers, before, bodies, entities),
         {:ok, moved} <- go_on(moved, terrain, @meets - 1) do
      {Enum.reduce(moved, entities, &settle/2), bodies}
    else
      _ -> {entities, bodies}
    end
  end

  defp stays?(%{until: until}, now, _bodies) when until <= now, do: false
  defp stays?(%{hold: {:creature, id, _, _}}, _now, bodies), do: is_map_key(bodies, id)
  defp stays?(_entity, _now, _bodies), do: true

  defp changed(entities, false, _all), do: entities
  defp changed(entities, true, all), do: %{entities | all: all, revision: entities.revision + 1}

  defp settle({entity, _}, entities) do
    entity = if entity.hold == :loose, do: entity, else: %{entity | velocity: {0.0, 0.0, 0.0}}

    if entity == entities.all[entity.id] do
      entities
    else
      revision = entities.revision + 1

      %{
        entities
        | all: Map.put(entities.all, entity.id, %{entity | revision: revision}),
          revision: revision
      }
    end
  end

  # What is stuck in a creature falls off after its time, and when that creature died or was put elsewhere.
  defp let_go(%{hold: {:creature, id, at, way}} = entity, now, before, bodies) do
    is = bodies[id]
    was = Map.get(before, id, is)

    if now >= entity.falls or is.respawn != nil or put?(was, is),
      do: fall_off(entity, was, at, way),
      else: entity
  end

  defp let_go(entity, _now, _before, _bodies), do: entity

  defp fall_off(entity, body, at, way) do
    yaw = front(body)

    %{
      entity
      | position: Vector.add(body.position, turned(at, yaw)),
        way: turned(way, yaw),
        velocity: body.velocity,
        hold: :loose,
        falls: nil
    }
  end

  defp put?(was, is),
    do: was.epoch != is.epoch or Vector.size(Vector.sub(is.position, was.position)) > @jump

  defp front(body), do: Runner.facing(body) || body.yaw

  # From the front of a body to the world, and back with the opposite angle.
  defp turned({x, y, z}, yaw) do
    {sin, cos} = {:math.sin(yaw), :math.cos(yaw)}
    {cos * x - sin * z, y, sin * x + cos * z}
  end

  defp acts?(%{hold: {:creature, _, _, _}}, _now, _bodies), do: false

  defp acts?(%{hold: {:block, _}} = entity, now, bodies),
    do: rem(now + entity.id, @looks) == 0 and near?(entity, bodies)

  defp acts?(entity, _now, bodies), do: near?(entity, bodies)

  defp near?(entity, bodies) do
    case bodies do
      %{"player" => %{position: at}} -> Vector.size(Vector.sub(entity.position, at)) <= @near
      _ -> true
    end
  end

  # One that a block holds asks for that block. All others ask for their way and what they are in.
  defp questions(%{hold: {:block, into}, position: at}), do: [{:ray, at, into}]

  defp questions(entity) do
    {x, y, z} = entity.position

    [
      {:ray, entity.position, Vector.scale(falling(entity), @dt)},
      {{x, y - 0.05, z}, {0.0, 0.0, 0.0}, 0.1, 0.1}
    ]
  end

  defp falling(entity), do: Entity.fall(entity.velocity, entity.kind, entity.wet, @dt)

  # Gives each entity with the part of the step that it has left.
  defp answer(acting, questions, answers, before, bodies, world) do
    {moved, {bodies, _, _}} =
      Enum.map_reduce(acting, {bodies, questions, answers}, fn
        %{hold: {:block, _}} = entity, {bodies, [ray | questions], [answer | answers]} ->
          {{held(entity, ray(ray, answer)), 0.0}, {bodies, questions, answers}}

        entity, {bodies, [ray, medium | questions], [answer, around | answers]} ->
          entity = %{entity | wet: Contact.new(around, elem(medium, 1)).immersion}
          met = ray(ray, answer)
          velocity = Vector.scale(elem(ray, 2), 1 / @dt)
          {moved, bodies} = fly(entity, velocity, met, before, bodies, world)
          {moved, {bodies, questions, answers}}
      end)

    {moved, bodies}
  end

  defp ray({:ray, from, _}, answer), do: Ray.new(answer, from)

  defp held(entity, %{touch: nil, unavailable: false}), do: %{entity | hold: :loose, shot: nil}
  defp held(entity, _), do: entity

  defp fly(entity, _velocity, %{unavailable: true}, _before, bodies, _world),
    do: {{entity, 0.0}, bodies}

  defp fly(%{shot: nil} = entity, velocity, met, _before, bodies, _world),
    do: {meet(%{entity | velocity: velocity}, met, 1.0), bodies}

  defp fly(entity, velocity, met, before, bodies, world) do
    entity = %{entity | velocity: velocity, way: way(velocity, entity.way)}

    case first(entity, met, before, bodies) do
      nil ->
        entity = left(entity, met.position, bodies)
        {if(met.touch, do: miss(entity, met, world), else: meet(entity, met, 1.0)), bodies}

      {part, id, point} ->
        hit(entity, part, id, point, bodies, world)
    end
  end

  defp way(velocity, way) do
    speed = Vector.size(velocity)
    if speed > 0.01, do: Vector.scale(velocity, 1 / speed), else: way
  end

  # The first creature on the way up to the block that ended it: when, who, and where on the body.
  defp first(entity, met, before, bodies) do
    by = Vector.scale(entity.velocity, @dt)
    far = Vector.size(by)
    last = if met.touch && far > 0.0, do: min(met.distance / far, 1.0), else: 1.0

    met =
      for {id, body} <- bodies,
          body.respawn == nil,
          id != entity.shot.by or entity.shot.left,
          {part, point} <- touch(entity.position, by, last, before[id], body),
          do: {part, id, point}

    Enum.min(met, fn -> nil end)
  end

  # Seen from the body, which goes its own way in the same step.
  defp touch(from, by, last, was, body) do
    moved =
      if was == nil or put?(was, body),
        do: {0.0, 0.0, 0.0},
        else: Vector.sub(body.position, was.position)

    from = Vector.sub(from, Vector.sub(body.position, moved))
    by = Vector.sub(by, moved)
    wide = body.radius + @wide

    case Entity.meet(from, by, {-wide, 0.0, -wide}, {wide, body.height, wide}, last) do
      nil -> []
      part -> [{part, Vector.add(from, Vector.scale(by, part))}]
    end
  end

  defp left(%{shot: %{left: true}} = entity, _at, _bodies), do: entity

  defp left(%{shot: shot} = entity, at, bodies) do
    case Map.fetch(bodies, shot.by) do
      {:ok, body} ->
        if touch(at, {0.0, 0.0, 0.0}, 0.0, nil, body) == [],
          do: put_in(entity.shot.left, true),
          else: entity

      :error ->
        put_in(entity.shot.left, true)
    end
  end

  defp hit(entity, part, id, point, bodies, world) do
    %{kind: kind, shot: shot, way: way} = entity
    body = bodies[id]
    closing = Vector.dot(Vector.sub(entity.velocity, body.velocity), way)
    force = Projectile.force(closing, shot.speed)
    {name, weak} = Body.part(body.body, elem(point, 1) / body.height)
    {x, y, z} = Vector.scale(way, shot.push * force)

    hit = %Hit{
      part: name,
      kind: kind.kind,
      harm: min(shot.harm * weak * force, 100.0),
      speed: max(force, 1.0),
      push: {x, y + shot.lift * force, z}
    }

    entity = %{
      entity
      | position: Vector.add(entity.position, Vector.scale(entity.velocity, @dt * part))
    }

    entity =
      if whole?(entity, kind.survives_hit, world) do
        yaw = -front(body)
        hold = {:creature, id, turned(point, yaw), turned(way, yaw)}
        %{entity | hold: hold, falls: world.now + round(kind.clings / @dt), shot: nil}
      else
        snap(%{entity | velocity: Vector.add(body.velocity, Vector.scale(way, -2.0))}, world)
      end

    {{entity, 0.0}, Map.put(bodies, id, State.hit(body, hit))}
  end

  # A shot ends at the first block it meets. Whether it is still whole is drawn there, once.
  defp miss(entity, met, world) do
    against = -Vector.dot(entity.velocity, Entity.out(met.touch.side || :top))

    cond do
      not whole?(entity, entity.kind.survives_miss, world) ->
        meet(snap(entity, world), met, 1.0)

      met.touch.side == nil or against >= entity.kind.sticks_from ->
        {stop(%{entity | shot: nil}, met), 0.0}

      true ->
        meet(%{entity | shot: nil}, met, 1.0)
    end
  end

  defp whole?(entity, chance, world),
    do:
      Projectile.survives?(:erlang.phash2({world.seed, entity.id}, 1_000_000) / 1_000_000, chance)

  defp snap(entity, world),
    do: %{entity | broken: true, shot: nil, until: world.now + @pieces}

  # Goes on after what it met, with what is left of the step.
  defp meet(entity, %{touch: nil} = met, _left), do: {%{entity | position: met.position}, 0.0}

  # Somebody built a block around it.
  defp meet(entity, %{touch: %{side: nil}} = met, _left), do: {stop(entity, met), 0.0}

  defp meet(entity, met, left) do
    far = Vector.size(entity.velocity) * @dt * left
    left = if far > 0.0, do: left * max(1.0 - met.distance / far, 0.0), else: 0.0
    velocity = Entity.bounce(entity.velocity, entity.kind, met.touch)
    entity = %{entity | velocity: velocity}

    if met.touch.side == :top and Vector.size(velocity) < @rest,
      do: {lie(stop(entity, met)), 0.0},
      else: {%{entity | position: outside(met)}, left}
  end

  defp stop(entity, met) do
    into = Vector.scale(Entity.out(met.touch.side || :top), -@into)
    %{entity | position: outside(met), hold: {:block, into}}
  end

  defp outside(%{touch: %{side: nil}} = met), do: met.position
  defp outside(met), do: Vector.add(met.position, Vector.scale(Entity.out(met.touch.side), @skin))

  defp lie(%{way: {x, _, z}} = entity) do
    size = :math.sqrt(x * x + z * z)
    %{entity | way: if(size > 0.01, do: {x / size, 0.0, z / size}, else: {1.0, 0.0, 0.0})}
  end

  # What bounced has some of the step left.
  defp go_on(moved, _terrain, 0), do: {:ok, moved}

  defp go_on(moved, terrain, meets) do
    {going, done} =
      Enum.split_with(moved, fn {entity, left} -> left > 0.001 and entity.hold == :loose end)

    questions =
      Enum.map(going, fn {entity, left} ->
        {:ray, entity.position, Vector.scale(entity.velocity, @dt * left)}
      end)

    if going == [] do
      {:ok, moved}
    else
      with {:ok, answers} <- Step.batched(questions, terrain),
           {:ok, going} <-
             [going, questions, answers]
             |> Enum.zip_with(fn [{entity, left}, question, answer] ->
               again(entity, left, ray(question, answer))
             end)
             |> go_on(terrain, meets - 1),
           do: {:ok, done ++ going}
    end
  end

  defp again(entity, _left, %{unavailable: true}), do: {entity, 0.0}
  defp again(entity, left, met), do: meet(entity, met, left)

  @doc """
  What the client draws of each entity, with the `revision` at which it changed last. An entity in a creature
  has its place and direction as seen from the feet and the front of that body.
  """
  @spec snapshots(t()) :: [map()]
  def snapshots(entities), do: Enum.map(entities.all, fn {_, entity} -> snapshot(entity) end)

  defp snapshot(entity) do
    {state, at, way, on} =
      case entity.hold do
        {:creature, id, at, way} ->
          {:in_creature, at, way, id}

        {:block, {_, down, _}} ->
          {if(down < 0 and elem(entity.way, 1) == 0, do: :lying, else: :held), entity.position,
           entity.way, nil}

        :loose when entity.shot != nil ->
          {:flying, entity.position, entity.way, nil}

        :loose ->
          {:loose, entity.position, entity.way, nil}
      end

    %{
      id: entity.id,
      kind: entity.kind.id,
      state: state,
      at: Tuple.to_list(at),
      way: Tuple.to_list(way),
      velocity: Tuple.to_list(entity.velocity),
      on: on,
      by: entity.shot && entity.shot.by,
      broken: entity.broken,
      revision: entity.revision
    }
  end
end
