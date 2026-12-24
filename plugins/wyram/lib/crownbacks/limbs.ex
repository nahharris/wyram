defmodule Wyram.Crownbacks.Limbs do
  @moduledoc "Articulated legs with separate forearm and shin bones."
  import Wyram.Crownbacks.Geometry
  alias Wyram.Crownbacks.Plates

  def thigh(body) do
    half = elem(body.hindleg, 0) / 2
    shaft({0, -0.4, -half}, {0, 0.4, half}, 1.56)
  end

  def bones(body, pose, which \\ :all) do
    shoulder = hd(pose.chest).at
    pelvis = Enum.at(pose.sacrum, 1).at

    for s <- [-1, 1] do
      socket = shoulder.({s * 10.6, -10, -1.8})
      fan = add(socket, mul(unit(sub(shoulder.({s * 7, 3, 9}), socket)), body.blade))
      hip = pelvis.({s * 6.4, -4.5, 0})
      crest = pelvis.({s * 5.3, 2, 0})

      [
        beam(socket, fan, {1.45, 2.6}),
        beam(mix(socket, fan, 0.25), shoulder.({s * 8, 1, 11}), {1, 2.25}),
        beam(fan, shoulder.({s * 6, 5, 5}), 2),
        leg(socket, shoulder, body.foreleg, body.foot, pose.pose, s, 1),
        if which == :all do
          [
            beam(pelvis.({s * 4, 0, -body.hip / 2}), pelvis.({s * 4, 0, body.hip / 2}), 2.2),
            beam(hip, crest, {2.55, 2}),
            beam(hip, pelvis.({s * 2, -1, 3}), 1.4),
            Plates.shield(body.fused, fn p -> add(crest, sub(pelvis.(p), pelvis.({0, 0, 0}))) end),
            leg(hip, pelvis, body.hindleg, body.foot, pose.pose, s, -1)
          ]
        else
          []
        end
      ]
    end
  end

  # Solve in the forward/down plane. The two solutions put the elbow behind
  # the shoulder and the knee ahead of the hip. On its flank the legs unfold.
  defp leg(socket, at, {upper, lower, partner, metapodial}, foot, pose, s, sign) do
    vector = fn p -> sub(at.(p), at.({0, 0, 0})) end
    forward = vector.({0, 0, -1})
    out = vector.({s, 0, 0})

    {down, reach} =
      if pose == :side do
        # Let the upper pair fall across the lower legs.
        distance = (upper + lower) * 0.93
        drop = min(elem(socket, 1) - 1.35, distance * 0.91)
        {a, _, b} = vector.({0, -1, 0})
        horizontal = unit({a, 0, b})

        {unit(add(mul(horizontal, :math.sqrt(distance * distance - drop * drop)), {0, -drop, 0})),
         distance}
      else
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
    side = mul(out, 1.12)
    second = add(wrist, side)
    elbow = add(second, mul(unit(sub(hinge, wrist)), partner))
    toes = if pose == :side, do: vector.({0, -1, 0}), else: unit(add(forward, mul(out, 0.39)))

    [
      shaft(socket, hinge, 1.56),
      shaft(sub(hinge, side), sub(wrist, side), 1.04),
      shaft(elbow, second, 0.79),
      foot(wrist, toes, out, metapodial, foot)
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

  defp foot(wrist, toes, out, long, {joint, count, chain}) do
    [
      beam(sub(wrist, out), add(wrist, out), joint / 2),
      for i <- 1..count do
        offset = i - (count + 1) / 2
        start = add(wrist, mul(out, offset * 1.3))
        direction = unit(add(toes, mul(out, offset * 0.21)))
        knuckle = add(start, mul(direction, long))

        [
          beam(start, knuckle, {0.65, 0.78}),
          for j <- 1..3 do
            a = add(knuckle, mul(direction, (j - 1) * chain / 3))
            beam(a, add(a, mul(direction, chain / 3)), {0.64, if(j == 3, do: 0.89, else: 0.74)})
          end
        ]
      end
    ]
  end
end
