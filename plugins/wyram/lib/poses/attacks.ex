defmodule Wyram.Poses.Attacks do
  @moduledoc false
  use Wyram.Plugin.Catalog, kind: :pose
  import Wyram.Poses.Sides

  # A light attack lands at the click, so its pose is at full reach after about 0.05 seconds. A heavy
  # one has two poses: `...Charge` winds up and holds as long as the button is down, and the other one
  # begins where the charge ends. An attack with one side is written for the right one and mirrored.

  # The body turns behind the right fist, whatever the legs do.
  defsides Punch, PunchLeft do
    %{
      length: 0.36,
      blend: 0.05,
      own_view: %{parts: [:right_arm], raise: 12},
      others: :move,
      frames: [
        {0.0,
         %{
           torso: {4, 0, 24},
           head: {-2, 0, -24},
           right_arm: {20, 12},
           right_lower_arm: 105,
           left_arm: {60, 4},
           left_lower_arm: 80
         }},
        {0.16,
         %{
           torso: {14, 0, -42},
           head: {-10, 0, 40},
           right_arm: {96, 38},
           right_lower_arm: 0,
           left_arm: {5, 14},
           left_lower_arm: 105
         }},
        {0.42,
         %{
           torso: {14, 0, -42},
           head: {-10, 0, 40},
           right_arm: {94, 38},
           right_lower_arm: 2
         }},
        {1.0,
         %{
           torso: {4, 0, -4},
           head: {-2, 0, 4},
           right_arm: {30, 8},
           right_lower_arm: 60,
           left_arm: {30, 8},
           left_lower_arm: 60
         }}
      ]
    }
  end

  # The body winds up behind raised fists, whatever the legs do.
  defsides KickCharge, KickChargeLeft do
    %{
      length: 0.3,
      blend: 0.06,
      own_view: %{parts: [:left_arm, :right_arm], raise: 15},
      others: :move,
      frames: [
        {0.0, %{torso: 0, head: 0, left_arm: {30, 6}, right_arm: {10, 6}}},
        {1.0,
         %{
           torso: {12, 0, 38},
           head: {-8, 0, -36},
           left_arm: {78, 0},
           left_lower_arm: 65,
           right_arm: {-8, 18},
           right_lower_arm: 110
         }}
      ]
    }
  end

  # The right sole goes straight ahead, and the body leans back over the other leg.
  defsides Kick, KickLeft do
    %{
      length: 0.55,
      blend: 0.05,
      own_view: %{parts: [:right_leg], raise: 28},
      touching: :ground,
      frames: [
        {0.0,
         %{
           root: {-4, 0, 10},
           torso: 14,
           head: {-8, 0, -10},
           left_leg: {4, 4},
           left_lower_leg: -14,
           left_foot: 6,
           right_leg: {100, 2},
           right_lower_leg: -115,
           right_foot: 10,
           left_arm: {50, 20},
           left_lower_arm: 70,
           right_arm: {-10, 26},
           right_lower_arm: 60
         }},
        {0.2,
         %{
           root: {-28, 0, -8},
           torso: 14,
           head: {14, 0, 8},
           left_leg: {-20, 4},
           left_lower_leg: -12,
           left_foot: 4,
           right_leg: {66, -4},
           right_lower_leg: 0,
           right_foot: 6,
           left_arm: {30, 48},
           left_lower_arm: 35,
           right_arm: {-45, 34},
           right_lower_arm: 25
         }},
        {0.45,
         %{
           root: {-28, 0, -8},
           right_leg: {65, -4},
           right_lower_leg: -2,
           left_leg: {-20, 4},
           left_lower_leg: -12,
           left_foot: 4
         }},
        {0.7,
         %{
           root: -8,
           torso: 12,
           head: {-4, 0, 0},
           left_leg: {-2, 4},
           left_lower_leg: -12,
           left_foot: 6,
           right_leg: {76, 2},
           right_lower_leg: -90
         }},
        {1.0,
         %{
           root: 0,
           torso: 4,
           head: -4,
           left_leg: {-4, 4},
           left_lower_leg: -8,
           left_foot: 12,
           right_leg: {18, 4},
           right_lower_leg: -18,
           right_foot: 0,
           left_arm: {25, 10},
           left_lower_arm: 45,
           right_arm: {15, 10},
           right_lower_arm: 45
         }}
      ]
    }
  end
end
