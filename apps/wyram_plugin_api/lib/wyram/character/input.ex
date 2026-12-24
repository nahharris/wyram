defmodule Wyram.Character.Input do
  @moduledoc """
  Validated, sequenced character intent. Client positions and speeds are never inputs.

  A change of `jump` from false to true is one press, even for taps between packets.
  For continuous movement use `jump_held`. It resumes after a menu, a pause in packets
  or a teleport without another press. Only the owner needs `jump_request`. Each new
  `flight_request` switches flight on or off. Each new `hook_request` shoots the grappling hook or lets
  it go, and `hook` says whether that key is still held.
  """
  defstruct sequence: 0,
            epoch: 0,
            forward: 0.0,
            right: 0.0,
            yaw: 0.0,
            pitch: 0.0,
            running: false,
            jump: false,
            jump_held: false,
            jump_request: 0,
            flight_request: 0,
            hook_request: 0,
            hook: false,
            reeling: false,
            sneaking: false,
            crawling: false,
            rolling: false,
            cancel_actions: false

  @type t :: %__MODULE__{
          sequence: non_neg_integer(),
          epoch: non_neg_integer(),
          forward: number(),
          right: number(),
          yaw: number(),
          pitch: number(),
          running: boolean(),
          jump: boolean(),
          jump_held: boolean(),
          jump_request: non_neg_integer(),
          flight_request: non_neg_integer(),
          hook_request: non_neg_integer(),
          hook: boolean(),
          reeling: boolean(),
          sneaking: boolean(),
          crawling: boolean(),
          rolling: boolean(),
          cancel_actions: boolean()
        }
  @typedoc "Whether the last step saw `jump`, and how many presses the steps so far saw."
  @type seen :: {boolean(), non_neg_integer()}

  @spec idle() :: t()
  def idle, do: %__MODULE__{}

  @doc "Release all controls while retaining look, epoch and acknowledgement sequence."
  @spec release(t()) :: t()
  def release(input),
    do: %{
      idle()
      | sequence: input.sequence,
        epoch: input.epoch,
        yaw: input.yaw,
        pitch: input.pitch,
        jump_request: input.jump_request,
        flight_request: input.flight_request,
        hook_request: input.hook_request,
        cancel_actions: true
    }

  @doc """
  The input for the next step, with `jump` true for a press that the steps before didn't see.

  `seen` is what this function returned for the step before, or `unseen/0` at first.
  """
  @spec press(t(), seen()) :: {t(), seen()}
  # Don't spend a new press while the controls are off.
  def press(%__MODULE__{cancel_actions: true} = input, {_, count}),
    do: {input, {false, count}}

  def press(%__MODULE__{jump_request: request} = input, {held, count}) when request > count do
    # The key was up in between, so abilities see that first.
    if held,
      do: {%{input | jump: false}, {false, count}},
      else: {%{input | jump: true}, {true, count + 1}}
  end

  # A count of zero after a teleport can still come with Space held. So can an
  # old count after a menu or a timeout. Neither starts another press.
  def press(%__MODULE__{} = input, {held, count}) do
    jump = held and input.jump
    {%{input | jump: jump}, {jump, count}}
  end

  @doc "What `press/2` takes before the first step."
  @spec unseen() :: seen()
  def unseen, do: {false, 0}

  @spec decode(term()) :: {:ok, t()} | {:error, :invalid_input}
  def decode(
        %{
          "sequence" => sequence,
          "epoch" => epoch,
          "forward" => forward,
          "right" => right,
          "yaw" => yaw,
          "pitch" => pitch,
          "running" => running,
          "jump" => jump
        } = packet
      )
      when is_boolean(running) and is_boolean(jump) do
    jumps = Map.get(packet, "jump_request", 0)
    flights = Map.get(packet, "flight_request", 0)
    hooks = Map.get(packet, "hook_request", 0)
    values = [{forward, -1, 1}, {right, -1, 1}, {yaw, -1000, 1000}, {pitch, -1.55, 1.55}]

    if Enum.all?([sequence, epoch, jumps, flights, hooks], &valid_sequence?/1) and
         Enum.all?(values, &bounded?/1) and valid_flags?(packet) do
      {:ok,
       %__MODULE__{
         sequence: sequence,
         epoch: epoch,
         forward: forward,
         right: right,
         yaw: yaw,
         pitch: pitch,
         running: running,
         jump: jump,
         jump_held: jump,
         jump_request: jumps,
         flight_request: flights,
         hook_request: hooks,
         hook: Map.get(packet, "hook", false),
         reeling: Map.get(packet, "reeling", false),
         sneaking: Map.get(packet, "sneaking", false),
         crawling: Map.get(packet, "crawling", false),
         rolling: Map.get(packet, "rolling", false),
         cancel_actions: Map.get(packet, "cancel_actions", false)
       }}
    else
      {:error, :invalid_input}
    end
  end

  def decode(_), do: {:error, :invalid_input}

  defp valid_sequence?(value),
    do: is_integer(value) and value >= 0 and value <= 9_000_000_000_000_000

  defp bounded?({value, min, max}), do: is_number(value) and value >= min and value <= max

  defp valid_flags?(packet),
    do:
      Enum.all?(
        ["hook", "reeling", "sneaking", "crawling", "rolling", "cancel_actions"],
        &is_boolean(Map.get(packet, &1, false))
      )
end
