defmodule Wyram.StoneTrunks.Grove do
  @moduledoc """
  Lays the pieces of one site out on the ground.

  A recipe lists what the site holds:

  - `{:standing, radius, height, options}` is a trunk that stands.
  - `{:beside, radius, height, options}` stands against the trunk before it.
  - `{:fallen, {radius, height, options}, {radius, length, gaps}}` is a stump
    and its trunk on the ground, broken at `gaps` places.
  - `{:slab, radius, :flat | :edge}` is a disc that lies or stands on its rim.
  - `{:chips, count}` are lumps around the larger pieces.

  Every piece gets room of its own. The cuts that break one piece would break
  any other piece they reach, so nothing may stand in that room.
  """
  alias Wyram.StoneTrunks.Pieces

  # Structures reach 256 blocks from their anchor at most.
  @reach 250
  @tries 0..199

  @doc "The parts of the site, in the order in which the generator applies them."
  def parts(seed, recipe) do
    start = %{placed: [], pieces: [], early: []}

    state =
      recipe
      |> Enum.with_index()
      |> Enum.reduce(start, fn {item, index}, state -> put(item, {seed, index}, state) end)

    pieces = Enum.reverse(state.pieces)
    state.early ++ solid(pieces) ++ Enum.flat_map(pieces, & &1.cuts)
  end

  # Layer by layer over all pieces, so that the layers of each trunk keep
  # their order and equal blocks lie together in the catalog.
  defp solid(pieces) do
    pieces
    |> Enum.flat_map(& &1.solid)
    |> Enum.sort_by(fn {layer, part} -> {layer, part.block} end)
    |> Enum.map(&elem(&1, 1))
  end

  defp put(item, seed, state, middle \\ 30)

  defp put({:standing, radius, height, options}, seed, state, middle) do
    room = radius * 2.3 + 4
    at = find(state, seed, room, 40, middle, &{:circle, &1, room})
    keep(state, Pieces.standing(at, radius, height, seed, options), {:circle, at, room}, radius)
  end

  # Two trunks grown together. The smaller one comes first with its break, and
  # the larger one then closes what that break took from it.
  defp put({:beside, radius, height, options}, seed, state, _middle) do
    [%{shape: {:circle, {x, z}, _}, core: core} = host | others] = state.placed
    room = radius * 2.3 + 4

    at =
      attempt(fn try ->
        {dx, dz} = Pieces.polar(core + radius - 4, Pieces.turn(seed, {:beside, try}))
        at = {x + round(dx), z + round(dz)}
        if free?(others, {:circle, at, room}), do: at
      end)

    options = Keyword.merge([scoops: 0, splits: 0, scars: 0], options)
    piece = Pieces.standing(at, radius, height, seed, options)
    placed = [host, %{shape: {:circle, at, room}, core: radius} | others]
    %{state | placed: placed, early: state.early ++ solid([piece]) ++ piece.cuts}
  end

  defp put({:fallen, {stump, height, options}, {radius, long, gaps}}, seed, state, _middle) do
    # Alone at a site, the two lie on either side of its middle.
    middle = max(30, (radius * 2 + 28 + long - stump * 2.3 - 4) / 2)
    item = {:standing, stump, height, Keyword.merge([scars: 0], options)}
    state = put(item, {seed, :stump}, state, middle)

    %{shape: {:circle, {x, z}, room}} = hd(state.placed)

    {from, to} =
      attempt(fn try ->
        {ux, uz} = Pieces.polar(1, Pieces.turn(seed, {:fall, try}))
        near = room + radius + 10 + 10 * Pieces.draw(seed, {:near, try})
        at = fn far -> {x + round(ux * far), z + round(uz * far)} end
        ends = {at.(near), at.(near + long)}
        if free?(state.placed, capsule(ends, radius)), do: ends
      end)

    keep(state, Pieces.fallen(from, to, radius, seed, gaps), capsule({from, to}, radius), radius)
  end

  defp put({:slab, radius, lie}, seed, state, middle) do
    room = radius + 3
    at = find(state, seed, room, 12, middle, &{:circle, &1, room})
    lie = if lie == :edge, do: Pieces.turn(seed, :face), else: lie
    keep(state, Pieces.slab(at, radius, seed, lie), {:circle, at, room}, radius)
  end

  # Chips lie in the room of a larger piece, between its roots or beside it.
  defp put({:chips, count}, seed, state, _middle) do
    hosts = for %{shape: {:circle, at, room}, core: core} <- state.placed, do: {at, room, core}

    chips =
      for k <- 1..count do
        {{x, z}, room, core} =
          Enum.at(hosts, trunc(Pieces.draw(seed, {:host, k}) * length(hosts)))

        radius = 2 + 2.5 * Pieces.draw(seed, {:size, k})
        far = core + radius + 1 + (room - core - radius - 1) * Pieces.draw(seed, {:far, k})
        {dx, dz} = Pieces.polar(far, Pieces.turn(seed, {:chip, k}))
        Pieces.chip({x + round(dx), z + round(dz)}, radius, {seed, k})
      end

    %{state | pieces: Enum.reverse(chips) ++ state.pieces}
  end

  defp keep(state, piece, shape, core) do
    %{
      state
      | placed: [%{shape: shape, core: core} | state.placed],
        pieces: [piece | state.pieces]
    }
  end

  defp capsule({from, to}, radius), do: {:capsule, from, to, radius + 8}

  # The first piece stands within `middle` blocks of the middle. Each further
  # one stands beside one that is already there, up to `spread` blocks beyond
  # the room of both.
  defp find(%{placed: []}, seed, _room, _spread, middle, _shape) do
    far = middle * (0.75 + 0.25 * Pieces.draw(seed, :far))
    {x, z} = Pieces.polar(far, Pieces.turn(seed, :first))
    {round(x), round(z)}
  end

  defp find(state, seed, room, spread, _middle, shape) do
    hosts = for %{shape: {:circle, at, other}} <- state.placed, do: {at, other}

    attempt(fn try ->
      {{x, z}, other} = Enum.at(hosts, trunc(Pieces.draw(seed, {:host, try}) * length(hosts)))
      far = other + room + spread * Pieces.draw(seed, {:far, try})
      {dx, dz} = Pieces.polar(far, Pieces.turn(seed, {:angle, try}))
      at = {x + round(dx), z + round(dz)}
      if free?(state.placed, shape.(at)), do: at
    end)
  end

  defp attempt(place) do
    Enum.find_value(@tries, place) || raise ArgumentError, "the site has no room for this piece"
  end

  defp free?(placed, shape) do
    inside?(shape) and
      Enum.all?(placed, &(apart(&1.shape, shape) >= room(&1.shape) + room(shape)))
  end

  defp inside?({:circle, at, room}), do: far(at) + room <= @reach
  defp inside?({:capsule, from, to, room}), do: max(far(from), far(to)) + room <= @reach

  defp far({x, z}), do: :math.sqrt(x * x + z * z)

  defp room({:circle, _, room}), do: room
  defp room({:capsule, _, _, room}), do: room

  defp apart({:circle, a, _}, {:circle, b, _}), do: to_line(a, b, b)
  defp apart({:circle, at, _}, {:capsule, from, to, _}), do: to_line(at, from, to)
  defp apart({:capsule, _, _, _} = line, {:circle, _, _} = round), do: apart(round, line)

  # Two trunks on the ground are far enough apart if no place along either
  # comes near the other.
  defp apart({:capsule, a, b, _}, {:capsule, c, d, _}) do
    along = fn {x, z}, {u, w}, t -> {x + (u - x) * t, z + (w - z) * t} end

    Enum.min(
      for k <- 0..16, {from, to, other, end_of_other} <- [{a, b, c, d}, {c, d, a, b}] do
        to_line(along.(from, to, k / 16), other, end_of_other)
      end
    )
  end

  defp to_line({x, z}, {ax, az}, {bx, bz}) do
    {ux, uz} = {bx - ax, bz - az}
    long = ux * ux + uz * uz
    t = if long == 0, do: 0, else: (((x - ax) * ux + (z - az) * uz) / long) |> max(0) |> min(1)
    far({x - ax - ux * t, z - az - uz * t})
  end
end
