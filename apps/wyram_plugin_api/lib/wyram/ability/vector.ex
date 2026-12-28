defmodule Wyram.Ability.Vector do
  @moduledoc """
  Directions and vectors. This is a helper for abilities, not an ability itself.

  The world has X to the east, Y up and Z to the south. A yaw of 0 looks along -Z and grows to the
  right, and a positive pitch looks up. Both are in radians. Use these functions instead of working the
  directions out again, so that every ability means the same by forward and right:

      {x, z} = Vector.level(input.yaw, input.forward, input.right)
  """

  @type vector :: {number(), number(), number()}

  @doc """
  The direction on the ground, as `{x, z}`, of something that is `forward` blocks ahead and `right`
  blocks to the right of a look along `yaw`. It is as long as `{forward, right}`.
  """
  @spec level(number(), number(), number()) :: {float(), float()}
  def level(yaw, forward, right) do
    {sin, cos} = {:math.sin(yaw), :math.cos(yaw)}
    {sin * forward + cos * right, sin * right - cos * forward}
  end

  @doc "The opposite of `level/3`: how far `{x, z}` goes ahead and to the right, as `{forward, right}`."
  @spec split(number(), {number(), number()}) :: {float(), float()}
  def split(yaw, {x, z}) do
    {sin, cos} = {:math.sin(yaw), :math.cos(yaw)}
    {sin * x - cos * z, cos * x + sin * z}
  end

  @doc "Like `level/3`, but forward goes along the look, also up and down."
  @spec aim(number(), number(), number(), number()) :: vector()
  def aim(yaw, pitch, forward, right) do
    {x, z} = level(yaw, forward * :math.cos(pitch), right)
    {x, forward * :math.sin(pitch), z}
  end

  @doc "The direction of a look, 1 long."
  @spec look(number(), number()) :: vector()
  def look(yaw, pitch), do: aim(yaw, pitch, 1.0, 0.0)

  @doc "The look along a vector, as `{yaw, pitch}`. It is the opposite of `look/2`."
  @spec facing(vector()) :: {float(), float()}
  def facing({x, y, z}), do: {:math.atan2(x, -z), :math.atan2(y, :math.sqrt(x * x + z * z))}

  @doc "One vector and another one."
  @spec add(vector(), vector()) :: vector()
  def add({x, y, z}, {a, b, c}), do: {x + a, y + b, z + c}

  @doc "The way from the second place to the first."
  @spec sub(vector(), vector()) :: vector()
  def sub({x, y, z}, {a, b, c}), do: {x - a, y - b, z - c}

  @doc "A vector that is `by` times as long."
  @spec scale(vector(), number()) :: vector()
  def scale({x, y, z}, by), do: {x * by, y * by, z * by}

  @doc "The dot product: how far one vector goes along the other, times the length of that one."
  @spec dot(vector(), vector()) :: number()
  def dot({x, y, z}, {a, b, c}), do: x * a + y * b + z * c

  @doc "How long a vector is."
  @spec size(vector()) :: float()
  def size(vector), do: :math.sqrt(dot(vector, vector))
end
