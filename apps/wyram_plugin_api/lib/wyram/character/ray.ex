defmodule Wyram.Character.Ray do
  @moduledoc """
  What a line through the terrain met, as the answer to `Wyram.Character.Query.ray/3` and
  `Wyram.Character.Query.block/2`.

  - `touch` is the `Wyram.Character.Touch` of the first solid block on the line, or nil when there is
    none. A line covers nothing of the side it meets, so `area` is 0.0. `side` is nil when the line
    started inside of the block.
  - `cell` is the position of that block in whole numbers, or nil.
  - `position` is where the line ended: at the block, or where it was going.
  - `distance` is how long the line was up to there, in blocks.
  - `unavailable` is true when terrain was missing before the line met a block.

  Blocks without collision, such as grass and water, don't stop a line. Later versions add fields, so
  read those you need by name.
  """
  alias Wyram.Character.Touch

  defstruct position: {0.0, 0.0, 0.0}, distance: 0.0, touch: nil, cell: nil, unavailable: false

  @type vector :: {number(), number(), number()}
  @type cell :: {integer(), integer(), integer()}
  @type t :: %__MODULE__{
          position: vector(),
          distance: number(),
          touch: Touch.t() | nil,
          cell: cell() | nil,
          unavailable: boolean()
        }

  @doc false
  # The only place that reads the raw result of a ray. It also takes where the ray started.
  def new({{x, y, z} = position, hit, unavailable}, {a, b, c}) do
    {touch, cell} = hit || {nil, nil}
    distance = :math.sqrt((x - a) * (x - a) + (y - b) * (y - b) + (z - c) * (z - c))

    %__MODULE__{
      position: position,
      distance: distance,
      touch: touch,
      cell: cell,
      unavailable: unavailable
    }
  end
end
