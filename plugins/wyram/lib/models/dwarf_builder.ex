defmodule Wyram.Models.DwarfBuilder do
  @moduledoc false
  # Sizes are design pixels. The project owner approved them: 3.75 of leg, 3.75 of body and
  # 3.5 of head. A dwarf looks toward negative Z, so its left side is at negative X. Boxes
  # overlap a little at the joints, so bending one opens no gap.
  alias Wyram.Character.Model
  alias Wyram.Units

  @head [3.8, 3.5, 3.6]
  @thigh 1.5
  @shin 1.35
  @foot 0.9
  @upper_arm 2
  @lower_arm 2.1

  @pants [47, 55, 44]
  @boots [67, 48, 36]

  def player(id), do: dwarf(id, "hero", [72, 117, 79], [202, 164, 128])
  def companion(id), do: dwarf(id, "friend", [153, 89, 57], [178, 135, 102])

  defp dwarf(id, prefix, shirt, skin) do
    bones =
      [
        {"root", nil, "root", [0, 0, 0], []},
        {"hips", "root", "hips", [0, @thigh + @shin + @foot, 0],
         [box([0, 0.25, 0], [4.4, 0.5, 3], @boots)]},
        {"body", "hips", "torso", [0, 0, 0], [box([0, 2.125, 0], [4.4, 3.25, 3], shirt)]},
        {"head", "body", "head", [0, 3.75, 0], head(skin)}
      ] ++
        arm("l", "left", -1, shirt, skin) ++
        arm("r", "right", 1, shirt, skin) ++
        leg("l", "left", -1) ++
        leg("r", "right", 1) ++
        [
          {"grip_l", "forearm_l", "left_hand", [0, -@lower_arm, 0], []},
          {"grip_r", "forearm_r", "right_hand", [0, -@lower_arm, 0], []},
          {"hat", "head", "", [0, 3.5, 0], []}
        ]

    %Model{
      id: id,
      base_height: Units.blocks(1, 3),
      bones: Enum.map(bones, &bone(&1, prefix)),
      attachments: %{
        "left_hand" => prefix <> "_grip_l",
        "right_hand" => prefix <> "_grip_r",
        "head" => prefix <> "_hat"
      },
      capabilities: ["humanoid"]
    }
  end

  defp head(skin) do
    [width, height, depth] = @head
    unit = width / 6
    eyes = height * 0.6
    front = -depth / 2 - 0.02

    face =
      for side <- [-1, 1],
          {y, z, size, color} <- [
            {eyes, front, [1.5 * unit, 0.8 * unit + 0.1, 0.08], [232, 229, 205]},
            {eyes, front - 0.05, [0.6 * unit, 0.8 * unit + 0.1, 0.04], [51, 89, 58]},
            {eyes + 0.75 * unit, front, [1.7 * unit, 0.35, 0.08], [65, 50, 36]}
          ],
          do: box([side * 1.3 * unit, y, z], size, color)

    [box([0, height / 2, 0], @head, skin) | face]
  end

  defp arm(suffix, side, sign, shirt, skin) do
    [
      {"arm_" <> suffix, "body", side <> "_arm", [sign * 2.9, 3.2, 0],
       [box([0, -0.675, 0], [1.6, 2.85, 1.8], shirt)]},
      {"forearm_" <> suffix, "arm_" <> suffix, side <> "_lower_arm", [0, -@upper_arm, 0],
       [
         box([0, -0.45, 0], [1.48, 1.6, 1.68], shade(shirt, 0.93)),
         box([0, 0.5 - @lower_arm, 0], [1.6, 1, 1.8], skin)
       ]}
    ]
  end

  defp leg(suffix, side, sign) do
    [
      {"leg_" <> suffix, "hips", side <> "_leg", [sign * 1.15, 0, 0],
       [box([0, -@thigh / 2, 0], [1.8, @thigh + 0.5, 2], @pants)]},
      {"shin_" <> suffix, "leg_" <> suffix, side <> "_lower_leg", [0, -@thigh, 0],
       [box([0, -@shin / 2, 0], [1.68, @shin + 0.4, 1.88], shade(@pants, 0.92))]},
      {"foot_" <> suffix, "shin_" <> suffix, side <> "_foot", [0, -@shin, 0],
       [box([0, 0.05 - @foot / 2, -0.2], [1.92, @foot + 0.1, 2.5], @boots)]}
    ]
  end

  defp bone({name, parent, role, pivot, boxes}, prefix) do
    %{
      name: prefix <> "_" <> name,
      parent: if(parent, do: prefix <> "_" <> parent, else: nil),
      role: role,
      pivot: vector(pivot),
      boxes: boxes
    }
  end

  defp shade(color, amount), do: Enum.map(color, &round(&1 * amount))
  defp box(center, size, color), do: %{center: vector(center), size: vector(size), color: color}
  defp vector(values), do: Enum.map(values, &Units.pixels/1)
end
