defmodule Wyram.Engine.Characters do
  @moduledoc """
  A shared fixed-step owner of dense character state and coalesced presentation snapshots.

  It also owns what the player carries. Clients say what the player did to which slot, never what a slot holds.
  """
  use GenServer
  require Logger
  alias Wyram.Ability.Fly
  alias Wyram.Character.{Input, State}
  alias Wyram.Character.Step, warn: false
  alias Wyram.Engine.Evidence, warn: false
  alias Wyram.Engine.Trace, warn: false
  alias Wyram.Entities
  alias Wyram.Inventory
  alias Wyram.Inventory.Stack
  alias Wyram.Item
  alias Wyram.Item.{Places, Strikes, Worn}

  alias Wyram.Engine.{Carried, HandUse, WorldSave}
  alias Wyram.Engine.{ClientPort, Collision, Native, PlayerEdit, PluginManager, TickClock, World}

  @table :wyram_character_snapshots

  defmacrop observe(event) do
    if Mix.env() != :prod, do: event
  end

  defmacrop step(entries, collision, input) do
    if Mix.env() == :prod do
      quote do: Step.advance(unquote(entries), unquote(collision))
    else
      quote do: Trace.step(unquote(entries), unquote(collision), unquote(input))
    end
  end

  defmacrop observe_edit(call, position, id) do
    if Mix.env() == :prod do
      call
    else
      quote do
        Evidence.player_edit(unquote(call), unquote(position), unquote(id))
      end
    end
  end

  def start_link(options) do
    case Keyword.get(options, :name, __MODULE__) do
      nil -> GenServer.start_link(__MODULE__, options)
      name -> GenServer.start_link(__MODULE__, options, name: name)
    end
  end

  def connect(server \\ __MODULE__), do: GenServer.cast(server, :connect)

  def play_mode(mode, server \\ __MODULE__) when mode in [:creative, :survival],
    do: GenServer.cast(server, {:play_mode, mode})

  def disconnect(server \\ __MODULE__), do: GenServer.cast(server, :disconnect)
  def input(packet, server \\ __MODULE__), do: GenServer.cast(server, {:input, packet})

  @doc """
  Place what lies in a slot of the player, or break the block there for nil. It is decided between two steps, so
  no body moves or stands up into it. In Survival a block costs one piece.
  """
  def edit(position, slot, server \\ __MODULE__),
    do: GenServer.cast(server, {:edit, position, slot})

  @doc "Eat or drink from what the player looks at. The slot says what was in the hand."
  def use_hand(epoch, slot, aim, server \\ __MODULE__),
    do: GenServer.cast(server, {:use_hand, epoch, slot, aim})

  @doc """
  Take a full stack of an item into a slot, or empty it for nil. Only a player in Creative can. The item is its
  place in the list that clients get.
  """
  def take(item, slot, server \\ __MODULE__), do: take_amount(item, slot, :full, server)

  @doc "Move what lies in a slot to another one, as `Wyram.Inventory.move/3` does."
  def move(from, to, server \\ __MODULE__), do: move_amount(from, to, nil, server)

  def take_amount(item, slot, amount, server \\ __MODULE__),
    do: GenServer.cast(server, {:take, item, slot, amount})

  def move_amount(from, to, amount, server \\ __MODULE__),
    do: GenServer.cast(server, {:move, from, to, amount})

  def snapshot(server \\ __MODULE__), do: GenServer.call(server, :snapshot)
  def acknowledge, do: GenServer.cast(__MODULE__, :acknowledge)
  def world_start, do: :ets.lookup_element(@table, :world_start, 2)
  def latest, do: :ets.lookup_element(@table, :latest, 2)

  @doc """
  The entities that changed after a revision, the IDs of all there are, and the revision now. Nil when nothing
  changed.
  """
  def entities(seen, table \\ @table) do
    if :ets.lookup_element(table, :entities_revision, 2) != seen do
      {now, all} = :ets.lookup_element(table, :entities, 2)
      {Enum.filter(all, &(&1.revision > seen)), Enum.map(all, & &1.id), now}
    end
  end

  @doc """
  The slots of the player, if they aren't those of this revision, and the revision now. Each is nil, or the number
  of its item and the amount.
  """
  def inventory(seen, table \\ @table) do
    case :ets.lookup_element(table, :inventory, 2) do
      {^seen, _} -> nil
      {now, slots} -> {slots, now}
    end
  end

  if Mix.env() != :prod do
    def teleport(x, y, z, yaw, pitch, server \\ __MODULE__),
      do: GenServer.call(server, {:teleport, x, y, z, yaw, pitch})

    @doc "Give a creature a `Wyram.Character.Hit` in the next step, as a strike does."
    def hit(id, hit, server \\ __MODULE__), do: GenServer.call(server, {:hit, id, hit})
  end

  @impl true
  def init(options) do
    {definitions, directory, prepare_save} = session(options)
    if directory, do: Process.flag(:trap_exit, true)

    mortals = for %{dies: true, id: id} <- definitions, id != "player", do: id
    bodies = load(definitions, directory, mortals)

    table =
      if Keyword.get(options, :name, __MODULE__) == __MODULE__,
        do: :ets.new(@table, [:named_table, :set, :protected, read_concurrency: true]),
        else: :ets.new(@table, [:set, :protected])

    remember_start(table, bodies)
    items = selectable(options, :items, &PluginManager.items/0)

    state = %{
      bodies: bodies,
      items: items,
      # What clients call each item, and the declarations that the traits of items name.
      numbers: items |> Enum.with_index() |> Map.new(fn {item, number} -> {item.id, number} end),
      blocks: Map.new(selectable(options, :blocks, &PluginManager.placeable/0)),
      weapons: by_id(selectable(options, :weapons, &PluginManager.weapons/0)),
      gadgets: by_id(selectable(options, :gadgets, &PluginManager.gadgets/0)),
      carried: carried(definitions, directory, items),
      # The owners of regions with blocks that aren't saved yet.
      watched: %{},
      entities: Entities.new(System.unique_integer()),
      # The other creatures that can die in Survival.
      mortals: mortals,
      directory: directory,
      dirty: false,
      prepare_save: prepare_save,
      input: Input.idle(),
      seen: Input.unseen(),
      # The presses that clients before this one counted. A client counts from zero.
      earlier: Input.spent(Input.unseen()),
      received_at: 0,
      active: false,
      collision: Keyword.get(options, :collision, &Collision.sweep/1),
      food: HandUse.food_id(definitions),
      read_cells: Keyword.get(options, :read_cells, &HandUse.read_cells/1),
      allowed: Keyword.get(options, :allowed, &PlayerEdit.allowed/3),
      edit: Keyword.get(options, :edit, &PlayerEdit.make/3),
      table: table,
      notified: false,
      publish:
        Keyword.get(options, :publish, fn _ -> GenServer.cast(ClientPort, :characters_ready) end),
      deadline: nil,
      timer_resolution: nil
    }

    epoch = if table == @table, do: System.unique_integer([:positive, :monotonic]), else: 0
    bodies = Map.new(state.bodies, fn {id, body} -> {id, %{body | epoch: epoch}} end)
    state = %{state | bodies: bodies, input: %{state.input | epoch: epoch}}
    batch = snapshots(bodies)
    :ets.insert(table, {:latest, batch})
    :ets.insert(table, [{:entities_revision, 0}, {:entities, {0, []}}, {:inventory, {0, nil}}])
    state = Enum.reduce(unsaved(state), state, &settle(&2, &1))
    show_inventory(state)

    if table == @table and Process.whereis(ClientPort),
      do: GenServer.cast(ClientPort, :characters_restarted)

    if Keyword.get(options, :tick, true),
      do:
        {:ok,
         %{
           state
           | deadline: TickClock.start(State.tick_ms()),
             timer_resolution: Native.raise_timer_resolution()
         }},
      else: {:ok, state}
  end

  @impl true
  def handle_cast(:connect, state), do: {:noreply, state |> start_over(true) |> notify()}
  def handle_cast(:disconnect, state), do: {:noreply, state |> flush() |> start_over(false)}

  def handle_cast(:acknowledge, state), do: {:noreply, %{state | notified: false}}

  def handle_cast({:play_mode, mode}, state) do
    player = state.bodies["player"]

    with false <- player.play_mode == mode,
         :ok <- save_mode(state, mode) do
      request = state.input.flight_request
      player = Fly.revoke(player, request)
      player = %{player | sequence: player.sequence + 1}
      bodies = play(%{state.bodies | "player" => player}, mode, state.mortals)
      # A reconnect before the next tick must start after these spent presses.
      state = put_in(%{state | dirty: false}.seen.flight_request, {false, request})
      {:noreply, notify(%{state | bodies: bodies})}
    else
      true ->
        {:noreply, state}

      {:error, reason} ->
        Logger.warning("Could not save play mode: #{inspect(reason)}")
        {:noreply, state}
    end
  end

  def handle_cast({:input, packet}, state) do
    body = state.bodies["player"]

    case Input.decode(packet) do
      {:ok, input} when input.epoch == body.epoch and input.sequence > state.input.sequence ->
        observe(Trace.input(state.input, input, body))
        input = Input.continue(input, state.earlier)
        {:noreply, %{state | input: input, received_at: System.monotonic_time(:millisecond)}}

      _ ->
        observe(Trace.rejected(packet, body.epoch, state.input.sequence))
        {:noreply, state}
    end
  end

  def handle_cast({:use_hand, epoch, slot, aim}, state) do
    player = state.bodies["player"]

    # A piece that does something with the right button does that instead.
    with true <- state.active and slot in Inventory.hand() and is_nil(weapon(state)),
         nil <- trait(state, slot, Strikes) || trait(state, slot, Places),
         true <-
           player.epoch == epoch and player.play_mode == :survival and not player.unavailable,
         {:ok, survival} <- HandUse.apply_to(player, aim, state.read_cells, state.food) do
      player = %{player | sequence: player.sequence + 1, survival: survival}
      state = put_in(state.bodies["player"], player)
      {:noreply, notify(flush(%{state | dirty: true}))}
    else
      _ -> {:noreply, state}
    end
  end

  def handle_cast({:edit, position, nil}, state) do
    observe_edit(edit_by_player(state, position, 0), position, 0)
    {:noreply, state}
  end

  def handle_cast({:edit, position, slot}, state) do
    with %Places{block: name} <- slot in Inventory.hand() && trait(state, slot, Places),
         %{^name => id} <- state.blocks do
      {result, state} = place(state, position, id, slot)
      observe_edit(result, position, id)
      {:noreply, notify(state)}
    else
      _ -> {:noreply, state}
    end
  end

  def handle_cast({:take, number, slot, amount}, %{carried: %Carried{} = carried} = state) do
    with :creative <- state.bodies["player"].play_mode,
         {:ok, inventory} <- fill(carried.inventory, slot, item(state, number), amount) do
      {:noreply, carry(state, inventory)}
    else
      _ -> {:noreply, state}
    end
  end

  def handle_cast({:move, from, to, amount}, %{carried: %Carried{} = carried} = state) do
    result =
      if is_nil(amount),
        do: Inventory.move(carried.inventory, from, to),
        else: Inventory.transfer(carried.inventory, from, to, amount)

    case result do
      {:ok, inventory} -> {:noreply, carry(state, inventory)}
      :error -> {:noreply, state}
    end
  end

  def handle_cast({change, _, _, _}, state) when change in [:take, :move], do: {:noreply, state}

  if Mix.env() != :prod do
    def handle_cast({:profile_ping, from}, state) do
      send(from, {:ping, System.monotonic_time(:microsecond)})
      {:noreply, state}
    end
  end

  # What the player selected last. A step can still be on its way to put it in the hands.
  defp weapon(state) do
    with %Strikes{weapon: id} <- trait(state, state.input.slot, Strikes), do: state.weapons[id]
  end

  defp worn(state) do
    for slot <- Inventory.gadgets() do
      with %Worn{gadget: id} <- trait(state, slot, Worn), do: state.gadgets[id]
    end
  end

  defp trait(%{carried: nil}, _slot, _module), do: nil

  defp trait(%{carried: %{inventory: inventory}}, slot, module) do
    with %Stack{item: item} <- Inventory.at(inventory, slot), do: Item.trait(item, module)
  end

  defp by_id(declarations), do: Map.new(declarations, &{&1.id, &1})

  defp item(_state, nil), do: nil

  defp item(state, number) when is_integer(number) and number >= 0,
    do: Enum.at(state.items, number, :unknown)

  defp item(_state, _number), do: :unknown

  defp fill(_inventory, _slot, :unknown, _), do: :error

  defp fill(inventory, slot, nil, :full) do
    if slot in Inventory.slots(), do: {:ok, Inventory.clear(inventory, slot)}, else: :error
  end

  defp fill(inventory, slot, nil, amount) do
    case Inventory.at(inventory, slot) do
      %Stack{amount: n} = stack when is_integer(amount) and amount > 0 and amount < n ->
        Inventory.put(inventory, slot, %{stack | amount: n - amount})

      _ ->
        :error
    end
  end

  defp fill(inventory, slot, item, amount)
       when is_integer(amount) and amount > 0 and amount <= item.stack do
    offered = %Stack{item: item, amount: amount}
    there = Inventory.at(inventory, slot)

    if there && Stack.same?(there, offered),
      do:
        Inventory.put(inventory, slot, %{there | amount: min(item.stack, there.amount + amount)}),
      else: Inventory.put(inventory, slot, offered)
  end

  defp fill(inventory, slot, item, :full),
    do: Inventory.put(inventory, slot, %Stack{item: item, amount: item.stack})

  defp fill(_, _, _, _), do: :error

  defp carry(state, inventory),
    do: notify(%{state | carried: %{state.carried | inventory: inventory}, dirty: true})

  # A weapon never changes a block, whatever a client asks for.
  defp allowed(state, position, id) do
    if weapon(state),
      do: {:error, :weapon_in_hand},
      else: state.allowed.(position, id, snapshots(state.bodies))
  end

  defp edit_by_player(state, position, id) do
    with :ok <- allowed(state, position, id), do: state.edit.(position, id, nil)
  end

  defp place(%{bodies: %{"player" => %{play_mode: :survival}}} = state, position, id, slot) do
    with :ok <- allowed(state, position, id),
         {:ok, receipt, paid} <- pay(state, position, slot) do
      case state.edit.(position, id, receipt) do
        # Without an answer the block can still appear, so the piece stays pending.
        {:error, :terrain_unavailable} = unknown ->
          {unknown, paid}

        {:error, reason} = refused ->
          {refused, paid |> take_back(state.carried) |> check(position, reason)}

        done ->
          {done, paid}
      end
    else
      error -> {error, state}
    end
  end

  defp place(state, position, id, _slot), do: {edit_by_player(state, position, id), state}

  # The region stopped, and this process hasn't heard of it yet.
  defp check(state, position, :blocks_lost), do: settle(state, World.region_at(position))
  defp check(state, _position, _reason), do: state

  # Without a world on the disk there is nothing to agree with.
  defp pay(%{directory: nil} = state, _position, slot) do
    with {:ok, _piece, inventory} <- Inventory.spend(state.carried.inventory, slot),
         do: {:ok, nil, %{state | carried: %{state.carried | inventory: inventory}}}
  end

  # The player is saved before the block exists. See `Carried`.
  defp pay(state, position, slot) do
    region = World.region_at(position)
    now = System.system_time(:millisecond)

    with {:ok, {receipt, before}, carried} <- Carried.pay(state.carried, slot, region, now),
         state = watch(%{state | carried: carried, dirty: true}, region, World.owner_at(position)),
         %{dirty: false} = saved <- flush(state) do
      {:ok, {receipt, before, self()}, saved}
    else
      :error -> {:error, :nothing_to_place}
      %{dirty: true} -> {:error, :unsaved}
    end
  catch
    :exit, _ -> {:error, :terrain_unavailable}
  end

  defp take_back(state, before) do
    carried = %{before | last: state.carried.last}
    %{state | carried: carried, dirty: true}
  end

  defp watch(state, region, owner) do
    if owner == nil or is_map_key(state.watched, owner) do
      state
    else
      Process.monitor(owner)
      put_in(state.watched[owner], region)
    end
  end

  defp unsaved(%{carried: nil}), do: []
  defp unsaved(%{carried: carried}), do: Carried.regions(carried)

  # A region that can't answer keeps its pieces pending until the next start.
  defp settle(state, region) do
    case World.receipts(region, self()) do
      {:error, reason} ->
        Logger.warning("Region #{inspect(region)} can't tell what it saved: #{inspect(reason)}")
        state

      {known, saved, owner} ->
        carried =
          state.carried
          |> Carried.settle(region, known, by_id(state.items))
          |> Carried.saved(region, saved)

        watch(%{state | carried: carried, dirty: true}, region, owner)
    end
  end

  defp carried(definitions, directory, items) do
    if Enum.any?(definitions, &(&1.id == "player" and &1.inventory)) do
      saved = if directory, do: WorldSave.read_carried(directory)
      Carried.load(saved, by_id(items))
    end
  end

  defp load(definitions, nil, _mortals), do: Map.new(definitions, &{&1.id, State.new(&1)})

  defp load(definitions, directory, mortals) do
    bodies =
      definitions |> load(nil, mortals) |> play(WorldSave.read_play_mode(directory), mortals)

    case bodies do
      %{"player" => player} ->
        survival = Map.merge(player.survival, WorldSave.read_survival(directory))
        %{bodies | "player" => %{player | survival: survival}}

      _ ->
        bodies
    end
  end

  # One world has one mode. The other creatures have no needs, because they can't eat or drink yet.
  defp play(bodies, mode, mortals) do
    others = if mode == :survival, do: :mortal, else: :creative

    Map.new(bodies, fn
      {"player", body} -> {"player", %{body | play_mode: mode}}
      {id, body} -> {id, if(id in mortals, do: %{body | play_mode: others}, else: body)}
    end)
  end

  defp next_epoch(%{table: @table}, _), do: System.unique_integer([:positive, :monotonic])
  defp next_epoch(_, epoch), do: epoch + 1

  defp reset_input(state, player) do
    kept = %{epoch: player.epoch, yaw: player.yaw, pitch: player.pitch}
    idle = Input.idle() |> Map.merge(kept) |> Map.put(:slot, state.input.slot)
    seen = Input.unseen()

    %{
      state
      | bodies: Map.put(state.bodies, "player", player),
        input: idle,
        seen: seen,
        earlier: Input.spent(seen),
        received_at: 0
    }
  end

  @impl true
  def handle_call(:snapshot, _from, state),
    do: {:reply, State.snapshot(state.bodies["player"]), state}

  if Mix.env() != :prod do
    alias Wyram.Character.Contact

    def handle_call({:hit, id, hit}, _from, state) do
      case state.bodies do
        %{^id => body} -> {:reply, :ok, put_in(state.bodies[id], State.hit(body, hit))}
        _ -> {:reply, {:error, :unknown_creature}, state}
      end
    end

    def handle_call({:player_edit, position, id}, _from, state) do
      {:reply, edit_by_player(state, position, id), state}
    end

    def handle_call({:teleport, x, y, z, yaw, pitch}, _from, state) do
      body = state.bodies["player"]
      position = {x / 1, y / 1 - body.eye_height, z / 1}
      query = {position, {0.0, 0.0, 0.0}, body.radius, body.height}

      with true <- Enum.all?([x, y, z], &(is_number(&1) and abs(&1) <= 1_000_000)),
           {:ok, [result]} <- state.collision.([query]),
           true <-
             result
             |> Contact.new({0.0, 0.0, 0.0})
             |> Contact.clear?() do
        next = State.teleport(body, position, {yaw / 1, pitch / 1}, next_epoch(state, body.epoch))
        {:reply, :ok, notify(reset_input(state, next))}
      else
        _ -> {:reply, {:error, :blocked_destination}, state}
      end
    end
  end

  @impl true
  def handle_info({:placements_saved, region, receipt}, %{carried: %Carried{}} = state),
    do: {:noreply, %{state | carried: Carried.saved(state.carried, region, receipt)}}

  # An owner that ended in order has saved everything. Another one took its last blocks with it.
  def handle_info({:DOWN, _, :process, owner, _}, state) do
    {region, watched} = Map.pop(state.watched, owner)
    state = %{state | watched: watched}
    lost? = region != nil and region in unsaved(state)
    {:noreply, if(lost?, do: state |> settle(region) |> notify(), else: state)}
  end

  def handle_info(:tick, state) do
    state =
      if state.deadline,
        do: %{state | deadline: TickClock.advance(state.deadline, State.tick_ms())},
        else: state

    next = if state.active, do: advance(state), else: state
    {:noreply, next}
  end

  # Every client numbers its packets and presses from the start, and the one before can have been lost
  # without a word. What it pressed and no step saw is over, but abilities still see keys as held until
  # the next step. The new client also gets the characters without asking for more.
  defp start_over(state, active) do
    counted = Input.spent(state.seen)
    input = state.input |> Input.wait(state.seen) |> Input.release()

    %{
      state
      | active: active,
        input: %{input | sequence: 0},
        earlier: counted,
        notified: false
    }
  end

  defp advance(state) do
    stale = System.monotonic_time(:millisecond) - state.received_at > 250

    input = if stale, do: Input.release(state.input), else: state.input
    # Abilities can do nothing with a press while terrain is missing, so it waits.
    input = if missing?(state.bodies), do: Input.wait(input, state.seen), else: input
    {input, seen} = Input.press(input, state.seen)
    armed = weapon(state)
    worn = worn(state)

    entries =
      Enum.map(state.bodies, fn {id, body} ->
        if id == "player",
          do: {id, body |> State.hold(armed) |> State.wear(worn), input},
          else: {id, body, nil}
      end)

    bodies =
      case step(entries, state.collision, input) do
        {:ok, bodies} ->
          bodies

        {:error, _} ->
          Map.new(state.bodies, fn {id, body} -> {id, State.freeze(body)} end)
      end

    # No ability of the player ran in a step without terrain, so the next one sees the same presses.
    seen = if missing?(bodies), do: state.seen, else: seen

    observe(
      Trace.jump(
        state.seen.jump_request,
        seen.jump_request,
        input,
        state.bodies["player"],
        bodies["player"]
      )
    )

    {entities, bodies} = move_entities(state, bodies)

    %{state | bodies: bodies, entities: entities, seen: seen}
    |> reconcile_epoch(state.bodies["player"])
    |> checkpoint(state.bodies["player"])
    |> notify()
  end

  # What was shot in this step leaves now and moves from the next one on.
  defp move_entities(state, bodies) do
    {entities, bodies} = Entities.advance(state.entities, state.bodies, bodies, state.collision)
    Entities.launch(entities, bodies)
  end

  defp reconcile_epoch(%{bodies: %{"player" => %{epoch: epoch}}} = state, %{epoch: epoch}),
    do: state

  defp reconcile_epoch(state, previous) do
    reset_input(state, %{state.bodies["player"] | epoch: next_epoch(state, previous.epoch)})
  end

  # Checkpoint discrete hits and full recovery immediately. Batch continuous
  # changes (including drowning) into one write per simulation second.
  defp checkpoint(state, previous) do
    player = state.bodies["player"]
    state = %{state | dirty: state.dirty or player.survival != previous.survival}
    recovered = previous.survival.health < 1.0 and player.survival.health == 1.0

    if recovered or new_hit?(player, previous) or rem(player.sequence, 50) == 0,
      do: flush(state),
      else: state
  end

  defp new_hit?(player, previous) do
    sustained = previous.harm_sequence != 0 and previous.harm_sequence == previous.sequence

    player.harm_sequence != previous.harm_sequence and
      (not sustained or previous.combat.hits != [] or player.survival.health == 1.0 or
         match?(%{landed: true}, player.contact))
  end

  @impl true
  def terminate(_reason, state) do
    flush(state)
    :ok
  end

  defp flush(%{dirty: false} = state), do: state

  defp flush(state) do
    case save_mode(state, state.bodies["player"].play_mode) do
      :ok ->
        %{state | dirty: false}

      {:error, reason} ->
        Logger.warning("Could not save survival: #{inspect(reason)}")
        state
    end
  end

  defp missing?(%{"player" => player}), do: player.unavailable

  defp notify(state) do
    batch = snapshots(state.bodies)
    :ets.insert(state.table, {:latest, batch})
    share(state)
    show_inventory(state)
    if not state.notified, do: state.publish.(batch)
    %{state | notified: true}
  end

  # The entities are only copied when one of them changed.
  defp share(%{table: table, entities: %{revision: revision} = entities}) do
    if :ets.lookup_element(table, :entities_revision, 2) != revision do
      :ets.insert(table, {:entities, {revision, Entities.snapshots(entities)}})
      :ets.insert(table, {:entities_revision, revision})
    end
  end

  defp show_inventory(%{carried: nil}), do: :ok

  defp show_inventory(%{table: table, carried: %{inventory: inventory}} = state) do
    {revision, before} = :ets.lookup_element(table, :inventory, 2)

    slots =
      for slot <- Inventory.slots() do
        with %Stack{item: item, amount: amount} <- Inventory.at(inventory, slot),
             do: [state.numbers[item.id], amount]
      end

    if slots != before, do: :ets.insert(table, {:inventory, {revision + 1, slots}})
    :ok
  end

  defp snapshots(bodies),
    do: Enum.map(bodies, fn {id, body} -> Map.put(State.snapshot(body), :id, id) end)

  defp save_mode(%{directory: nil}, _mode), do: :ok

  defp save_mode(state, mode) do
    with :ok <- state.prepare_save.() do
      carried = state.carried && Carried.dump(state.carried)
      survival = state.bodies["player"].survival
      WorldSave.write_player(state.directory, mode, survival, carried)
    end
  end

  # The compass and respawn share the same destination, including after a reconnect.
  defp remember_start(table, %{"player" => %{start: {x, _, z}}}),
    do: :ets.insert(table, {:world_start, [x, z]})

  defp remember_start(_, _), do: :ok

  defp session(options) do
    case Keyword.fetch(options, :definitions) do
      {:ok, definitions} -> {definitions, options[:directory], fn -> :ok end}
      :error -> {game_definitions(), World.directory(), &World.prepare_save/0}
    end
  end

  # Tests that bring their own creatures run without the plugins.
  defp selectable(options, key, of_game) do
    default = if Keyword.has_key?(options, :definitions), do: fn -> [] end, else: of_game
    Keyword.get_lazy(options, key, default)
  end

  defp game_definitions do
    definitions = PluginManager.character_definitions()

    definitions =
      if PluginManager.spawn_policy() == :surface,
        do: World.surface_definitions(definitions),
        else: definitions

    definitions ++ placed()
  end

  if Mix.env() == :prod do
    defp placed, do: []
  else
    defp placed, do: PluginManager.placed()
  end
end
