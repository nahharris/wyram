defmodule Wyram.Engine.Stacks.Known do
  @moduledoc false

  # An intentionally deep CPU workload. The additions keep its callers on
  # the stack. There is no synthetic sample or special symbol in the sampler.
  def run, do: level_10() + 1
  # Repeated recursive return addresses can collapse into one frame.
  defp level_0, do: mix(17, 1) + 1

  for depth <- 1..10 do
    defp unquote(:"level_#{depth}")(), do: unquote(:"level_#{depth - 1}")() + unquote(depth)
  end

  def mix(left, 0), do: left

  def mix(left, right) do
    mix(rem(left * 31 + right, 1_000_003), rem(right, 65_537) + 1)
  end
end
