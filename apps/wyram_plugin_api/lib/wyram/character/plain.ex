defmodule Wyram.Character.Plain do
  @moduledoc false
  # What may leave an ability: small, bounded data that arithmetic, JSON and the client can take.

  @limit 1_000_000
  @text 64
  @fields 8

  # Names reach the client as text, which these atoms would not.
  def name?(name), do: is_atom(name) and name not in [nil, true, false]

  defguard is_within(value, min, max) when is_number(value) and value >= min and value <= max
  defguardp is_bounded(value) when is_within(value, -@limit, @limit)

  def number?(value), do: is_bounded(value)
  def number?(value, min, max), do: is_within(value, min, max)

  def vector?({x, y, z}) when is_bounded(x) and is_bounded(y) and is_bounded(z), do: true
  def vector?(_), do: false

  # A place moved inside the world, which ends this far from its origin. Anything else stays as it is.
  def inside({x, y, z}) when is_number(x) and is_number(y) and is_number(z),
    do: {inside(x), inside(y), inside(z)}

  def inside(value) when is_number(value), do: value |> max(-1.0 * @limit) |> min(1.0 * @limit)
  def inside(other), do: other

  # Something to show: a name and a few fields without anything nested in them.
  def shown?({kind, data}) when is_non_struct_map(data) and map_size(data) <= @fields,
    do: name?(kind) and Enum.all?(data, fn {key, value} -> name?(key) and value?(value) end)

  def shown?(other), do: other == nil

  defp value?(value) when is_boolean(value), do: true
  defp value?(value) when is_binary(value), do: byte_size(value) <= @text and String.valid?(value)
  defp value?(value), do: number?(value) or name?(value) or vector?(value)

  # The client reads vectors as lists.
  def encode(value) when is_tuple(value), do: Tuple.to_list(value)
  def encode(value), do: value
end
