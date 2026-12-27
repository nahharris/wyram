defmodule Wyram.Poses.Blade do
  @moduledoc false
  use Wyram.Plugin.Catalog, kind: :pose
  import Wyram.Poses.Sides

  # Attacks with a blade in the right hand, and mirrored for the left one. As with bare hands, a slash is
  # in the middle of its way about 0.05 seconds after the click.

  # The forearm turns so that the edge goes ahead of the blade. The elbow opens on the way, and the tip
  # follows the hand first and overtakes it at the end.

  # From above the shoulder of the hand down across the body.
  defsides Slash, SlashLeft do
    %{
      length: 0.36,
      blend: 0.05,
      own_view: %{parts: [:right_arm], raise: 14},
      others: :move,
      frames: [
        {0.0,
         %{
           torso: {2, 0, 34},
           head: {0, 0, -32},
           right_arm: {120, 26},
           right_lower_arm: {60, 0, 40},
           left_arm: {20, 14},
           left_lower_arm: 60
         }},
        {0.18,
         %{
           torso: {10, 0, -4},
           head: {-6, 0, 4},
           right_arm: {90, 4},
           right_lower_arm: {10, 0, 45}
         }},
        {0.42,
         %{
           torso: {12, 0, -44},
           head: {-8, 0, 42},
           right_arm: {58, -26},
           right_lower_arm: {6, 0, 50},
           left_arm: {-20, 26},
           left_lower_arm: 40
         }},
        {1.0,
         %{
           torso: 0,
           head: 0,
           right_arm: {44, 16},
           right_lower_arm: {55, 0, 0},
           left_arm: {10, 10},
           left_lower_arm: 30
         }}
      ]
    }
  end

  # The other way with the back of the hand, up to its own side.
  defsides SlashBack, SlashBackLeft do
    %{
      length: 0.36,
      blend: 0.05,
      own_view: %{parts: [:right_arm], raise: 14},
      others: :move,
      frames: [
        {0.0,
         %{
           torso: {12, 0, -44},
           head: {-8, 0, 42},
           right_arm: {66, -34},
           right_lower_arm: {60, 0, -80},
           left_arm: {-10, 22},
           left_lower_arm: 40
         }},
        {0.18,
         %{
           torso: {10, 0, -6},
           head: {-6, 0, 6},
           right_arm: {84, 2},
           right_lower_arm: {12, 0, -105}
         }},
        {0.42,
         %{
           torso: {2, 0, 28},
           head: {0, 0, -26},
           right_arm: {98, 24},
           right_lower_arm: {6, 0, -110},
           left_arm: {24, 12},
           left_lower_arm: 60
         }},
        {1.0,
         %{
           torso: 0,
           head: 0,
           right_arm: {44, 16},
           right_lower_arm: {55, 0, 0},
           left_arm: {10, 10},
           left_lower_arm: 30
         }}
      ]
    }
  end

  # The blade goes up behind the shoulder.
  defsides BigSlashCharge, BigSlashChargeLeft do
    %{
      length: 0.3,
      blend: 0.06,
      own_view: %{parts: [:right_arm], raise: -46},
      others: :move,
      frames: [
        {0.0, %{torso: 0, head: 0, right_arm: {88, 8}, right_lower_arm: 40, left_arm: {10, 6}}},
        {1.0,
         %{
           torso: {-6, 0, 30},
           head: {4, 0, -28},
           right_arm: {122, 2},
           right_lower_arm: 40,
           left_arm: {60, 6},
           left_lower_arm: 40
         }}
      ]
    }
  end

  # From up there down across the whole body.
  defsides BigSlash, BigSlashLeft do
    %{
      length: 0.55,
      blend: 0.05,
      own_view: %{parts: [:right_arm], raise: 14},
      others: :move,
      frames: [
        {0.0,
         %{
           torso: {-2, 0, 28},
           head: {2, 0, -26},
           right_arm: {120, 4},
           right_lower_arm: 45,
           left_arm: {50, 8},
           left_lower_arm: 40
         }},
        {0.14, %{torso: {14, 0, -6}, head: {-8, 0, 6}, right_arm: {96, 6}, right_lower_arm: 4}},
        {0.34,
         %{
           torso: {18, 0, -46},
           head: {-12, 0, 43},
           right_arm: {66, -24},
           right_lower_arm: 6,
           left_arm: {-34, 30},
           left_lower_arm: 30
         }},
        {0.6,
         %{torso: {18, 0, -46}, head: {-12, 0, 43}, right_arm: {60, -24}, right_lower_arm: 8}},
        {1.0,
         %{
           torso: 0,
           head: 0,
           right_arm: {44, 16},
           right_lower_arm: 55,
           left_arm: {8, 10},
           left_lower_arm: 30
         }}
      ]
    }
  end
end
