defmodule Wyram.Character.Contact do
  @moduledoc """
  What a body met in the terrain, after a step or as the answer to a query.

  - `position` is where the body ended up.
  - `blocked` says for x, y and z whether terrain stopped it.
  - `touched` has for x, y and z the `Wyram.Character.Touch` of the block that stopped it, or nil.
    `ground/1` and `wall/1` pick the right one.
  - `grounded` is true when terrain stopped it from below.
  - `landed` is true in the step in which a creature reaches the ground.
  - `impact` is the velocity just before the terrain stopped it. It is nil in answers.
  - `immersion` is the `Wyram.Character.Immersion` of the body at `position`: in which liquid it is
    and how deep. It is nil where the body is dry.
  - `slowing` is the part of its walking speed that the body loses to what it passes through at
    `position`, such as a thicket, from 0.0 to 0.9. The ground has its own, in `ground/1`.
  - `unavailable` is true when terrain was missing. The rest then says nothing.

  Later versions add fields, in answers, arrivals and landings alike. Read the fields you need by
  name. Don't build a contact or compare a whole one.
  """
  alias Wyram.Character.{Immersion, Touch}

  defstruct position: {0.0, 0.0, 0.0},
            blocked: {false, false, false},
            touched: {nil, nil, nil},
            grounded: false,
            landed: false,
            impact: nil,
            immersion: nil,
            slowing: 0.0,
            unavailable: false

  @type vector :: {number(), number(), number()}
  @type t :: %__MODULE__{
          position: vector(),
          blocked: {boolean(), boolean(), boolean()},
          touched: {Touch.t() | nil, Touch.t() | nil, Touch.t() | nil},
          grounded: boolean(),
          landed: boolean(),
          impact: vector() | nil,
          immersion: Immersion.t() | nil,
          slowing: number(),
          unavailable: boolean()
        }

  @doc "Whether the body had room all the way. Missing terrain never counts as room."
  @spec clear?(t()) :: boolean()
  def clear?(%__MODULE__{} = contact),
    do: contact.blocked == {false, false, false} and not contact.unavailable

  @doc """
  The ground that the body stands on. It is an ordinary one without a contact or in the air, so
  check `grounded` where that matters.
  """
  @spec ground(t() | nil) :: Touch.t()
  def ground(%__MODULE__{grounded: true, touched: {_, %Touch{} = ground, _}}), do: ground
  def ground(_), do: %Touch{}

  @doc """
  The wall that stopped the body sideways. In a corner it is the one that the body covers more of,
  and of equal ones the one on the x axis. Without a wall it is an ordinary one.
  """
  @spec wall(t() | nil) :: Touch.t()
  def wall(%__MODULE__{touched: {%Touch{} = x, _, %Touch{} = z}}),
    do: if(z.area > x.area + 1.0e-6, do: z, else: x)

  def wall(%__MODULE__{touched: {x, _, z}}), do: x || z || %Touch{}
  def wall(nil), do: %Touch{}

  @doc false
  # The only place that reads the raw result of a sweep. It also takes how far the sweep went.
  def new({result, slowing}, by) when is_float(slowing) do
    contact = new(result, by)
    if contact.unavailable, do: contact, else: %{contact | slowing: slowing}
  end

  def new({result, %Immersion{} = immersion}, by) do
    contact = new(result, by)
    if contact.unavailable, do: contact, else: %{contact | immersion: immersion}
  end

  def new({position, {_, down, _} = blocked, unavailable, touched}, {_, dy, _}) do
    %__MODULE__{
      position: position,
      blocked: blocked,
      touched: touched,
      grounded: down and dy < 0 and not unavailable,
      unavailable: unavailable
    }
  end
end
