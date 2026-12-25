defmodule Wyram.Ability.Hang do
  @moduledoc """
  Grabbing an edge, hanging from it for as long as the player likes, and going over it.

  In the air, moving toward a wall grabs its edge when the hands reach it, and so does holding jump
  while looking at it. A fall past an edge counts too. While the creature hangs:

  - left and right move it along the edge, up to its end or to something in the way;
  - a new press of forward or jump pulls it up, if there is room to stand or to crouch above;
  - sneaking drops it, and it doesn't grab the same edge again before it stood somewhere;
  - jumping while it looks away leaps off in the direction of the look.

  Holding forward and jump goes over the edge without stopping, and keeps most of the speed.

  An edge can be `reach` blocks above the ground the jump started from. The hands have to get there: by
  a jump, or higher up by a `Wyram.Ability.Scramble`. Nothing the creature does here takes it higher,
  so leaping between two walls is no way up. One that something else carried higher than that, such as
  a flight, can grab the edges it falls past. A bounce off the ground takes the hands further: to
  whatever they touch at its highest point. So does a rope, while it carries the creature and when that
  lets go of it on the way up.

  ## Out of a liquid

  A creature that a liquid carries climbs out where a wall stops it, while its head is above the surface
  and it looks and moves toward the wall. It goes over the edge without a stop. Its legs lift it to a
  bank `bank` blocks above the surface, and to one `high_bank` blocks above it while jump is held. A
  thick liquid slows that down. The surface takes the place of the ground for `reach`, here and after
  leaping out. This needs no `Wyram.Ability.Swim`.

  ## Settings

  The body of the creature decides where it hangs. The hands reach up to `arms` above the feet, as a
  part of the standing height. The edge is `grip` above the feet while it hangs, as a part of the
  height of the standing eyes: below 1 the creature sees over the edge.

  Speeds are in blocks per second. `side_speed` is along the edge, `pull_speed` for a pull up from a
  hang and `over_speed` the least for going over without a stop, which keeps `keep` of the speed the
  creature came with. Hands slip when it falls faster than `catch_speed`. A leap goes `leap_speed`
  forward and `leap_height` blocks up, but never above the edge.

  ## Poses

  The body faces the wall and the look is free. The ability asks for these poses:

  - `:hang` while the creature hangs still, and `:hang_side` while it moves along the edge.
  - `:pull_up` while its height changes. The part says how high the feet are: 0 when the edge is as far
    up as the hands reach, 1 when the feet are level with it. So the hands can stay on the edge.
  - `:go_over` on the way onto the edge. The part is how much of this way is done.
  """
  use Wyram.Ability,
    settings: [
      reach: {4, {:number, 0.5, 8}},
      arms: {1.05, {:number, 0.5, 2.0}},
      grip: {0.95, {:number, 0.3, 1.5}},
      side_speed: {1.8, {:number, 0.01, 100.0}},
      pull_speed: {4.0, {:number, 0.01, 100.0}},
      over_speed: {6.0, {:number, 0.01, 100.0}},
      keep: {0.8, {:number, 0.0, 1.0}},
      catch_speed: {20.0, {:number, 0.0, 100.0}},
      leap_speed: {8.0, {:number, 0.0, 100.0}},
      leap_height: {0.6, {:number, 0.0, 8.0}},
      bank: {1.25, {:number, 0.0, 8.0}},
      high_bank: {3.0, {:number, 0.0, 8.0}}
    ],
    # `ground` is the height that the reach is measured from, and `left` the edge the creature let go
    # of. `speed` is what it had sideways before a wall stopped it. `jump` and `forward` tell a new
    # press from a held one. `edge` is what it holds, also while a menu is open and the action is over.
    # `afloat` says whether a liquid carries it, `wet` whether it took the edge from there, and `high`
    # whether it looks for a high bank next.
    state: %{
      ground: nil,
      afloat: false,
      wet: false,
      high: false,
      # Whether the creature still rises from a bounce or a rope.
      bounced: false,
      left: nil,
      speed: {0.0, 0.0},
      jump: false,
      forward: false,
      edge: nil,
      phase: nil,
      # Where the creature hangs, and which way along the wall it goes in this step.
      goal: nil,
      aside: 0,
      # Whether left and right wait for a new press, and whether they are swapped.
      locked: false,
      behind: false,
      # Whether the creature goes over without a stop, and how it fits on top.
      flow: false,
      posture: :stand,
      # Steps without getting to the place to hang.
      late: 0
    }

  alias Wyram.Ability.{Edge, Vector}

  @same 1.0e-6
  # Looking away starts a little behind the shoulder, so that a look along the wall doesn't.
  @away -0.2
  # How fast the creature gets to the place where it hangs: part of the way per second, and limits.
  @pull 14.0
  @slowest 1.5
  @fastest 8.0
  # How fast a pull up gets going, in blocks per second squared.
  @start 60.0
  # Pressing down while crossing notices the ground on top.
  @press 0.2
  # Something is in the way of a creature that takes this many steps to its place.
  @patience 40
  # How the creature can be on top.
  @postures [:stand, :crouch]
  # Time that the takeoff of a leap shows.
  @takeoff 0.08

  @impl true
  def queries(%{creature: %{unavailable: true}}), do: %{}

  def queries(%{state: %{edge: nil}} = turn) do
    if into = wanted(turn), do: Edge.look(turn, into, grasp(turn), drop(turn)), else: %{}
  end

  def queries(%{state: %{edge: edge, phase: :cross} = state} = turn) do
    {x, y, z} = turn.creature.position
    {a, _, c} = goal = landing(turn)

    %{
      ground: Query.support(turn, from: goal, posture: state.posture),
      way:
        Query.sweep(turn, {a - x, 0.0, c - z},
          from: {x, max(y, edge.top), z},
          posture: state.posture
        )
    }
  end

  def queries(%{state: %{edge: edge} = state} = turn) do
    side = Edge.side(edge, turn)
    asked = Edge.hold(turn, edge, side)

    cond do
      state.phase == :rise or pulls?(turn) ->
        Map.merge(asked, room(turn))

      state.phase == :hold and aside(turn) != 0 ->
        Map.merge(asked, Edge.ahead(turn, edge, step(turn)))

      true ->
        asked
    end
  end

  # How far along the wall the creature goes in this step.
  defp step(turn), do: aside(turn) * turn.settings.side_speed * turn.dt

  # The way up and the way over the edge, for each posture that will do.
  defp room(%{state: %{edge: edge}, creature: creature} = turn) do
    {x, y, z} = creature.position
    {a, top, c} = landing(turn)

    for posture <- @postures,
        is_map_key(creature.body.postures, posture),
        {way, from, by} <- [
          {:up, creature.position, {0.0, max(edge.top - y, 0.0), 0.0}},
          {:over, {x, top, z}, {a - x, 0.0, c - z}}
        ],
        into: %{},
        do: {{way, posture}, Query.sweep(turn, by, from: from, posture: posture)}
  end

  defp fits(answers) do
    Enum.find(@postures, fn posture ->
      Enum.all?([:up, :over], &(answers[{&1, posture}] && Contact.clear?(answers[{&1, posture}])))
    end)
  end

  # Where the creature stands after going over: as far in as it is wide, but not past one block.
  defp landing(%{state: %{edge: edge}, creature: %{radius: radius}} = turn),
    do: Edge.place(edge, {edge.face + min(radius, 0.5), Edge.side(edge, turn)}, edge.top)

  # The direction in which the hands reach for an edge.
  defp wanted(turn) do
    cond do
      not reaches?(turn) -> nil
      afloat?(turn) -> ashore(turn)
      turn.action == nil -> Edge.toward(turn.input) || ahead(turn.input)
      true -> nil
    end
  end

  defp reaches?(%{creature: %{grounded: grounded, velocity: {_, up, _}}, input: input} = turn) do
    lets_go = input.sneaking or input.crawling or input.cancel_actions
    not grounded and not lets_go and up >= -turn.settings.catch_speed
  end

  # A swimmer climbs out only with its head above the surface, where it looks and a wall stops it.
  defp ashore(%{free: false}), do: nil

  defp ashore(%{input: input, contact: %{immersion: %{part: part}} = contact}) do
    into = Edge.toward(input)
    if part < 1.0 and into != nil and not away?(into, input) and stopped?(into, contact), do: into
  end

  defp stopped?({x, _}, %{blocked: {hit_x, _, hit_z}}), do: if(x == 0, do: hit_z, else: hit_x)

  defp afloat?(turn), do: Edge.afloat?(turn, turn.state.afloat)

  # Jump alone reaches for the edge the creature looks at.
  defp ahead(%{jump_held: true} = input), do: Edge.toward(%{input | forward: 1.0, right: 0.0})
  defp ahead(_), do: nil

  defp arms(%{creature: creature, settings: settings}),
    do: settings.arms * elem(creature.body.postures.stand, 0)

  # A kick with the legs lifts a creature from a liquid to a bank, and a jump to a higher one. It
  # looks for both in turn, because something can be in the way above the lower one.
  defp grasp(%{settings: settings, state: %{high: high}} = turn) do
    bank = if turn.input.jump_held and high, do: settings.high_bank, else: settings.bank

    if afloat?(turn),
      do: max(arms(turn), turn.contact.immersion.depth + bank),
      else: arms(turn)
  end

  # How far the feet hang below the edge.
  defp drop(%{creature: creature, settings: settings} = turn),
    do: min(settings.grip * elem(creature.body.postures.stand, 1), arms(turn))

  @impl true
  def update(%{input: input} = turn) do
    afloat = afloat?(turn)
    %{state: state} = turn = put_in(turn.state.bounced, bounced?(turn))
    left = if not afloat, do: left(turn)

    surroundings = %{
      ground: ground(turn, afloat),
      left: left,
      afloat: afloat,
      high: not state.high
    }

    next = %{turn | state: Map.merge(state, surroundings)}

    next =
      cond do
        state.edge == nil -> look(next)
        turn.creature.unavailable or taken?(turn) -> release(next, nil)
        state.phase == :cross -> cross(next)
        true -> hang(next)
      end

    %{next | state: %{next.state | jump: input.jump, forward: input.forward > 0}}
  end

  defp ground(%{state: state, settings: %{reach: reach}} = turn, afloat) do
    ground = Edge.ground(turn, state.ground, reach, afloat)
    if state.bounced, do: max(ground, highest(turn) + arms(turn) - reach), else: ground
  end

  # How high the feet get in this flight.
  defp highest(%{creature: %{position: {_, y, _}, velocity: {_, up, _}, body: body}}),
    do: y + up * up / (2 * body.gravity)

  defp bounced?(%{creature: %{velocity: {_, up, _}, body: body}} = turn),
    do:
      up > 0 and body.gravity > 0 and
        (Edge.thrown?(turn) or Edge.carried?(turn) or (turn.state.bounced and turn.action == nil))

  defp left(%{creature: %{grounded: true}}), do: nil
  defp left(%{state: state}), do: state.left

  # Another ability, such as flying, took over.
  defp taken?(turn), do: turn.action != nil and not Turn.acting?(turn)

  defp look(turn) do
    with into when into != nil <- wanted(turn),
         {edge, room} <- Edge.found(turn, into, drop(turn)),
         true <- in_reach?(edge, turn),
         false <- left?(edge, turn.state.left) or clears?(edge, turn),
         turn = %{turn | state: %{turn.state | edge: edge, wet: turn.state.afloat}},
         flow = flows?(turn),
         true <- room or flow do
      grab(turn, flow)
    else
      _ -> turn
    end
  end

  defp in_reach?(%{top: top}, %{state: %{ground: ground}, settings: %{reach: reach}}),
    do: top <= ground + reach + @same

  defp left?(_edge, nil), do: false
  defp left?(edge, left), do: %{edge | top: 0} == %{left | top: 0} and edge.top > left.top - @same

  # A jump that gets over the edge on its own needs no hands.
  defp clears?(edge, %{creature: %{position: {_, y, _}, velocity: {_, up, _}, body: body}}),
    do: up > 0 and (body.gravity <= 0 or y + up * up / (2 * body.gravity) > edge.top)

  defp grab(%{state: state, input: input, creature: %{velocity: {x, _, z}}} = turn, flow) do
    %{edge: edge} = state
    right = Vector.level(input.yaw, 0.0, 1.0)

    speed =
      if Edge.into(edge, state.speed) > Edge.into(edge, {x, z}), do: state.speed, else: {x, z}

    Turn.start(
      %{
        turn
        | state: %{
            state
            | phase: :grab,
              speed: speed,
              flow: flow,
              # A key that brought the creature to the wall doesn't move it along the wall as well.
              locked: input.right != 0 and abs(Edge.into(edge, right)) > 0.7,
              behind: away?(turn),
              aside: 0,
              goal: goal(turn, Edge.grip(turn, edge)),
              late: 0
          }
      },
      :hang,
      phase: :grab
    )
  end

  defp away?(%{state: %{edge: edge}, input: input}), do: away?(edge.into, input)
  defp away?(into, %{yaw: yaw}), do: elem(Vector.split(yaw, into), 0) < @away

  # Moving into the wall with jump held. Out of a liquid it goes without jump.
  defp flows?(%{state: %{edge: edge, wet: wet}, input: input} = turn),
    do: (input.jump_held or wet) and not away?(turn) and Edge.toward(input) == edge.into

  defp jumps?(turn), do: turn.input.jump and not turn.state.jump
  defp pressed?(turn), do: jumps?(turn) or (turn.input.forward > 0 and not turn.state.forward)

  defp pulls?(turn), do: not away?(turn) and (pressed?(turn) or flows?(turn))

  # Which way along the wall the player wants to go.
  defp aside(%{input: %{right: right}} = turn) when right != 0 do
    way = if right > 0, do: 1.0, else: -1.0
    if turn.state.locked, do: 0, else: if(turn.state.behind, do: -way, else: way)
  end

  defp aside(_), do: 0

  defp release(turn, left) do
    state = %{turn.state | edge: nil, phase: nil, speed: {0.0, 0.0}, left: left, wet: false}
    Turn.stop(%{turn | state: state})
  end

  defp hang(%{state: state} = turn) do
    side = Edge.grip(turn, state.edge)

    cond do
      side == nil or state.late > @patience or turn.creature.grounded -> release(turn, nil)
      turn.input.sneaking -> act(turn, :drop)
      jumps?(turn) and away?(turn) -> act(turn, :leap)
      posture = way_up(turn) -> rise(turn, posture)
      true -> hold(turn, side)
    end
  end

  # How the creature fits on top, if it goes there now.
  defp way_up(turn),
    do: if(turn.state.phase == :rise or pulls?(turn), do: fits(turn.answers))

  # The action can be over while the controls are released.
  defp act(turn, phase) do
    turn = put_in(turn.state.phase, phase)

    if Turn.acting?(turn),
      do: %{turn | action: %{turn.action | phase: phase, target: target(turn)}},
      else: Turn.start(turn, :hang, phase: phase, target: target(turn))
  end

  # The client doesn't draw the creature past this place.
  defp target(%{state: %{phase: :grab, goal: goal}}), do: goal
  defp target(%{state: %{phase: :cross}} = turn), do: landing(turn)

  defp target(%{state: %{phase: :rise, edge: edge}} = turn),
    do: Edge.place(edge, Edge.beside(edge, turn), edge.top)

  defp target(_turn), do: nil

  defp rise(%{state: state} = turn, posture) do
    {_, y, _} = turn.creature.position
    flow = state.flow and (state.phase == :rise or flows?(turn))
    turn = %{turn | state: %{state | flow: flow, posture: posture}}
    turn |> act(if(y >= state.edge.top - @same, do: :cross, else: :rise)) |> Turn.posture(posture)
  end

  defp hold(%{state: state, input: input} = turn, side) do
    still = input.right == 0

    state = %{
      state
      | flow: false,
        locked: state.locked and not still,
        behind: if(still, do: away?(turn), else: state.behind)
    }

    goal = goal(turn, side)
    there = near?(turn.creature.position, goal)
    late = if there, do: 0, else: state.late + 1
    phase = if there, do: :hold, else: :grab
    way = if phase == :hold and Edge.goes_on?(turn, state.edge), do: aside(turn), else: 0
    act(%{turn | state: Map.merge(state, %{late: late, goal: goal, aside: way})}, phase)
  end

  defp goal(%{state: %{edge: edge}} = turn, side) do
    {far, _} = Edge.beside(edge, turn)
    Edge.place(edge, {far, side}, edge.top - drop(turn))
  end

  defp near?({x, y, z}, {a, b, c}),
    do: abs(x - a) < @same and abs(y - b) < @same and abs(z - c) < @same

  defp cross(%{answers: %{ground: ground, way: way}, state: state} = turn) do
    if Contact.clear?(way) and ground.blocked == {false, true, false} and not ground.unavailable,
      do: turn |> act(:cross) |> Turn.posture(state.posture),
      else: release(turn, nil)
  end

  defp cross(turn), do: release(turn, nil)

  @impl true
  def move(turn) do
    if Turn.acting?(turn) do
      {velocity, gravity} = velocity(turn.state.phase, turn)
      cue = if turn.state.phase == :leap, do: {:takeoff, @takeoff}
      Turn.move(turn, velocity: velocity, gravity: gravity, mode: :hang, cue: cue)
    else
      turn
    end
  end

  defp velocity(:leap, %{input: input, settings: settings, motion: motion} = turn) do
    {x, z} = Vector.level(input.yaw, settings.leap_speed, 0.0)
    {{x, leap(turn), z}, motion.gravity}
  end

  defp velocity(:drop, %{motion: motion}), do: {{0.0, 0.0, 0.0}, motion.gravity}

  defp velocity(:rise, turn), do: climb(turn)

  defp velocity(:cross, turn) do
    {x, _, z} = turn.creature.position
    {a, _, c} = landing(turn)
    {dx, dz} = turn.state.edge.into
    way = min(over(turn), abs(a - x + c - z) / turn.dt)
    {{dx * way, -@press, dz * way}, 0.0}
  end

  defp velocity(:hold, %{state: %{edge: edge, aside: way}, settings: settings}),
    do: {Edge.place(edge, {0.0, way * settings.side_speed}, 0.0), 0.0}

  # Out of a liquid it starts with the speed that brings its hands to the edge.
  defp velocity(:grab, %{state: %{flow: true, wet: true}} = turn) do
    {{x, up, z}, gravity} = climb(turn)
    {_, y, _} = turn.creature.position
    short = max(0.0, turn.state.edge.top - y - arms(turn))
    kick = :math.sqrt(2 * turn.creature.body.gravity * short) / held(turn.contact)
    {{x, max(up, kick), z}, gravity}
  end

  defp velocity(:grab, %{state: %{flow: true}} = turn), do: climb(turn)

  defp velocity(:grab, turn) do
    {x, y, z} = turn.creature.position
    {a, b, c} = turn.state.goal
    {{ease(a - x, turn), ease(b - y, turn), ease(c - z, turn)}, 0.0}
  end

  # How fast a leap goes up. The feet stay below the edge.
  defp leap(%{creature: %{position: {_, y, _}}, state: %{edge: edge}, settings: settings} = turn) do
    height = settings.leap_height |> min((edge.top - y) * 0.9) |> max(0.0)
    # A liquid can carry more than the weight.
    :math.sqrt(2 * max(0.0, turn.motion.gravity) * height)
  end

  # Along the wall up to the edge, and no further.
  defp climb(turn) do
    {x, y, z} = turn.creature.position
    {far, side} = Edge.beside(turn.state.edge, turn)
    {a, _, c} = Edge.place(turn.state.edge, {far, side}, y)
    rest = turn.state.edge.top - y
    {{ease(a - x, turn), min(lift(turn), rest / turn.dt), ease(c - z, turn)}, 0.0}
  end

  # A jump goes on as it would until it is slower than the climb.
  defp lift(%{creature: %{velocity: {_, up, _}, body: body}, settings: settings, dt: dt} = turn) do
    speed = if turn.state.flow, do: settings.over_speed, else: settings.pull_speed
    held = held(turn.contact)
    faster = min(speed / held, max(up, 0.0) + @start / held * dt)
    if turn.state.flow, do: max(faster, up - body.gravity * dt), else: faster
  end

  # How much slower a thick liquid makes the pull. It clings until half of the creature is out.
  defp held(%{immersion: %{thickness: thickness, part: part}}),
    do: 1 + max(0.0, thickness - 1) * min(1.0, 2 * part)

  defp held(_contact), do: 1.0

  defp over(%{state: %{flow: true} = state, settings: settings}),
    do: max(settings.over_speed, settings.keep * Edge.into(state.edge, state.speed))

  defp over(turn), do: turn.settings.pull_speed

  defp ease(way, %{dt: dt}) do
    speed = (abs(way) * @pull) |> max(@slowest) |> min(@fastest) |> min(abs(way) / dt)
    if way < 0, do: -speed, else: speed
  end

  @impl true
  def settle(%{contact: contact, state: state} = turn) do
    cond do
      Turn.acting?(turn) -> turn |> look_like() |> finish()
      contact.grounded -> put_in(turn.state.speed, {0.0, 0.0})
      true -> put_in(turn.state.speed, faster(state.speed, contact))
    end
  end

  # What a wall took from the creature on its way up.
  defp faster({x, z} = speed, %{blocked: {hit_x, _, hit_z}, impact: {a, _, c}})
       when hit_x or hit_z,
       do: if(a * a + c * c > x * x + z * z, do: {a, c}, else: speed)

  defp faster(speed, _contact), do: speed

  defp finish(%{state: %{phase: phase, edge: edge}} = turn) when phase in [:leap, :drop],
    do: release(turn, edge)

  defp finish(%{state: %{phase: :cross} = state, contact: contact} = turn) do
    {far, _} = Edge.split(state.edge, contact.position)
    {a, _, c} = landing(turn)
    {x, _, z} = contact.position
    there = abs(a - x + c - z) < @same or (state.flow and far > state.edge.face + 0.05)
    {hit_x, _, hit_z} = contact.blocked

    cond do
      hit_x or hit_z -> release(turn, nil)
      there and contact.grounded -> turn |> Turn.move(velocity: leaving(turn)) |> release(nil)
      there -> release(turn, nil)
      true -> turn
    end
  end

  defp finish(turn), do: turn

  # Going over without a stop also keeps the speed along the wall.
  defp leaving(%{state: %{edge: edge, speed: {x, z}} = state} = turn) do
    {_, side} = Edge.split(edge, {x, 0.0, z})
    side = if state.flow, do: side * turn.settings.keep, else: 0.0
    Edge.place(edge, {over(turn), side}, 0.0)
  end

  defp look_like(%{state: %{phase: phase}} = turn) when phase in [:leap, :drop], do: turn

  defp look_like(%{state: %{edge: edge, phase: phase}} = turn) do
    turn = Turn.face(turn, Edge.yaw(edge))
    {far, _} = Edge.split(edge, turn.contact.position)
    {_, y, _} = turn.contact.position

    case phase do
      :hold ->
        Turn.pose(turn, if(aside(turn) == 0, do: :hang, else: :hang_side))

      :cross ->
        {a, _} = Edge.split(edge, landing(turn))
        from = edge.face - turn.creature.radius
        Turn.pose(turn, :go_over, part: part((far - from) / (a - from)))

      _ ->
        Turn.pose(turn, :pull_up, part: part(1 - (edge.top - y) / arms(turn)))
    end
  end

  defp part(value), do: value |> max(0.0) |> min(1.0)
end
