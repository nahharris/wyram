defmodule Wyram.Styles do
  @moduledoc false
  use Wyram.Plugin.Catalog, kind: :style
  alias Wyram.Ability.{Kick, Punch}
  alias Wyram.Poses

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
        flying_kick: Poses.FlyingKick,
        flying_kick_left: Poses.FlyingKickLeft,
        air_kick: Poses.AirKick,
        air_kick_left: Poses.AirKickLeft,
        stomp_charge: Poses.StompCharge,
        stomp: Poses.Stomp,
        leg_sweep: Poses.LegSweep,
        leg_sweep_left: Poses.LegSweepLeft,
        two_foot_kick_charge: Poses.TwoFootKickCharge,
        two_foot_kick: Poses.TwoFootKick,
        uppercut: Poses.Uppercut,
        uppercut_left: Poses.UppercutLeft,
        rising_kick_charge: Poses.RisingKickCharge,
        rising_kick_charge_left: Poses.RisingKickChargeLeft,
        rising_kick: Poses.RisingKick,
        rising_kick_left: Poses.RisingKickLeft,
        rope_kick: Poses.RopeKick,
        rope_kick_left: Poses.RopeKickLeft,
        swing_kick_charge: Poses.SwingKickCharge,
        swing_kick: Poses.SwingKick
      }
    }
  end

  # A slash at the press and a big one out of a charge, for every movement.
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
          moves: %{},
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
          moves: %{},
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
        kick_left: Poses.BigSlashLeft
      }
    }
  end
end
