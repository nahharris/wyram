defmodule Wyram.Character.Contact do
  @moduledoc """
  What a body met in the terrain, after a step or as the answer to a query.

  - `position` is where the body ended up.
  - `blocked` says for x, y and z whether terrain stopped it.
  - `grounded` is true when terrain stopped it from below.
  - `landed` is true in the step in which a creature reaches the ground.
  - `impact` is the velocity just before the terrain stopped it. It is nil in answers.
  - `immersion` is the `Wyram.Character.Immersion` of the body at `position`: in which liquid it is
    and how deep. It is nil where the body is dry.
  - `unavailable` is true when terrain was missing. The rest then says nothing.

  Later versions add fields, in answers, arrivals and landings alike. Read the fields you need by
  name. Don't build a contact or compare a whole one.
  """
  alias Wyram.Character.Immersion

  defstruct position: {0.0, 0.0, 0.0},
            blocked: {false, false, false},
            grounded: false,
            landed: false,
            impact: nil,
            immersion: nil,
            unavailable: false

  @type vector :: {number(), number(), number()}
  @type t :: %__MODULE__{
          position: vector(),
          blocked: {boolean(), boolean(), boolean()},
          grounded: boolean(),
          landed: boolean(),
          impact: vector() | nil,
          immersion: Immersion.t() | nil,
          unavailable: boolean()
        }

  @doc "Whether the body had room all the way. Missing terrain never counts as room."
  @spec clear?(t()) :: boolean()
  def clear?(%__MODULE__{} = contact),
    do: contact.blocked == {false, false, false} and not contact.unavailable

  @doc false
  # The only place that reads the raw result of a sweep. It also takes how far the sweep went.
  def new({result, %Immersion{} = immersion}, by) do
    contact = new(result, by)
    if contact.unavailable, do: contact, else: %{contact | immersion: immersion}
  end

  def new({position, {_, down, _} = blocked, unavailable}, {_, dy, _}) do
    %__MODULE__{
      position: position,
      blocked: blocked,
      grounded: down and dy < 0 and not unavailable,
      unavailable: unavailable
    }
  end
end
