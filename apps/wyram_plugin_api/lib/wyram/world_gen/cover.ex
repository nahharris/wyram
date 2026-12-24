defmodule Wyram.WorldGen.Cover do
  @moduledoc """
  A block that takes the place of the rock of an underworld biome where it touches a cave.

  `on` is `:floor` or `:ceiling`. The cover lies in patches, where the noise of `field` is above
  `threshold`: 0 covers everything, 0.5 about half, and hardly anything lies above 0.8. `depth`
  tells how many blocks it reaches into the rock, up to 4. On steep walls a deeper cover shows
  more. The first cover of a biome that fits a place wins.
  """
  alias Wyram.WorldGen.{Field, Schema}

  defstruct on: :floor,
            block: nil,
            field: %Field{scale: 16.0, octaves: 2, salt: 311},
            threshold: 0.5,
            depth: 1

  @type t :: %__MODULE__{}

  def new!(attrs), do: Schema.new!(__MODULE__, attrs)

  def validate(value) do
    Schema.result(
      Schema.complete?(value, __MODULE__) and value.on in [:floor, :ceiling] and
        Schema.ref?(value.block) and Field.validate(value.field) == :ok and
        Schema.number?(value.threshold, 0, 1) and Schema.integer?(value.depth, 1, 4)
    )
  end
end
