defmodule Wyram.Styles do
  @moduledoc false
  use Wyram.Plugin.Catalog, kind: :style
  alias Wyram.Ability.{Kick, Punch}
  alias Wyram.Poses

  # Attacks with both feet look the same on both sides.
  defstyle BareHands do
    %{
      abilities: [%Punch{}, %Kick{}],
      poses: %{
        punch: Poses.Punch,
        punch_left: Poses.PunchLeft,
        kick_charge: Poses.KickCharge,
        kick_charge_left: Poses.KickChargeLeft,
        kick: Poses.Kick,
        kick_left: Poses.KickLeft,
        shoulder: Poses.Shoulder,
        shoulder_left: Poses.ShoulderLeft,
        flying_kick_charge: Poses.FlyingKickCharge,
        flying_kick_charge_left: Poses.FlyingKickCharge,
        flying_kick: Poses.FlyingKick,
        flying_kick_left: Poses.FlyingKickLeft,
        air_kick: Poses.AirKick,
        air_kick_left: Poses.AirKickLeft,
        stomp_charge: Poses.StompCharge,
        stomp_charge_left: Poses.StompCharge,
        stomp: Poses.Stomp,
        stomp_left: Poses.Stomp,
        leg_sweep: Poses.LegSweep,
        leg_sweep_left: Poses.LegSweepLeft,
        two_foot_kick_charge: Poses.TwoFootKickCharge,
        two_foot_kick_charge_left: Poses.TwoFootKickCharge,
        two_foot_kick: Poses.TwoFootKick,
        two_foot_kick_left: Poses.TwoFootKick,
        uppercut: Poses.Uppercut,
        uppercut_left: Poses.UppercutLeft,
        rising_kick_charge: Poses.RisingKickCharge,
        rising_kick_charge_left: Poses.RisingKickChargeLeft,
        rising_kick: Poses.RisingKick,
        rising_kick_left: Poses.RisingKickLeft,
        rope_kick: Poses.RopeKick,
        rope_kick_left: Poses.RopeKickLeft,
        swing_kick_charge: Poses.SwingKickCharge,
        swing_kick_charge_left: Poses.SwingKickCharge,
        swing_kick: Poses.SwingKick,
        swing_kick_left: Poses.SwingKick
      }
    }
  end

  # Slashes and stabs from the main hand. The light ones take a quarter of the health or a bit more, the
  # heavy ones half of it.
  defstyle Blade do
    %{
      abilities: [
        %Punch{
          hand: :main,
          reach: 2.75,
          width: 0.15,
          arc: 90.0,
          kind: :cut,
          harm: 0.25,
          push: 3.0,
          lift: 0.5,
          moves: %{
            run: %{arc: 140.0, push: 4.0, lift: 1.0},
            air: %{arc: 60.0, harm: 0.28, push: 3.5, lift: -1.0},
            slide: %{arc: 120.0, aim: :low, harm: 0.22, push: 1.5, lift: 4.0},
            roll: %{reach: 3.0, arc: 0.0, kind: :pierce, harm: 0.3, push: 2.0},
            rope: %{width: 0.25, arc: 160.0, harm: 0.28, push: 5.0}
          },
          cooldown: 0.5,
          chain: 1.2
        },
        %Kick{
          hand: :main,
          reach: 2.75,
          width: 0.2,
          arc: 120.0,
          kind: :cut,
          harm: 0.5,
          push: 6.0,
          lift: 1.5,
          moves: %{
            run: %{reach: 3.0, arc: 50.0, harm: 0.55, push: 7.0, leap: 5.0},
            air: %{
              reach: 1.6,
              width: 0.3,
              arc: 0.0,
              aim: :down,
              kind: :pierce,
              harm: 0.6,
              push: 2.0,
              lift: 0.0
            },
            slide: %{arc: 80.0, push: 5.0, lift: 6.0},
            roll: %{arc: 40.0, harm: 0.55, push: 3.0, lift: 8.0},
            rope: %{width: 0.3, arc: 360.0, push: 9.0}
          },
          cooldown: 0.8
        }
      ],
      poses: %{
        punch: Poses.Slash,
        punch_left: Poses.SlashLeft,
        punch_back: Poses.SlashBack,
        punch_back_left: Poses.SlashBackLeft,
        kick_charge: Poses.BigSlashCharge,
        kick_charge_left: Poses.BigSlashChargeLeft,
        kick: Poses.BigSlash,
        kick_left: Poses.BigSlashLeft,
        shoulder: Poses.PassingSlash,
        shoulder_left: Poses.PassingSlashLeft,
        flying_kick_charge: Poses.BigSlashCharge,
        flying_kick_charge_left: Poses.BigSlashChargeLeft,
        flying_kick: Poses.LeapingCut,
        flying_kick_left: Poses.LeapingCutLeft,
        air_kick: Poses.AirSlash,
        air_kick_left: Poses.AirSlashLeft,
        stomp_charge: Poses.DownwardStabCharge,
        stomp_charge_left: Poses.DownwardStabChargeLeft,
        stomp: Poses.DownwardStab,
        stomp_left: Poses.DownwardStabLeft,
        leg_sweep: Poses.LowCut,
        leg_sweep_left: Poses.LowCutLeft,
        two_foot_kick_charge: Poses.LowGuard,
        two_foot_kick_charge_left: Poses.LowGuardLeft,
        two_foot_kick: Poses.RisingSlash,
        two_foot_kick_left: Poses.RisingSlashLeft,
        uppercut: Poses.QuickStab,
        uppercut_left: Poses.QuickStabLeft,
        rising_kick_charge: Poses.LowGuard,
        rising_kick_charge_left: Poses.LowGuardLeft,
        rising_kick: Poses.RisingCut,
        rising_kick_left: Poses.RisingCutLeft,
        rope_kick: Poses.RopeSlash,
        rope_kick_left: Poses.RopeSlashLeft,
        swing_kick_charge: Poses.SpinningCutCharge,
        swing_kick_charge_left: Poses.SpinningCutChargeLeft,
        swing_kick: Poses.SpinningCut,
        swing_kick_left: Poses.SpinningCutLeft
      }
    }
  end
end
