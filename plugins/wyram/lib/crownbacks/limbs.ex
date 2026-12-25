defmodule Wyram.Crownbacks.Limbs do
  @moduledoc "Articulated legs with separate forearm and shin bones."
  import Wyram.Crownbacks.Geometry
  alias Wyram.Crownbacks.Plates

  def thigh(body) do
    half = elem(body.hindleg, 0) / 2
    # It lies on its two broad ends, so there is air below the shaft.
    shaft({0, 1.2, -half}, {0, 1.6, half}, 1.56)
  end

  def claws(body) do
    # The wrist has sunk and the hide is gone, so the toes have spread. They arch out of the
    # ground and only the points of the claws touch it again.
    dry = {0.55, 0.36}

    foot(
      {0, 0.2, 4},
      {0, 0, -1},
      {1, 0, 0},
      elem(body.foreleg, 3),
      body.foot,
      :furrowhorn,
      1,
      dry
    )
  end

  def arm(body) do
    # The shoulder and wrist have both settled into the sand. Turn the
    # elbow out along the ground, with the claws still pointing down.
    leg({-4, 0.4, 5}, frame({0, 0, 0}, 0, 0), body.foreleg, body, :arm, 1, 1)
  end

  defp shoulder(:sixpeak), do: {{10.6, -10, -1.8}, {7, 3, 9}, {8, 1, 11}, {6, 5, 5}}
  defp shoulder(:furrowhorn), do: {{9.8, -4, -1}, {7, 2, 11}, {8, 1, 10}, {7, 2, 7}}
  defp shoulder(:windcomb), do: {{9.5, -10, -3}, {6, 3, 15}, {8, 0, 14}, {6, 3, 10}}

  def bones(body, pose, which \\ :all) do
    shoulder = hd(pose.chest).at
    pelvis = Enum.at(pose.sacrum, 1).at

    for s <- [-1, 1] do
      {base, top, rear, front} = shoulder(body.breed)
      point = fn {x, y, z} -> shoulder.({s * x, y, z}) end
      socket = point.(base)
      fan = add(socket, mul(unit(sub(point.(top), socket)), body.blade))
      hip = pelvis.({s * 6.4, -4.5, 0})
      crest = pelvis.({s * 5.3, 2, 0})

      [
        beam(socket, fan, {1.45, 2.6}),
        beam(mix(socket, fan, 0.25), point.(rear), {1, 2.25}),
        beam(fan, point.(front), 2),
        leg(socket, shoulder, body.foreleg, body, pose.pose, s, 1),
        if which == :all do
          [
            beam(pelvis.({s * 4, 0, -body.hip / 2}), pelvis.({s * 4, 0, body.hip / 2}), 2.2),
            beam(hip, crest, {2.55, 2}),
            beam(hip, pelvis.({s * 2, -1, 3}), 1.4),
            Plates.shield(body, body.fused, fn p ->
              add(crest, sub(pelvis.(p), pelvis.({0, 0, 0})))
            end),
            leg(hip, pelvis, body.hindleg, body, pose.pose, s, -1)
          ]
        else
          []
        end
      ]
    end
  end

  # Solve in the forward/down plane. The two solutions put the elbow behind
  # the shoulder and the knee ahead of the hip. On its flank the legs unfold.
  defp leg(socket, at, {upper, lower, partner, metapodial}, body, pose, s, sign) do
    vector = fn p -> sub(at.(p), at.({0, 0, 0})) end
    forward = vector.({0, 0, -1})
    out = vector.({s, 0, 0})
    laid = body.breed != :sixpeak
    {a, _, b} = out
    flat = unit({a, 0, b})

    {down, reach} =
      cond do
        pose == :arm ->
          {flat, 6.0}

        laid ->
          drop = elem(socket, 1) - 1.35
          spread = if body.breed == :windcomb, do: 0.9 * upper + s * 2, else: 2.5 + s
          target = add({0, -drop, 0}, mul(flat, spread))
          {unit(target), length_of(target)}

        pose == :side ->
          # Let the upper pair fall across the lower legs.
          distance = (upper + lower) * 0.93
          drop = min(elem(socket, 1) - 1.35, distance * 0.91)
          {a, _, b} = vector.({0, -1, 0})
          horizontal = unit({a, 0, b})

          {unit(
             add(mul(horizontal, :math.sqrt(distance * distance - drop * drop)), {0, -drop, 0})
           ), distance}

        true ->
          {vector.({0, -1, 0}), elem(socket, 1) - 1.35}
      end

    stride = sign * if pose == :side, do: 4 + s * 2, else: upper * 0.87 + s * 1.3
    target = add(mul(down, reach), mul(forward, stride))
    d = min(length_of(target), upper + lower - 0.01)
    along = (upper * upper - lower * lower + d * d) / (2 * d)
    across = :math.sqrt(max(0, upper * upper - along * along))
    bend = unit(sub(mul(down, stride), mul(forward, reach)))
    hinge = add(socket, add(mul(unit(target), along), mul(bend, sign * across)))
    wrist = add(socket, mul(unit(target), d))
    # Place the paired shaft across the bend, leaving room at the elbow.
    out = if laid, do: flat, else: out
    side = if pose == :arm, do: {0, 1.12, 0}, else: mul(out, 1.12)
    second = add(wrist, side)
    elbow = add(second, mul(unit(sub(hinge, wrist)), partner))

    toes =
      cond do
        pose == :side -> vector.({0, -1, 0})
        body.breed == :windcomb -> unit(add(forward, mul(out, 0.75)))
        true -> unit(add(forward, mul(out, 0.39)))
      end

    [
      shaft(socket, hinge, 1.56),
      shaft(sub(hinge, side), sub(wrist, side), 1.04),
      shaft(elbow, second, 0.79),
      foot(wrist, toes, out, metapodial, body.foot, body.breed, sign)
    ]
  end

  defp shaft(a, b, r) do
    [
      beam(mix(a, b, 0.12), mix(a, b, 0.52), {r, r * 0.72}),
      beam(mix(a, b, 0.52), mix(a, b, 0.9), {r * 0.72, r * 0.94}),
      ball(a, r * 1.27),
      ball(b, r * 1.18)
    ]
  end

  # `lift` raises the long bones from the wrist, and `splay` spreads the toes.
  defp foot(wrist, toes, out, long, bones, breed, sign, set \\ {0, 0.21}) do
    {joint, count, chain} = bones
    {lift, splay} = set

    [
      beam(sub(wrist, out), add(wrist, out), joint / 2),
      for i <- 1..count do
        offset = i - (count + 1) / 2
        start = add(wrist, mul(out, offset * 1.3))
        direction = unit(add(toes, mul(out, offset * splay)))
        knuckle = add(start, mul(add(direction, {0, lift, 0}), long))

        [
          beam(start, knuckle, {0.65, 0.78}),
          digits(breed, knuckle, direction, chain, sign)
        ]
      end
    ]
  end

  defp digits(:furrowhorn, start, direction, length, sign) do
    # Two short hinges then a hooked taper. The foreclaw takes more
    # of the same five-percent chain than the hind claw.
    step = if sign == 1, do: 0.20, else: 0.29

    {parts, _} =
      Enum.map_reduce(
        [{step, 0.48, 0.82}, {step, 0.08, 0.88}, {1 - 2 * step, -0.58, 0.14}],
        start,
        fn {share, slope, r}, point ->
          delta = mul(unit(add(direction, {0, slope, 0})), share * length)
          tip = add(point, delta)
          {beam(point, tip, {0.77, r}), tip}
        end
      )

    parts
  end

  defp digits(breed, knuckle, direction, chain, _) do
    tip = if breed == :windcomb, do: 1.15, else: 0.89

    for j <- 1..3 do
      a = add(knuckle, mul(direction, (j - 1) * chain / 3))
      beam(a, add(a, mul(direction, chain / 3)), {0.64, if(j == 3, do: tip, else: 0.74)})
    end
  end
end
