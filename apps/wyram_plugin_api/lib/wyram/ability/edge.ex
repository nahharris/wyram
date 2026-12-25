defmodule Wyram.Ability.Edge do
  @moduledoc """
  An edge to hold on to: the top of a wall with free space above it. This is a helper for abilities,
  not an ability itself. It uses only the public contract.

  `into` is the direction from the creature into the wall, along the X or the Z axis. `face` is where
  the wall begins in that direction, and `top` how high the edge is, once that is known. Two small
  bodies in place of the hands feel for it, so the creature's own body has to fit only where it goes.
  """
  alias Wyram.Ability.Vector
  alias Wyram.Character.{Contact, Query, Touch, Turn}

  @enforce_keys [:into, :face, :top]
  defstruct [:into, :face, :top]

  @type t :: %__MODULE__{into: {float(), float()}, face: float(), top: float() | nil}
  @type vector :: {number(), number(), number()}

  # How close a wall has to be before the hands reach for it.
  @near 0.25
  # How close a wall has to be for the feet to kick it.
  @against 0.05
  # The half width and the height of a hand, and how far behind the face it feels.
  @hand 0.1
  @behind 0.11
  # How high above an edge the hands start to feel for it.
  @above 0.05
  @same 1.0e-6
  # A liquid this deep, as a part of the standing height, carries a creature.
  @deep 0.75
  # One question can go 8 blocks far.
  @reach 8.0

  @doc "The direction along an axis that is closest to where the player moves, or nil."
  @spec toward(Wyram.Character.Input.t()) :: {float(), float()} | nil
  def toward(%{forward: forward, right: right}) when forward == 0 and right == 0, do: nil

  def toward(%{yaw: yaw, forward: forward, right: right}) do
    {x, z} = Vector.level(yaw, forward, right)
    if abs(x) >= abs(z), do: {sign(x), 0.0}, else: {0.0, sign(z)}
  end

  defp sign(value), do: if(value < 0, do: -1.0, else: 1.0)

  @doc "How far something points into the wall, from -1 to 1."
  @spec into(t(), {number(), number()}) :: float()
  def into(%{into: {dx, dz}}, {x, z}), do: x * dx + z * dz

  @doc "The yaw of a body that faces the wall."
  @spec yaw(t()) :: float()
  def yaw(%{into: {x, z}}), do: :math.atan2(x, -z)

  @doc "How far a place is in the direction of the wall, and to the right along it."
  @spec split(t(), vector()) :: {float(), float()}
  def split(%{into: {dx, dz}}, {x, _, z}), do: {x * dx + z * dz, z * dx - x * dz}

  @doc "The opposite of `split/2`, at a height."
  @spec place(t(), {number(), number()}, number()) :: vector()
  def place(%{into: {dx, dz}}, {far, side}, y),
    do: {far * dx - side * dz, y, far * dz + side * dx}

  @doc """
  The height from which a creature's reach counts: the ground it was on last. `before` is what this
  gave in the step before, or nil. Keep it in the ability's own state and ask in every step.

  Abilities that climb share this rule, so they agree without knowing each other. Something else, such
  as a flight, can carry a creature higher than its reach. Then the height follows it. Ground that
  throws the creature up again counts too, although it never stands there. What carries the
  creature, such as a rope, is as good as ground under its feet; see `carried?/1`.

  `afloat` is what `afloat?/2` says. The surface takes the place of the ground then.
  """
  @spec ground(Turn.t(), number() | nil, number(), boolean()) :: number()
  def ground(turn, before, reach, afloat \\ false)

  def ground(%{creature: %{position: {_, y, _}}, contact: contact}, _before, _reach, true),
    do: y + contact.immersion.depth

  def ground(%{creature: %{position: {_, y, _}, grounded: true}}, _before, _reach, _), do: y

  def ground(%{creature: %{position: {_, y, _}}} = turn, before, reach, _),
    do: if(before == nil or thrown?(turn) or carried?(turn), do: y, else: max(before, y - reach))

  @doc """
  How far the hands of a creature reach above its feet. It is `arms` in the settings of the ability, as a
  part of the standing height. Abilities that climb together need the same.
  """
  @spec arms(Turn.t()) :: number()
  def arms(%{creature: creature, settings: settings}),
    do: settings.arms * elem(creature.body.postures.stand, 0)

  @doc "Whether the ground threw the creature up in the last step, as a `Wyram.Ability.Bounce` does."
  @spec thrown?(Turn.t()) :: boolean()
  # A jump leaves the ground before the step touches it, so only a bounce meets it on the way up.
  def thrown?(%{creature: %{grounded: grounded, velocity: {_, up, _}}, contact: contact}),
    do: up > 0 and not grounded and contact != nil and contact.grounded

  @doc """
  Whether something carried the creature through the air in the last step, as the rope of a
  `Wyram.Ability.Hook` does. An ability says so with `carried: true` in `Wyram.Character.Turn.move/2`.
  """
  @spec carried?(Turn.t()) :: boolean()
  def carried?(%{creature: %{grounded: grounded, carried: carried}}), do: carried and not grounded

  @doc """
  Whether a liquid carries the creature. That begins where the liquid is too deep to wade in or the
  creature is all under, and ends when it stands or is out. `before` is what this gave in the step
  before.
  """
  @spec afloat?(Turn.t(), boolean()) :: boolean()
  def afloat?(%{creature: %{grounded: false}, contact: %{immersion: %{} = wet}} = turn, before),
    do:
      before or wet.part == 1.0 or wet.depth >= @deep * elem(turn.creature.body.postures.stand, 0)

  def afloat?(_turn, _before), do: false

  @doc """
  Questions about the wall that the creature leans on in this direction, and whether it has an edge up
  to `height` blocks above the feet.
  """
  @spec lean(Turn.t(), {float(), float()}, number()) :: %{atom() => Query.t()}
  def lean(%{creature: %{position: {_, y, _}}} = turn, into, height) do
    {edge, _} = wall(turn, into)
    height = min(height, @reach)
    hands = feel(turn, edge, side(edge, turn), {y + height, height})

    hands
    |> Map.take([:left, :right])
    |> Map.put(:wall, Query.sweep(turn, place(edge, {@against, 0.0}, 0.0)))
  end

  @doc """
  The wall that the answers to `lean/3` show, with the `Wyram.Character.Touch` of its blocks, or nil.
  Its `top` is nil when it has no edge up to that height.
  """
  @spec leaned(Turn.t(), {float(), float()}) :: {t(), Touch.t()} | nil
  def leaned(%{answers: %{wall: %{unavailable: false} = wall} = answers} = turn, into) do
    touch = Contact.wall(wall)

    if wall.blocked != {false, false, false} and not touch.connecting do
      {edge, _} = wall(turn, into)
      {%{edge | top: top(answers)}, touch}
    end
  end

  def leaned(_turn, _into), do: nil

  @doc """
  Questions about an edge in this direction, up to `arms` blocks above the feet, at which the creature
  would hang `drop` blocks below it.
  """
  @spec look(Turn.t(), {float(), float()}, number(), number()) :: %{atom() => Query.t()}
  def look(%{creature: %{position: {_, y, _}}} = turn, into, arms, drop) do
    {edge, gap} = wall(turn, into)
    arms = min(arms, @reach)
    here = place(edge, beside(edge, turn), y)

    Map.merge(feel(turn, edge, side(edge, turn), {y + arms, arms}), %{
      wall: Query.sweep(turn, place(edge, {gap, 0.0}, 0.0), posture: :stand),
      down: Query.sweep(turn, {0.0, -min(drop, @reach), 0.0}, from: here, posture: :stand),
      up: Query.sweep(turn, {0.0, max(arms - drop, 0.0), 0.0}, from: here, posture: :stand)
    })
  end

  @doc """
  The edge that the answers to `look/4` show, or nil. `room` says whether the creature can hang there.
  """
  @spec found(Turn.t(), {float(), float()}, number()) :: {t(), room :: boolean()} | nil
  def found(%{answers: %{wall: wall, down: down, up: up} = answers} = turn, into, drop) do
    {edge, gap} = wall(turn, into)

    with true <- gap <= @near and Contact.clear?(wall),
         top when top != nil <- top(answers) do
      {_, low, _} = down.position
      {_, high, _} = up.position
      known = not (down.unavailable or up.unavailable)
      place = top - drop
      {%{edge | top: top}, known and place >= low - @same and place <= high + @same}
    else
      _ -> nil
    end
  end

  def found(_turn, _into, _drop), do: nil

  defp top(%{left: left, right: right}) do
    case {height(left), height(right)} do
      {nil, top} -> top
      {top, nil} -> top
      {left, right} -> max(left, right)
    end
  end

  # Whole blocks begin at whole numbers.
  defp wall(%{creature: %{radius: radius, position: position}}, into) do
    edge = %__MODULE__{into: into, face: 0.0, top: nil}
    {far, _} = split(edge, position)
    face = Float.ceil(far + radius - @same)
    {%{edge | face: face}, face - radius - far}
  end

  @doc "Where the creature is along the wall when it touches it."
  @spec beside(t(), Turn.t()) :: {float(), float()}
  def beside(edge, turn), do: {edge.face - turn.creature.radius, side(edge, turn)}

  @doc "How far to the right along the wall the creature is."
  @spec side(t(), Turn.t()) :: float()
  def side(edge, turn), do: edge |> split(turn.creature.position) |> elem(1)

  @doc "Questions about the edge under both hands of a creature that is `side` along the wall."
  @spec hold(Turn.t(), t(), number()) :: %{atom() => Query.t()}
  def hold(turn, edge, side), do: feel(turn, edge, side, {edge.top + @above, 2 * @above})

  defp feel(turn, edge, side, height) do
    out = spread(turn)

    # The last two are just past the hands, and notice an edge that ends under a hand.
    %{
      left: hand(turn, edge, side - out, height),
      right: hand(turn, edge, side + out, height),
      left_end: hand(turn, edge, side - out - 2 * @hand, height),
      right_end: hand(turn, edge, side + out + 2 * @hand, height)
    }
  end

  defp hand(turn, edge, side, {from, down}) do
    Query.sweep(turn, {0.0, -down, 0.0},
      from: place(edge, {edge.face + @behind, side}, from),
      size: {@hand, @hand}
    )
  end

  # How far the middle of each hand is from the middle of the body.
  defp spread(%{creature: %{radius: radius}}), do: min(radius * 0.9, 0.4)

  @doc "Questions about the edge for a creature that moves by `step` to the right along the wall."
  @spec ahead(Turn.t(), t(), number()) :: %{next: Query.t(), end: Query.t()}
  def ahead(turn, edge, step) do
    out = spread(turn) + abs(step)
    way = if step < 0, do: -1, else: 1
    height = {edge.top + @above, 2 * @above}
    side = side(edge, turn)

    # The second one is just past the first hand, and notices the end of the edge there.
    %{
      next: hand(turn, edge, side + way * out, height),
      end: hand(turn, edge, side + way * (out + 2 * @hand), height)
    }
  end

  @doc "Whether the answers to `ahead/3` leave the hand that goes first on the edge."
  @spec goes_on?(Turn.t(), t()) :: boolean()
  def goes_on?(%{answers: %{next: next, end: past}}, edge),
    do: held?(edge, next) and goes_past?(edge, past)

  def goes_on?(_turn, _edge), do: false

  # An edge that goes on or gets higher holds the whole hand before it.
  defp goes_past?(edge, contact),
    do:
      contact.blocked == {true, true, true} or
        (height(contact) || edge.top - 1) >= edge.top - @same

  defp held?(edge, contact), do: (top = height(contact)) != nil and abs(top - edge.top) < @same

  # What a hand came down on, or nil when there is nothing, no room for it, or missing terrain.
  # The grip and shimmy rules assume whole cell edges.
  defp height(%{touched: {_, %Touch{connecting: true}, _}}), do: nil

  defp height(%{blocked: {false, true, false}, unavailable: false, position: {_, top, _}}),
    do: top

  defp height(_), do: nil

  @doc """
  Where along the wall both hands hold on, as close as possible to where the creature is, or nil when
  neither does. The answers are those to `look/4` or `hold/3`.
  """
  @spec grip(Turn.t(), t()) :: float() | nil
  def grip(%{answers: %{left: left, right: right} = answers} = turn, edge) do
    side = side(edge, turn)

    # From the middle of the body to the outer side of a hand. That is at most half a block, so the
    # edge can end in only one place there.
    out = spread(turn) + @hand
    {left, right} = {held?(edge, left), held?(edge, right)}

    if left or right do
      side
      |> then(
        &if left and goes_past?(edge, answers.left_end),
          do: &1,
          else: max(&1, Float.ceil(side - out - @same) + out)
      )
      |> then(
        &if right and goes_past?(edge, answers.right_end),
          do: &1,
          else: min(&1, Float.floor(side + out + @same) - out)
      )
    end
  end
end
