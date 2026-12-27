defmodule Wyram.Character.Pose do
  @moduledoc """
  A pose as data: the angles of a body's joints over time. It only changes how a creature looks.

      defpose Wave do
        %{
          loop: :seconds,
          length: 0.8,
          frames: [
            {0.0, %{right_arm: {160, 10}, right_lower_arm: 20}},
            {0.5, %{right_arm: {160, 40}, right_lower_arm: 40}}
          ]
        }
      end

  ## Frames

  A frame is `{part, joints}`. `part` says when, from 0 at the start to 1 at the end. A joint goes
  smoothly from one frame that lists it to the next that does, so a frame lists only the joints
  that matter there. It never goes past an angle you wrote: two equal angles hold it still, and
  evenly spaced ones move it evenly. A joint that no frame lists rests, unless `others` says something else. One frame alone is a pose
  that holds still.

  A joint is a role of `Wyram.Character.Model`. Its angles are `{forward, out, turn}` in degrees
  from the resting body, as seen from the part it hangs from. `{forward, out}` or only `forward`
  will do:

  - `forward` swings a limb forward and up, and leans the root, hips, torso and head forward. So an
    elbow bends with a positive angle and a knee with a negative one. A foot lifts its toes.
    A hand turns what it holds.
  - `out` moves a limb away from the body, and leans the others to the right.
  - `turn` turns a part around its own length: a limb outward, the others to the right.

  `root` turns the whole body around its middle.

  ## Fields

  - `loop`: nil plays the pose once and holds its end. `:seconds` repeats it over time, `:blocks`
    over the way the creature moves in any direction. `:blocks_forward` and `:blocks_right` count
    only that direction, and run backward when the creature goes the other way.
  - `length`: how long it takes once, in seconds, or how far the creature moves in it, in blocks at the
    size of its model.
  - `touching`: where the body is held. `:ground` puts its lowest part on the ground, `:feet` also
    keeps the feet in their place, and `:ceiling` puts its highest part at the top of the space the
    creature fills, for a ceiling or for hanging by the hands. `:nothing` keeps its middle in the middle of that space.
  - `look`: what follows the look up and down, on top of the angles: the `:head`, the whole `:body` or `:none`.
  - `others`: what the joints do that no frame lists. `:rest`, or `:move` as they would without this pose,
    such as the legs of a creature that throws while it runs. `:move` also keeps `touching` and
    `look` of that other pose, and suits a pose that doesn't list the `root`.
  - `blend`: how long the change into this pose and out of it takes, in seconds.
  - `own_view`: what players see of it on their own body while they look through its eyes, where the
    rest of the body is hidden. `%{parts: [:right_arm], raise: 10}` shows the right arm with all that
    hangs from it. It follows the look, and `raise` turns it up around the eyes by so many degrees, which
    brings a leg into view. The end of a limb at the body stays below the view, so it never looks cut
    off. nil shows nothing.
  """
  @roles [:root, :hips, :torso, :head] ++
           for(
             part <- ["arm", "lower_arm", "hand", "leg", "lower_leg", "foot"],
             side <- ["left", "right"],
             do: :"#{side}_#{part}"
           )
  @role_names Enum.map(@roles, &Atom.to_string/1)
  @loops [:seconds, :blocks, :blocks_forward, :blocks_right]
  @choices [
    touching: [:ground, :feet, :ceiling, :nothing],
    look: [:head, :body, :none],
    others: [:rest, :move]
  ]
  @numbers [length: {0.02, 60}, blend: {0.05, 2}]
  @frames 24
  @angle 360
  @raise 90

  defstruct id: nil,
            loop: nil,
            length: 1.0,
            touching: :ground,
            look: :head,
            others: :rest,
            blend: 0.12,
            own_view: nil,
            frames: []

  @typedoc "`joints` holds `[forward, out, turn]` for each role."
  @type frame :: %{at: number(), joints: %{String.t() => [number()]}}
  @type t :: %__MODULE__{
          id: String.t(),
          loop: :seconds | :blocks | :blocks_forward | :blocks_right | nil,
          length: number(),
          touching: :ground | :feet | :ceiling | :nothing,
          look: :head | :body | :none,
          others: :rest | :move,
          blend: number(),
          own_view: %{parts: [atom()], raise: number()} | nil,
          frames: [frame()]
        }

  @doc "Build a pose from authored fields. Errors name the field, or the frame and the joint."
  @spec new!(map()) :: t()
  def new!(fields) do
    known = Map.keys(%__MODULE__{}) -- [:__struct__, :id]

    for {name, _} <- fields, name != :id and name not in known do
      raise ArgumentError, "a pose has no field #{inspect(name)}, only #{list(known)}"
    end

    frames = Map.get(fields, :frames, [])
    if not is_list(frames), do: raise(ArgumentError, "frames must be a list")
    frames = numbered(frames, &frame!/2)
    pose = struct!(__MODULE__, Map.put(fields, :frames, frames))

    case validate(pose) do
      :ok -> pose
      {:error, message} -> raise ArgumentError, message
    end
  end

  defp frame!({at, joints}, number) when is_map(joints) do
    if not is_number(at),
      do: raise(ArgumentError, "frame #{number} starts with a number from 0 to 1")

    %{at: at, joints: Map.new(joints, &joint!(&1, number))}
  end

  defp frame!(other, number),
    do: raise(ArgumentError, "frame #{number} must be {part, joints}, got #{inspect(other)}")

  defp joint!({role, angles}, number) do
    if role not in @roles do
      raise ArgumentError,
            "frame #{number} has no joint #{inspect(role)}, only #{list(@roles)}"
    end

    {Atom.to_string(role), angles!(angles, "frame #{number}, #{role}")}
  end

  defp angles!(forward, _place) when is_number(forward), do: [forward, 0, 0]
  defp angles!({forward, out}, _place), do: [forward, out, 0]
  defp angles!({forward, out, turn}, _place), do: [forward, out, turn]

  defp angles!(other, place) do
    raise ArgumentError,
          "#{place}: angles are {forward, out, turn} in degrees, got #{inspect(other)}"
  end

  @doc "Check a complete pose, as the game gets it from a package."
  @spec validate(term()) :: :ok | {:error, String.t()}
  def validate(%__MODULE__{} = pose) do
    errors = [
      not label?(pose.id) && "a pose needs an id of 1 to 64 bytes",
      pose.loop not in [nil | @loops] && "loop must be nil or one of #{list(@loops)}",
      Enum.find_value(@choices, &choice_error(&1, pose)),
      Enum.find_value(@numbers, &number_error(&1, pose)),
      own_view_error(Map.get(pose, :own_view)),
      frames_error(pose)
    ]

    case Enum.find(errors, & &1) do
      nil -> :ok
      message -> {:error, message}
    end
  end

  def validate(other), do: {:error, "#{inspect(other)} is not a pose"}

  @doc "What the client gets. Most poses have no view of their own, and then it is left out."
  @spec to_wire(t()) :: map()
  def to_wire(pose) do
    wire = Map.from_struct(pose)
    if wire[:own_view], do: wire, else: Map.delete(wire, :own_view)
  end

  # A package from before a field doesn't have it, and then the default counts, here and in the client.
  defp choice_error({name, values}, pose) do
    if Map.get(pose, name, Map.fetch!(%__MODULE__{}, name)) not in values,
      do: "#{name} must be one of #{list(values)}"
  end

  defp number_error({name, {min, max}}, pose) do
    if not within?(Map.fetch!(pose, name), min, max),
      do: "#{name} must be a number from #{min} to #{max}"
  end

  defp own_view_error(nil), do: nil

  defp own_view_error(%{parts: [_ | _] = parts, raise: raise} = view) when map_size(view) == 2 do
    cond do
      role = Enum.find(parts, &(&1 not in @roles)) ->
        "own_view has no part #{inspect(role)}, only #{list(@roles)}"

      not within?(raise, -@raise, @raise) ->
        "own_view: raise must be a number from -#{@raise} to #{@raise}"

      true ->
        nil
    end
  end

  defp own_view_error(other),
    do: "own_view must be nil or %{parts: [role], raise: degrees}, got #{inspect(other)}"

  defp frames_error(%{frames: frames} = pose)
       when is_list(frames) and length(frames) in 1..@frames do
    errors = numbered(frames, &frame_error(&1, &2, pose))
    late = Enum.zip(frames, tl(frames)) |> Enum.find_index(fn {a, b} -> a[:at] >= b[:at] end)

    cond do
      message = Enum.find(errors, & &1) -> message
      late -> "frame #{late + 2} must be later than the one before"
      Enum.all?(frames, &(&1.joints == %{})) -> "a pose needs at least one joint"
      true -> nil
    end
  end

  defp frames_error(_), do: "a pose needs a list of 1 to #{@frames} frames"

  defp frame_error(%{at: at, joints: joints} = frame, number, pose)
       when map_size(frame) == 2 and is_map(joints) do
    cond do
      not within?(at, 0, 1) ->
        "frame #{number} must be at a part from 0 to 1, got #{inspect(at)}"

      at == 1 and pose.loop != nil ->
        "frame #{number}: a loop ends where it starts, so leave out the frame at 1"

      true ->
        Enum.find_value(joints, &joint_error(&1, number))
    end
  end

  defp frame_error(_, number, _), do: "frame #{number} must have a part and joints"

  defp joint_error({role, [_, _, _] = angles}, number) when role in @role_names do
    if not Enum.all?(angles, &within?(&1, -@angle, @angle)),
      do: "frame #{number}, #{role}: angles must be numbers from -#{@angle} to #{@angle}"
  end

  defp joint_error({role, _}, number), do: "frame #{number} has a wrong joint #{inspect(role)}"

  defp numbered(frames, fun),
    do: frames |> Enum.with_index(1) |> Enum.map(fn {f, i} -> fun.(f, i) end)

  defp within?(value, min, max), do: is_number(value) and value >= min and value <= max
  defp label?(value), do: is_binary(value) and byte_size(value) in 1..64 and String.valid?(value)
  defp list(names), do: Enum.map_join(names, ", ", &inspect/1)
end
