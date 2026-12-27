defmodule Wyram.Character.Input do
  @moduledoc """
  Validated, sequenced character intent. Client positions and speeds are never inputs.

  ## Keys that act once per press

  `jump`, `rolling`, `punching` and `kicking` go from false to true once for each press, even for taps
  between packets. For continuous movement use `jump_held`. It resumes after a menu, a pause in packets
  or a teleport without another press.

  Each new `flight_request` switches flight on or off.

  ## Gadgets

  `gadget_1`, `gadget_2` and `gadget_3` say whether the key of that slot is down, and `gadget_1_request`
  and so on count its presses. `gadget_1_yaw` and `gadget_1_pitch` are the look at the last press, or nil
  when it is the same as `yaw` and `pitch`. `gadget_1_worn` is the gadget that the owner put there, as its
  place in the list that the game sends to clients, or nil; see `Wyram.Character.State.wear/2`.

  The ability of a gadget doesn't read these. It finds the key of its own slot in `gadget`,
  `gadget_request`, `gadget_yaw` and `gadget_pitch`. An ability that isn't in a slot reads what the input
  itself says there, so a creature can have the hook without wearing one.

  Only the owner of the creature needs `jump_request`, `roll_request`, `punch_request` and
  `kick_request`.

  ## Keys that last

  The other flags say whether their key is down now. A tap that begins and ends between two steps does
  nothing there. `left_handed` says that the main hand is the left one.

  `weapon` is the weapon that the owner selected, as its place in the list that the game sends to clients, or
  nil for anything else. The owner of the creature decides what it holds; see
  `Wyram.Character.State.hold/2`.
  """

  # The keys that act once per press. The client counts their presses in the field on the left, so none
  # is lost between two packets or two steps. The flag on the right shows them to abilities one by one;
  # see press/2. Without one an ability compares the counts itself.
  @presses [
    jump_request: :jump,
    roll_request: :rolling,
    flight_request: nil,
    gadget_request: nil,
    gadget_1_request: nil,
    gadget_2_request: nil,
    gadget_3_request: nil,
    punch_request: :punching,
    kick_request: :kicking
  ]

  # What a packet can say: the default of each field, and its limits. `jump_held` is its `jump`.
  @fields [
            sequence: {0, :count},
            epoch: {0, :count},
            forward: {0.0, {-1, 1}},
            right: {0.0, {-1, 1}},
            yaw: {0.0, {-1000, 1000}},
            pitch: {0.0, {-1.55, 1.55}},
            weapon: {nil, :count},
            gadget_1_worn: {nil, :count},
            gadget_2_worn: {nil, :count},
            gadget_3_worn: {nil, :count}
          ] ++
            for(
              key <- [:gadget_yaw, :gadget_1_yaw, :gadget_2_yaw, :gadget_3_yaw],
              do: {key, {nil, {-1000, 1000}}}
            ) ++
            for(
              key <- [:gadget_pitch, :gadget_1_pitch, :gadget_2_pitch, :gadget_3_pitch],
              do: {key, {nil, {-1.55, 1.55}}}
            ) ++
            for({request, _} <- @presses, do: {request, {0, :count}}) ++
            for(
              flag <- [
                :running,
                :jump,
                :gadget,
                :gadget_1,
                :gadget_2,
                :gadget_3,
                :sneaking,
                :crawling,
                :rolling,
                :punching,
                :kicking,
                :left_handed,
                :cancel_actions
              ],
              do: {flag, {false, :flag}}
            )

  @required ~w(sequence epoch forward right yaw pitch running jump)
  @most 9_000_000_000_000_000

  defstruct [{:jump_held, false} | for({name, {default, _}} <- @fields, do: {name, default})]

  types =
    for {name, {default, rule}} <- @fields do
      type =
        case rule do
          :count when default == nil -> quote(do: non_neg_integer() | nil)
          :count -> quote(do: non_neg_integer())
          :flag -> quote(do: boolean())
          _ when default == nil -> quote(do: number() | nil)
          _ -> quote(do: number())
        end

      {name, type}
    end

  @type t :: %__MODULE__{unquote_splicing([{:jump_held, quote(do: boolean())} | types])}
  @typedoc "How often each key that counts was pressed."
  @type counts :: %{atom() => non_neg_integer()}
  @typedoc """
  For each key that counts whether the last step saw its flag, and how many presses the steps so far saw.
  """
  @type seen :: %{atom() => {boolean(), non_neg_integer()}}

  @spec idle() :: t()
  def idle, do: %__MODULE__{}

  # What stays when the player lets go of the controls.
  @selected [:weapon, :gadget_1_worn, :gadget_2_worn, :gadget_3_worn]
  @kept [:sequence, :epoch, :yaw, :pitch] ++ @selected

  @doc "What the owner holds and wears, which outlasts a teleport."
  @spec selected(t()) :: map()
  def selected(input), do: Map.take(input, @selected)

  @doc "The places of the gadgets in the three slots."
  @spec worn(t()) :: [non_neg_integer() | nil]
  def worn(input), do: [input.gadget_1_worn, input.gadget_2_worn, input.gadget_3_worn]

  @doc false
  # The input as the gadget in this slot sees it: with its own key and no other.
  @spec for_slot(t(), nil | 1..3) :: t()
  def for_slot(input, nil), do: input

  for slot <- 1..3 do
    names =
      for part <- ["", "_request", "_yaw", "_pitch"],
          do: {:"gadget#{part}", :"gadget_#{slot}#{part}"}

    def for_slot(input, unquote(slot)),
      do: %{
        input
        | unquote_splicing(
            for {own, key} <- names, do: {own, quote(do: var!(input).unquote(key))}
          )
      }
  end

  @doc "Release all controls while retaining look, weapon, gadgets, epoch, counts and acknowledgement sequence."
  @spec release(t()) :: t()
  def release(input),
    do:
      idle()
      |> Map.merge(Map.take(input, @kept ++ Keyword.keys(@presses)))
      |> Map.put(:cancel_actions, true)

  @doc """
  The input for the next step, with a flag for each press that the steps before didn't see.

  `seen` is what this function returned for the last step that ran, or `unseen/0` at first.
  """
  @spec press(t(), seen()) :: {t(), seen()}
  def press(%__MODULE__{} = input, seen) do
    Enum.reduce(@presses, {input, seen}, fn
      {request, nil}, {input, seen} ->
        {input, %{seen | request => {false, Map.fetch!(input, request)}}}

      {request, flag}, {input, seen} ->
        {down, next} =
          edge(
            input.cancel_actions,
            Map.fetch!(input, flag),
            Map.fetch!(input, request),
            Map.fetch!(seen, request)
          )

        {Map.put(input, flag, down), %{seen | request => next}}
    end)
  end

  @doc false
  # What a step sees of one key, and what to remember of it. `down` says whether the key is held.
  @spec edge(boolean(), boolean(), non_neg_integer(), {boolean(), non_neg_integer()}) ::
          {boolean(), {boolean(), non_neg_integer()}}
  # Don't spend a new press while the controls are off.
  def edge(true, _down, _request, {_, count}), do: {false, {false, count}}

  # The key was up between two presses, so abilities see that first.
  def edge(false, _down, request, {held, count}) when request > count,
    do: if(held, do: {false, {false, count}}, else: {true, {true, count + 1}})

  # A count of zero after a teleport can still come with the key held. So can an old count after a menu
  # or a timeout. Neither starts another press.
  def edge(false, down, _request, {held, count}) do
    down = held and down
    {down, {down, count}}
  end

  @doc "What `press/2` takes before the first step."
  @spec unseen() :: seen()
  def unseen, do: Map.new(@presses, fn {request, _} -> {request, {false, 0}} end)

  @doc "The presses that the steps so far saw."
  @spec spent(seen()) :: counts()
  def spent(seen), do: Map.new(seen, fn {request, {_, count}} -> {request, count} end)

  @doc "The input without presses that no step saw yet. They wait."
  @spec wait(t(), seen()) :: t()
  def wait(input, seen), do: Map.merge(input, spent(seen))

  @doc "The input of a client that counts from zero, after the presses that others counted before it."
  @spec continue(t(), counts()) :: t()
  def continue(input, earlier),
    do: Map.merge(input, earlier, fn _request, count, before -> before + count end)

  @spec decode(term()) :: {:ok, t()} | {:error, :invalid_input}
  def decode(packet) when is_map(packet) do
    fields = Map.new(@fields, fn {name, {default, _}} -> {name, read(packet, name, default)} end)

    if Enum.all?(@required, &is_map_key(packet, &1)) and Enum.all?(@fields, &valid?(&1, fields)),
      do: {:ok, struct!(%__MODULE__{jump_held: fields.jump}, fields)},
      else: {:error, :invalid_input}
  end

  def decode(_), do: {:error, :invalid_input}

  @doc "Whether this is an input that a packet could also bring."
  @spec valid?(term()) :: boolean()
  def valid?(%__MODULE__{jump_held: held} = input) when is_boolean(held),
    do: map_size(input) == length(@fields) + 2 and Enum.all?(@fields, &valid?(&1, input))

  def valid?(_), do: false

  defp read(packet, name, default), do: Map.get(packet, Atom.to_string(name), default)

  defp valid?({name, {default, rule}}, fields) do
    value = Map.fetch!(fields, name)
    value === default or allowed?(value, rule)
  end

  defp allowed?(value, :count), do: is_integer(value) and value >= 0 and value <= @most
  defp allowed?(value, :flag), do: is_boolean(value)

  defp allowed?(value, {min, max}),
    do: is_number(value) and value >= min and value <= max
end
