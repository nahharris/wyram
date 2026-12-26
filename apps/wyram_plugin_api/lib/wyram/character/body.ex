defmodule Wyram.Character.Body do
  @moduledoc """
  What a creature is made of, apart from its abilities.

  `radius` is half the body's width in blocks. `postures` gives the height and the eye height of
  each posture the creature has, in blocks; `:stand` is required. `gravity` is in blocks per second
  squared. `max_speed` limits speed sideways and up, and `max_fall_speed` limits falling, both in
  blocks per second. No ability can pass these limits.

  `weight` counts only when bodies act on each other: a push moves a body by the push divided by its
  weight. A dwarf weighs 1. It never changes how the creature itself moves.

  `parts` names the parts of the body from bottom to top, as `{begins, weak}`. `begins` is where a part
  begins, as a part of the height, and `weak` how many times the harm of a strike counts there. The
  lowest one begins at 0.

  `buoyancy` says what the body does in a liquid like water when nothing else moves it: 1.0 hovers, more
  floats up and less sinks. The liquid's own buoyancy counts too: the two are multiplied.
  """
  alias Wyram.Character.{Plain, Settings}

  @postures [:stand, :crouch, :prone]
  @rules [
    radius: {0.28, {:number, 0.1, 2.0}},
    gravity: {36.0, {:number, 0.0, 100.0}},
    max_speed: {30.0, {:number, 0.01, 100.0}},
    max_fall_speed: {40.0, {:number, 0.01, 100.0}},
    weight: {1.0, {:number, 0.1, 100.0}},
    # Floats up slowly in water, by about half a block per second.
    buoyancy: {1.06, {:number, 0.0, 10.0}}
  ]

  defstruct Enum.map(@rules, fn {name, {default, _}} -> {name, default} end) ++
              [
                postures: %{stand: {1.8, 1.62}, crouch: {1.0, 0.85}, prone: {0.6, 0.45}},
                parts: %{legs: {0.0, 1.0}, body: {0.35, 1.0}, head: {0.7, 2.0}}
              ]

  @type posture :: :stand | :crouch | :prone
  @type t :: %__MODULE__{
          radius: number(),
          gravity: number(),
          max_speed: number(),
          max_fall_speed: number(),
          weight: number(),
          buoyancy: number(),
          postures: %{optional(posture()) => {height :: number(), eye_height :: number()}},
          parts: %{optional(atom()) => {begins :: number(), weak :: number()}}
        }

  @doc "Names of all postures a body can have, from tallest to lowest."
  @spec postures() :: [posture()]
  def postures, do: @postures

  @spec new!(map()) :: t()
  def new!(fields) do
    body = Settings.build!(__MODULE__, fields)

    case validate(body) do
      :ok -> body
      {:error, message} -> raise ArgumentError, message
    end
  end

  @spec validate(term()) :: :ok | {:error, String.t()}
  def validate(%__MODULE__{} = body) do
    with :ok <- Settings.check(body, @rules, [:postures, :parts]),
         :ok <- check_parts(body.parts),
         {:error, message} <- check_postures(body.postures),
         do: {:error, "#{inspect(__MODULE__)}: #{message}"}
  end

  def validate(other), do: {:error, "#{inspect(other)} is not a #{inspect(__MODULE__)}"}

  @doc false
  # The part at this height, as a part of the whole height, and how weak it is.
  def part(body, at) do
    {name, {_, weak}} =
      body.parts
      |> Enum.filter(fn {_, {begins, _}} -> begins <= at or begins == 0 end)
      |> Enum.max_by(fn {_, {begins, _}} -> begins end)

    {name, weak}
  end

  defp check_parts(parts) when is_non_struct_map(parts) and map_size(parts) <= 8 do
    lowest = Enum.count(parts, &match?({_, {begins, _}} when begins == 0, &1))

    if lowest == 1 and Enum.all?(parts, &part?/1),
      do: :ok,
      else: parts_error(parts)
  end

  defp check_parts(parts), do: parts_error(parts)

  defp parts_error(parts) do
    {:error,
     "#{inspect(__MODULE__)}: parts must have up to 8 names with {begins, weak}, from 0 to 1 and from 0 " <>
       "to 5, and exactly one that begins at 0, got #{inspect(parts)}"}
  end

  defp part?({name, {begins, weak}}),
    do: Plain.name?(name) and Plain.number?(begins, 0, 1) and Plain.number?(weak, 0, 5)

  defp part?(_), do: false

  defp check_postures(%{stand: _} = postures) do
    unknown = Map.keys(postures) -- @postures
    bad = Enum.find(postures, fn {_, size} -> not size?(size) end)
    heights = for name <- @postures, {:ok, {height, _}} <- [Map.fetch(postures, name)], do: height

    cond do
      unknown != [] ->
        {:error, "postures has unknown #{inspect(hd(unknown))}; use :stand, :crouch or :prone"}

      bad != nil ->
        {:error,
         "postures #{elem(bad, 0)} must be {height, eye_height} with a height from 0.1 to 8.0 " <>
           "and the eyes inside it, got #{inspect(elem(bad, 1))}"}

      heights != Enum.sort(heights, :desc) ->
        {:error, "postures must not get taller from :stand to :crouch to :prone"}

      true ->
        :ok
    end
  end

  defp check_postures(_), do: {:error, "postures must be a map with at least :stand"}

  defp size?({height, eye}) when is_number(height) and is_number(eye),
    do: height >= 0.1 and height <= 8.0 and eye > 0 and eye < height

  defp size?(_), do: false
end
