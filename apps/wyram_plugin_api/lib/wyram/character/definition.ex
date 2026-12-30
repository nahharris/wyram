defmodule Wyram.Character.Definition do
  @moduledoc """
  Which creature a character is, how it looks and where it starts.

  Optional `food` names the block a hungry player may gather and eat by hand.
  `drink` names a liquid that quenches thirst and `burn` a liquid that harms
  the creature in proportion to immersion. Neither role is implicit.

  In a world in Survival a strike or a fall can kill a creature, which then comes back where it started.
  With `dies: false` it only takes the push, as a practice dummy does. For the player the mode decides.

  A creature is a `body` with `abilities`, in the order in which they run. `style` is the
  `Wyram.Character.Style` of its empty hands: more abilities, which make room for those of a weapon while it
  holds one. `weapon` is the `Wyram.Character.Weapon` that it holds all the time. The player selects one.
  `gadget` is a `Wyram.Character.Gadget` that it wears in its first slot, such as a shield.

  With `inventory: true` it carries a `Wyram.Inventory`, which starts empty. What lies in the selected slot is
  in its hand, and it wears what lies in the gadget slots.

  `poses` says which `Wyram.Character.Pose` a name stands for when an ability of this creature asks
  for it with `Wyram.Character.Turn.pose/3`. A name that is missing shows a standard pose.
  """
  alias Wyram.Ability

  alias Wyram.Ability.{
    Bounce,
    Crawl,
    Hang,
    Hook,
    Jump,
    Land,
    Roll,
    Scramble,
    Slide,
    Sneak,
    Swim,
    Walk,
    WallSlide
  }

  alias Wyram.Block.Ref
  alias Wyram.Character.{Body, Gadget, Style, Weapon}

  @max_abilities 16

  defstruct id: "player",
            model: "default",
            body: nil,
            abilities: [],
            style: nil,
            weapon: nil,
            gadget: nil,
            food: nil,
            drink: nil,
            burn: nil,
            dies: true,
            inventory: false,
            poses: %{},
            position: {0.5, 71.38, 0.5},
            yaw: 0.0,
            pitch: -0.15

  @type t :: %__MODULE__{
          id: String.t(),
          model: String.t(),
          body: Body.t() | nil,
          abilities: [Ability.settings()],
          style: Style.t() | nil,
          weapon: Weapon.t() | nil,
          gadget: Gadget.t() | nil,
          food: Ref.t() | nil,
          drink: Ref.t() | nil,
          burn: Ref.t() | nil,
          dies: boolean(),
          inventory: boolean(),
          poses: %{String.t() => String.t()},
          position: {number(), number(), number()},
          yaw: number(),
          pitch: number()
        }

  @doc """
  The player of a game that declares no creatures.

  It has an inventory, the standard body and every built-in ability except flying, all with their default
  settings.
  """
  @spec player(String.t()) :: t()
  def player(model \\ "default") do
    %__MODULE__{
      model: model,
      inventory: true,
      body: %Body{},
      abilities: [
        %Bounce{},
        %Hook{},
        %Roll{},
        %WallSlide{},
        %Hang{},
        %Scramble{},
        %Swim{},
        %Jump{},
        %Land{},
        %Crawl{},
        %Sneak{},
        %Walk{},
        %Slide{}
      ]
    }
  end

  @spec valid?(term()) :: boolean()
  def valid?(definition), do: validate(definition) == :ok

  @doc "Check a definition. Errors name the ability or the part of the body that is wrong."
  @spec validate(term()) :: :ok | {:error, String.t()}
  def validate(%__MODULE__{} = d) do
    with :ok <- check(placed?(d), "invalid character id, model or starting place"),
         :ok <- check(valid_block?(d.food), "invalid food block"),
         :ok <- check(valid_block?(d.drink), "invalid drink block"),
         :ok <- check(valid_block?(d.burn), "invalid burn block"),
         :ok <- check(is_boolean(d.dies), "dies must be true or false"),
         :ok <- check(is_boolean(d.inventory), "inventory must be true or false"),
         :ok <- check(Style.poses?(d.poses), "poses must be at most 64 names of poses"),
         :ok <- Body.validate(d.body),
         :ok <- validate_optional(d.style, Style),
         :ok <- validate_optional(d.weapon, Weapon),
         :ok <- validate_optional(d.gadget, Gadget),
         :ok <- validate_abilities(d.abilities, d.style),
         :ok <- validate_armed(d, d.weapon),
         do: validate_worn(d, d.gadget)
  end

  def validate(_), do: {:error, "invalid character definition"}

  @doc "Whether this creature could hold a weapon, with the abilities of both."
  @spec validate_armed(t(), Weapon.t() | nil) :: :ok | {:error, String.t()}
  def validate_armed(_definition, nil), do: :ok
  def validate_armed(d, %Weapon{style: style}), do: validate_abilities(d.abilities, style)

  defp validate_worn(_definition, nil), do: :ok

  defp validate_worn(d, gadget) do
    style = if d.weapon, do: d.weapon.style, else: d.style
    Gadget.validate_worn(gadget, Style.abilities(style) ++ d.abilities)
  end

  defp validate_optional(nil, _module), do: :ok
  defp validate_optional(value, module), do: module.validate(value)

  @doc false
  def references(d), do: Enum.reject([d.food, d.drink, d.burn], &is_nil/1)

  defp valid_block?(nil), do: true

  defp valid_block?(%Ref{plugin_id: plugin, local_id: local} = ref),
    do: Ref.new(plugin, local) == {:ok, ref}

  defp valid_block?(_), do: false

  defp check(true, _message), do: :ok
  defp check(false, message), do: {:error, message}

  defp placed?(d) do
    label?(d.id) and label?(d.model) and position?(d.position) and
      is_number(d.yaw) and abs(d.yaw) <= 1000 and is_number(d.pitch) and abs(d.pitch) <= 1.55
  end

  defp validate_abilities(abilities, style)
       when is_list(abilities) and length(abilities) <= @max_abilities,
       do: Style.validate_abilities(Style.abilities(style) ++ abilities)

  defp validate_abilities(_, _),
    do: {:error, "abilities must be a list of at most #{@max_abilities} abilities"}

  defp label?(v), do: is_binary(v) and byte_size(v) in 1..64 and String.valid?(v)
  defp position?({x, y, z}), do: Enum.all?([x, y, z], &(is_number(&1) and abs(&1) <= 1_000_000))
  defp position?(_), do: false
end
