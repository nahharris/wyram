defmodule Wyram.Web.SkySamples do
  @moduledoc """
  The sky above the player, sampled off the client port.

  A sample asks this page's one Wasm instance how much each biome counts at a place. The
  answer waits behind whatever terrain the instance is making, at times for seconds. The
  client port has to read input meanwhile. A character whose newest input is 250 ms old
  lets go of its keys, and a port that waited five seconds for an answer ended the session.

  So one task at a time takes the sample and sends it to the caller as `{ref, {:sky, sky}}`.
  A regular refresh while one is on its way starts no other. If the player has left the
  sampled cell, try the current cell once. Another miss waits for the next refresh so
  uninterrupted flight cannot start an endless chain of tasks. A regular refresh during
  that follow-up allows one more attempt.
  When the time or the weather changes, the one on its way is out of date. Its answer is
  dropped and exactly one more is taken, however many changes came meanwhile. A sample
  that fails frees its place, and the next refresh takes another.

  A sample takes as long as the instance needs. A call into the instance that never
  returns ends the session after 60 seconds, in `Wyram.Web.Core`.
  """
  alias Wyram.Engine.Sky

  defstruct task: nil, cell: nil, stale: false, follow_up: false

  @type place :: {number(), number(), number()}
  @type fetch :: (place() -> map())
  @type t :: %__MODULE__{
          task: Task.t() | nil,
          cell: {integer(), integer(), integer()} | nil,
          stale: boolean(),
          follow_up: boolean()
        }

  @spec new() :: t()
  def new, do: %__MODULE__{}

  @doc "The regular refresh. Takes a sample at `place` unless one is on its way."
  @spec refresh(t(), place(), fetch()) :: t()
  def refresh(samples, place, fetch \\ &Sky.at/1)
  def refresh(%{task: nil} = samples, place, fetch), do: start(samples, place, fetch)
  def refresh(samples, _place, _fetch), do: %{samples | follow_up: false}

  @doc """
  The time or the weather changed. A sample on its way no longer tells the truth, so
  `complete/5` drops it and takes another. Otherwise one is taken now.
  """
  @spec changed(t(), place(), fetch()) :: t()
  def changed(samples, place, fetch \\ &Sky.at/1)
  def changed(%{task: nil} = samples, place, fetch), do: start(samples, place, fetch)
  def changed(samples, _place, _fetch), do: %{samples | stale: true}

  @doc """
  Accepts the answer of a task. Returns the sky to send, or `nil` for an answer that is
  out of date or belongs to no sample on its way. `place` is where the player is now.
  """
  @spec complete(t(), reference(), map(), place(), fetch()) :: {t(), map() | nil}
  def complete(samples, ref, sky, place, fetch \\ &Sky.at/1)

  def complete(%{task: %{ref: ref}} = samples, ref, sky, place, fetch) do
    Process.demonitor(ref, [:flush])

    cond do
      samples.stale -> {start(samples, place, fetch), nil}
      samples.cell == cell(place) -> {new(), sky}
      samples.follow_up -> {new(), nil}
      true -> {%{start(samples, place, fetch) | follow_up: true}, nil}
    end
  end

  def complete(samples, _ref, _sky, _place, _fetch), do: {samples, nil}

  @doc "The task behind `ref` ended without an answer. Frees the place of its sample."
  @spec failed(t(), reference()) :: t()
  def failed(%{task: %{ref: ref}}, ref), do: new()
  def failed(samples, _ref), do: samples

  # The coordinates passed to Native.air_at/2 by Wyram.Engine.Sky.shares/2.
  defp cell({x, y, z}), do: {floor(x), floor(y), floor(z)}

  defp start(samples, place, fetch) do
    task =
      Task.Supervisor.async_nolink(Wyram.Engine.StreamSupervisor, fn ->
        {:sky, fetch.(place)}
      end)

    %{samples | task: task, cell: cell(place), stale: false, follow_up: false}
  end
end
