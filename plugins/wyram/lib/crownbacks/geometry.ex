defmodule Wyram.Crownbacks.Geometry do
  @moduledoc "Local frames. X points across the body, Y up, Z toward the tail."
  alias Wyram.WorldGen.Part

  def add({x, y, z}, {a, b, c}), do: {x + a, y + b, z + c}
  def mul({x, y, z}, k), do: {x * k, y * k, z * k}
  def sub(a, b), do: add(a, mul(b, -1))
  def mix(a, b, t), do: add(a, mul(sub(b, a), t))
  def length_of({x, y, z}), do: :math.sqrt(x * x + y * y + z * z)
  def unit(v), do: mul(v, 1 / length_of(v))

  def frame(center, yaw, roll) do
    {c, s} = {:math.cos(yaw), :math.sin(yaw)}
    {u, v} = {:math.cos(roll), :math.sin(roll)}

    fn {x, y, z} ->
      across = x * u - y * v
      add(center, {across * c + z * s, x * v + y * u, z * c - across * s})
    end
  end

  def beam(a, b, r), do: %Part{from: a, to: b, radius: r}
  def ball(a, r), do: beam(a, a, r)

  def chain(points) do
    for [{a, r}, {b, s}] <- Enum.chunk_every(points, 2, 1, :discard), do: beam(a, b, {r, s})
  end

  def parts(bones, block, length) do
    k = length / 100

    for bone <- List.flatten(bones) do
      radius =
        case bone.radius do
          {a, b} -> {a * k, b * k}
          r -> r * k
        end

      %{
        bone
        | block: if(bone.block != :cut, do: block),
          from: mul(bone.from, k),
          to: mul(bone.to, k),
          radius: radius
      }
    end
  end

  def cut(a, b, r), do: %{beam(a, b, r) | block: :cut}
end
