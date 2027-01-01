defmodule Wyram.Engine.PlayerEdit do
  @moduledoc """
  Authoritative rules for block edits requested by a player's client.

  Tools and simulation edit through `World` directly; only client requests are
  limited by reach and by the bodies standing in the world.
  """
  alias Wyram.Character.State
  alias Wyram.Engine.{PluginManager, Weathering, World}

  # The client aims along a six-block ray from a position predicted up to 40 ms ahead.
  @reach 6.0
  @prediction_slack 1.5
  @step_seconds State.tick_ms() / 1000

  @type position :: {integer(), integer(), integer()}
  @type reason ::
          :no_player | :out_of_reach | :empty | :occupied | :occupied_by_character | atom()

  @doc """
  Decide an edit and make it, among these characters. Only their owner calls this, between two steps.
  Anywhere else a body could move or grow into the block after the check.
  """
  @spec request(position(), non_neg_integer(), [map()]) ::
          {:ok, non_neg_integer()} | {:error, reason()}
  def request({x, y, z} = position, id, characters) do
    # Reach comes first so a bad request cannot start or generate distant regions.
    with :ok <- reachable(position, characters),
         current = World.get_block(x, y, z),
         %{noncolliding: noncolliding, connecting: shapes} = PluginManager.collision(),
         :ok <- check(position, id, current, characters, noncolliding, shapes) do
      World.set_block(x, y, z, Weathering.placed(PluginManager.blocks(), id))
    end
  catch
    :exit, _ -> {:error, :terrain_unavailable}
  end

  @doc """
  Whether an edit may be made. `shapes` is the table of blocks that leave room in their place.
  Such a block has to be taken out before another one goes there, even if bodies pass it.
  """
  @spec check(
          position(),
          non_neg_integer(),
          non_neg_integer(),
          [map()],
          [non_neg_integer()],
          [tuple()]
        ) :: :ok | {:error, reason()}
  def check(position, id, current, characters, noncolliding, shapes \\ []) do
    with :ok <- reachable(position, characters) do
      cond do
        id == 0 and current == 0 ->
          {:error, :empty}

        id == 0 ->
          :ok

        occupied?(current, noncolliding, shapes) ->
          {:error, :occupied}

        id not in noncolliding and Enum.any?(characters, &overlaps?(&1, position)) ->
          {:error, :occupied_by_character}

        true ->
          :ok
      end
    end
  end

  defp occupied?(0, _, _), do: false

  defp occupied?(id, noncolliding, shapes),
    do: id not in noncolliding or List.keymember?(shapes, id, 0)

  defp reachable(position, characters) do
    case Enum.find(characters, &(&1.id == "player")) do
      nil ->
        {:error, :no_player}

      player ->
        squared =
          [player.x, player.y, player.z]
          |> Enum.zip_with(Tuple.to_list(position), &gap/2)
          |> Enum.sum_by(&(&1 * &1))

        limit = @reach + @prediction_slack
        if squared <= limit * limit, do: :ok, else: {:error, :out_of_reach}
    end
  end

  # Distance from a coordinate to the nearest side of a unit cell.
  defp gap(at, cell), do: max(0.0, max(cell - at, at - cell - 1))

  # Includes where the next step takes a body, so nothing appears right in its way.
  defp overlaps?(body, position) do
    lower = [-body.radius, 0.0, -body.radius]
    upper = [body.radius, body.height, body.radius]

    [body.feet, body.velocity, lower, upper, Tuple.to_list(position)]
    |> Enum.zip()
    |> Enum.all?(fn {at, velocity, low, high, cell} ->
      next = at + velocity * @step_seconds
      min(at, next) + low < cell + 1 and max(at, next) + high > cell
    end)
  end
end
