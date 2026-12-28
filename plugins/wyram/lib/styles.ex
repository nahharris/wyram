defmodule Wyram.Styles do
  @moduledoc false
  use Wyram.Plugin.Catalog, kind: :style
  alias Wyram.Ability.{Draw, Kick, Load, Punch}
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
        swing_kick_left: Poses.SwingKick,
        crawl_punch: Poses.CrawlingPunch,
        crawl_punch_left: Poses.CrawlingPunchLeft,
        crawl_kick_charge: Poses.CrawlingPushCharge,
        crawl_kick_charge_left: Poses.CrawlingPushChargeLeft,
        crawl_kick: Poses.CrawlingPush,
        crawl_kick_left: Poses.CrawlingPushLeft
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
            crawl: %{arc: 100.0, harm: 0.22, push: 2.0, lift: 0.0},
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
          arc: 30.0,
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
            crawl: %{reach: 3.0, arc: 0.0, kind: :pierce, harm: 0.45, push: 4.0},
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
        swing_kick_left: Poses.SpinningCutLeft,
        crawl_punch: Poses.CrawlingSlash,
        crawl_punch_left: Poses.CrawlingSlashLeft,
        crawl_kick_charge: Poses.CrawlingStabCharge,
        crawl_kick_charge_left: Poses.CrawlingStabChargeLeft,
        crawl_kick: Poses.CrawlingStab,
        crawl_kick_left: Poses.CrawlingStabLeft
      }
    }
  end

  # Thrusts along a thin line, further than any other weapon. They miss whoever stands beside that line.
  defstyle Polearm do
    %{
      abilities: [
        %Punch{
          hand: :main,
          reach: 3.75,
          width: 0.1,
          kind: :pierce,
          harm: 0.2,
          push: 3.0,
          lift: 0.3,
          moves: %{
            run: %{harm: 0.24, push: 5.0, lift: 0.5},
            air: %{harm: 0.23, push: 3.5, lift: -1.0},
            slide: %{aim: :low, harm: 0.18, push: 1.5, lift: 3.0},
            crawl: %{reach: 3.5, harm: 0.18, push: 2.5},
            roll: %{reach: 3.0, harm: 0.22, push: 2.0},
            rope: %{width: 0.2, harm: 0.24, push: 5.0}
          },
          cooldown: 0.6,
          chain: 1.3
        },
        %Kick{
          hand: :main,
          reach: 3.75,
          width: 0.12,
          kind: :pierce,
          harm: 0.45,
          push: 6.0,
          lift: 1.0,
          moves: %{
            run: %{reach: 4.0, harm: 0.5, push: 8.0, leap: 4.0},
            air: %{reach: 2.2, width: 0.3, aim: :down, harm: 0.55, push: 2.0, lift: 0.0},
            slide: %{aim: :low, harm: 0.42, push: 5.0, lift: 3.0},
            crawl: %{reach: 4.0, harm: 0.42, push: 5.0},
            roll: %{harm: 0.48, push: 7.0, lift: 2.0, leap: 7.0},
            rope: %{reach: 4.0, width: 0.25, harm: 0.5, push: 9.0}
          },
          cooldown: 0.9
        }
      ],
      poses: %{
        punch: Poses.Thrust,
        punch_left: Poses.ThrustLeft,
        punch_back: Poses.HighThrust,
        punch_back_left: Poses.HighThrustLeft,
        kick_charge: Poses.OverheadCharge,
        kick_charge_left: Poses.OverheadChargeLeft,
        kick: Poses.OverheadStab,
        kick_left: Poses.OverheadStabLeft,
        shoulder: Poses.SpearCharge,
        shoulder_left: Poses.SpearChargeLeft,
        flying_kick_charge: Poses.OverheadCharge,
        flying_kick_charge_left: Poses.OverheadChargeLeft,
        flying_kick: Poses.DrivingThrust,
        flying_kick_left: Poses.DrivingThrustLeft,
        air_kick: Poses.DivingThrust,
        air_kick_left: Poses.DivingThrustLeft,
        stomp_charge: Poses.PlungeCharge,
        stomp_charge_left: Poses.PlungeChargeLeft,
        stomp: Poses.DownwardPlunge,
        stomp_left: Poses.DownwardPlungeLeft,
        leg_sweep: Poses.LowThrust,
        leg_sweep_left: Poses.LowThrustLeft,
        two_foot_kick_charge: Poses.SlidingStabCharge,
        two_foot_kick_charge_left: Poses.SlidingStabChargeLeft,
        two_foot_kick: Poses.SlidingStab,
        two_foot_kick_left: Poses.SlidingStabLeft,
        uppercut: Poses.ShortJab,
        uppercut_left: Poses.ShortJabLeft,
        rising_kick_charge: Poses.OverheadCharge,
        rising_kick_charge_left: Poses.OverheadChargeLeft,
        rising_kick: Poses.VaultingThrust,
        rising_kick_left: Poses.VaultingThrustLeft,
        rope_kick: Poses.RopeThrust,
        rope_kick_left: Poses.RopeThrustLeft,
        swing_kick_charge: Poses.LongPlungeCharge,
        swing_kick_charge_left: Poses.LongPlungeChargeLeft,
        swing_kick: Poses.LongPlunge,
        swing_kick_left: Poses.LongPlungeLeft,
        crawl_punch: Poses.CrawlingThrust,
        crawl_punch_left: Poses.CrawlingThrustLeft,
        crawl_kick_charge: Poses.CrawlingLungeCharge,
        crawl_kick_charge_left: Poses.CrawlingLungeChargeLeft,
        crawl_kick: Poses.CrawlingLunge,
        crawl_kick_left: Poses.CrawlingLungeLeft
      }
    }
  end

  # Slow blows with all of the body behind them. Nothing else harms or pushes as much.
  defstyle HeavyWeapon do
    %{
      abilities: [
        %Punch{
          hand: :main,
          reach: 2.75,
          width: 0.25,
          arc: 110.0,
          kind: :blunt,
          harm: 0.35,
          push: 9.0,
          lift: 2.0,
          moves: %{
            run: %{arc: 150.0, harm: 0.38, push: 12.0},
            air: %{arc: 30.0, harm: 0.4, push: 6.0, lift: -2.0},
            slide: %{arc: 140.0, aim: :low, harm: 0.3, push: 4.0, lift: 7.0},
            crawl: %{reach: 2.5, arc: 0.0, harm: 0.25, push: 10.0, lift: 1.0},
            roll: %{reach: 2.5, arc: 0.0, harm: 0.25, push: 14.0},
            rope: %{width: 0.35, arc: 160.0, harm: 0.38, push: 12.0}
          },
          cooldown: 1.1,
          chain: 1.9
        },
        %Kick{
          hand: :main,
          reach: 2.75,
          width: 0.35,
          arc: 30.0,
          kind: :blunt,
          harm: 0.7,
          push: 13.0,
          lift: 3.0,
          moves: %{
            run: %{reach: 3.0, arc: 0.0, harm: 0.65, push: 18.0, leap: 3.0},
            air: %{reach: 1.8, width: 0.7, arc: 0.0, aim: :down, harm: 0.8, push: 8.0, lift: 2.0},
            slide: %{arc: 60.0, push: 8.0, lift: 11.0},
            crawl: %{arc: 0.0, harm: 0.55, push: 14.0, lift: 2.0},
            roll: %{arc: 40.0, harm: 0.72, push: 6.0, lift: 13.0},
            rope: %{width: 0.45, arc: 60.0, push: 18.0}
          },
          charge: 1.0,
          cooldown: 1.4
        }
      ],
      poses: %{
        punch: Poses.HammerSwing,
        punch_left: Poses.HammerSwingLeft,
        punch_back: Poses.HammerSwingBack,
        punch_back_left: Poses.HammerSwingBackLeft,
        kick_charge: Poses.HammerCharge,
        kick_charge_left: Poses.HammerChargeLeft,
        kick: Poses.OverheadSmash,
        kick_left: Poses.OverheadSmashLeft,
        shoulder: Poses.RunningSwing,
        shoulder_left: Poses.RunningSwingLeft,
        flying_kick_charge: Poses.RamCharge,
        flying_kick_charge_left: Poses.RamChargeLeft,
        flying_kick: Poses.Ram,
        flying_kick_left: Poses.RamLeft,
        air_kick: Poses.HammerChop,
        air_kick_left: Poses.HammerChopLeft,
        stomp_charge: Poses.GroundSmashCharge,
        stomp_charge_left: Poses.GroundSmashChargeLeft,
        stomp: Poses.GroundSmash,
        stomp_left: Poses.GroundSmashLeft,
        leg_sweep: Poses.HammerSweep,
        leg_sweep_left: Poses.HammerSweepLeft,
        two_foot_kick_charge: Poses.SlidingWindup,
        two_foot_kick_charge_left: Poses.SlidingWindupLeft,
        two_foot_kick: Poses.UpwardSwing,
        two_foot_kick_left: Poses.UpwardSwingLeft,
        uppercut: Poses.HammerJab,
        uppercut_left: Poses.HammerJabLeft,
        rising_kick_charge: Poses.LowWindup,
        rising_kick_charge_left: Poses.LowWindupLeft,
        rising_kick: Poses.RisingSwing,
        rising_kick_left: Poses.RisingSwingLeft,
        rope_kick: Poses.RopeSwing,
        rope_kick_left: Poses.RopeSwingLeft,
        swing_kick_charge: Poses.RopeSmashCharge,
        swing_kick_charge_left: Poses.RopeSmashChargeLeft,
        swing_kick: Poses.RopeSmash,
        swing_kick_left: Poses.RopeSmashLeft,
        crawl_punch: Poses.CrawlingHammerJab,
        crawl_punch_left: Poses.CrawlingHammerJabLeft,
        crawl_kick_charge: Poses.CrawlingRamCharge,
        crawl_kick_charge_left: Poses.CrawlingRamChargeLeft,
        crawl_kick: Poses.CrawlingRam,
        crawl_kick_left: Poses.CrawlingRamLeft
      }
    }
  end

  # Stabs from close by, or winds up and throws. Each throw is the same, whatever the body does.
  defstyle Knife do
    %{
      abilities: [
        %Punch{
          hand: :main,
          reach: 2.0,
          width: 0.12,
          kind: :pierce,
          harm: 0.2,
          push: 2.0,
          lift: 0.3,
          moves: %{
            run: %{harm: 0.22, push: 3.5},
            air: %{harm: 0.23, push: 2.5, lift: -1.0},
            slide: %{aim: :low, harm: 0.18, push: 1.0, lift: 2.0},
            crawl: %{harm: 0.18, push: 1.5},
            roll: %{harm: 0.24, push: 2.0, lift: 2.0},
            rope: %{width: 0.2, harm: 0.22, push: 3.5}
          },
          cooldown: 0.4,
          chain: 1.1
        },
        %Draw{
          seconds: 0.4,
          least_speed: 10.0,
          speed: 28.0,
          least_harm: 0.1,
          harm: 0.3,
          push: 3.0,
          cooldown: 0.5,
          thrown: true,
          # The arm of every throw is ahead at 0.12 of its pose of half a second.
          swing: 0.06
        }
      ],
      poses: %{
        punch: Poses.KnifeStab,
        punch_left: Poses.KnifeStabLeft,
        punch_back: Poses.KnifeStabBack,
        punch_back_left: Poses.KnifeStabBackLeft,
        shoulder: Poses.PassingStab,
        shoulder_left: Poses.PassingStabLeft,
        air_kick: Poses.FallingStab,
        air_kick_left: Poses.FallingStabLeft,
        leg_sweep: Poses.LowStab,
        leg_sweep_left: Poses.LowStabLeft,
        uppercut: Poses.RisingStab,
        uppercut_left: Poses.RisingStabLeft,
        rope_kick: Poses.RopeStab,
        rope_kick_left: Poses.RopeStabLeft,
        draw: Poses.KnifeThrowDraw,
        draw_left: Poses.KnifeThrowDrawLeft,
        release: Poses.KnifeThrow,
        release_left: Poses.KnifeThrowLeft,
        draw_run: Poses.RunningThrowDraw,
        draw_run_left: Poses.RunningThrowDrawLeft,
        release_run: Poses.RunningThrow,
        release_run_left: Poses.RunningThrowLeft,
        draw_air: Poses.FallingThrowDraw,
        draw_air_left: Poses.FallingThrowDrawLeft,
        release_air: Poses.FallingThrow,
        release_air_left: Poses.FallingThrowLeft,
        draw_slide: Poses.SlidingThrowDraw,
        draw_slide_left: Poses.SlidingThrowDrawLeft,
        release_slide: Poses.SlidingThrow,
        release_slide_left: Poses.SlidingThrowLeft,
        draw_roll: Poses.RisingThrowDraw,
        draw_roll_left: Poses.RisingThrowDrawLeft,
        release_roll: Poses.RisingThrow,
        release_roll_left: Poses.RisingThrowLeft,
        draw_rope: Poses.RopeThrowDraw,
        draw_rope_left: Poses.RopeThrowDrawLeft,
        release_rope: Poses.RopeThrow,
        release_rope_left: Poses.RopeThrowLeft,
        crawl_punch: Poses.CrawlingKnifeStab,
        crawl_punch_left: Poses.CrawlingKnifeStabLeft,
        draw_crawl: Poses.CrawlingThrowDraw,
        draw_crawl_left: Poses.CrawlingThrowDrawLeft,
        release_crawl: Poses.CrawlingThrow,
        release_crawl_left: Poses.CrawlingThrowLeft
      }
    }
  end

  # From close by the bow itself is swung like a club, with the arcs of a blade.
  defstyle Archery do
    %{
      abilities: [
        %Punch{
          hand: :main,
          reach: 2.0,
          width: 0.2,
          arc: 90.0,
          kind: :blunt,
          harm: 0.12,
          push: 4.0,
          lift: 1.0,
          moves: %{
            run: %{arc: 130.0, push: 6.0},
            air: %{arc: 60.0, harm: 0.14, push: 3.0, lift: -1.0},
            slide: %{arc: 120.0, aim: :low, harm: 0.1, push: 2.0, lift: 4.0},
            crawl: %{reach: 2.2, arc: 0.0, harm: 0.11, push: 3.0},
            roll: %{reach: 2.2, arc: 0.0, harm: 0.14, push: 5.0},
            rope: %{width: 0.25, arc: 150.0, harm: 0.14, push: 6.0}
          },
          cooldown: 0.5,
          chain: 1.2
        },
        %Draw{
          seconds: 1.0,
          least_speed: 22.0,
          speed: 55.0,
          least_harm: 0.12,
          harm: 0.45,
          push: 4.0,
          cooldown: 0.5
        }
      ],
      poses: %{
        punch: Poses.Slash,
        punch_left: Poses.SlashLeft,
        punch_back: Poses.SlashBack,
        punch_back_left: Poses.SlashBackLeft,
        shoulder: Poses.PassingSlash,
        shoulder_left: Poses.PassingSlashLeft,
        air_kick: Poses.AirSlash,
        air_kick_left: Poses.AirSlashLeft,
        leg_sweep: Poses.LowCut,
        leg_sweep_left: Poses.LowCutLeft,
        uppercut: Poses.QuickStab,
        uppercut_left: Poses.QuickStabLeft,
        rope_kick: Poses.RopeSlash,
        rope_kick_left: Poses.RopeSlashLeft,
        draw: Poses.BowDraw,
        draw_left: Poses.BowDrawLeft,
        release: Poses.BowShot,
        release_left: Poses.BowShotLeft,
        draw_run: Poses.RunningBowDraw,
        draw_run_left: Poses.RunningBowDrawLeft,
        release_run: Poses.RunningBowShot,
        release_run_left: Poses.RunningBowShotLeft,
        draw_air: Poses.FallingBowDraw,
        draw_air_left: Poses.FallingBowDrawLeft,
        release_air: Poses.FallingBowShot,
        release_air_left: Poses.FallingBowShotLeft,
        draw_slide: Poses.SlidingBowDraw,
        draw_slide_left: Poses.SlidingBowDrawLeft,
        release_slide: Poses.SlidingBowShot,
        release_slide_left: Poses.SlidingBowShotLeft,
        draw_roll: Poses.RisingBowDraw,
        draw_roll_left: Poses.RisingBowDrawLeft,
        release_roll: Poses.RisingBowShot,
        release_roll_left: Poses.RisingBowShotLeft,
        draw_rope: Poses.RopeBowDraw,
        draw_rope_left: Poses.RopeBowDrawLeft,
        release_rope: Poses.RopeBowShot,
        release_rope_left: Poses.RopeBowShotLeft,
        crawl_punch: Poses.CrawlingStab,
        crawl_punch_left: Poses.CrawlingStabLeft,
        draw_crawl: Poses.CrawlingBowDraw,
        draw_crawl_left: Poses.CrawlingBowDrawLeft,
        release_crawl: Poses.CrawlingBowShot,
        release_crawl_left: Poses.CrawlingBowShotLeft
      }
    }
  end

  defstyle Crossbow do
    %{
      abilities: [
        %Load{
          seconds: 1.5,
          speed: 75.0,
          harm: 0.6,
          push: 6.0,
          blow: %Punch{
            hand: :main,
            reach: 2.1,
            width: 0.3,
            kind: :blunt,
            harm: 0.15,
            push: 6.0,
            lift: 1.0,
            moves: %{
              run: %{harm: 0.17, push: 9.0},
              air: %{arc: 30.0, harm: 0.18, push: 4.0, lift: -1.0},
              slide: %{arc: 110.0, aim: :low, harm: 0.13, push: 3.0, lift: 5.0},
              crawl: %{harm: 0.14, push: 4.5},
              roll: %{harm: 0.17, push: 3.0, lift: 7.0},
              rope: %{arc: 150.0, harm: 0.17, push: 8.0}
            },
            cooldown: 0.6,
            chain: 1.3
          }
        }
      ],
      poses: %{
        punch: Poses.CrossbowJab,
        punch_left: Poses.CrossbowJabLeft,
        punch_back: Poses.CrossbowChop,
        punch_back_left: Poses.CrossbowChopLeft,
        shoulder: Poses.CrossbowRam,
        shoulder_left: Poses.CrossbowRamLeft,
        air_kick: Poses.FallingCrossbowChop,
        air_kick_left: Poses.FallingCrossbowChopLeft,
        leg_sweep: Poses.SlidingCrossbowSweep,
        leg_sweep_left: Poses.SlidingCrossbowSweepLeft,
        uppercut: Poses.RisingCrossbowSwing,
        uppercut_left: Poses.RisingCrossbowSwingLeft,
        rope_kick: Poses.RopeCrossbowSwing,
        rope_kick_left: Poses.RopeCrossbowSwingLeft,
        load: Poses.CrossbowLoad,
        load_left: Poses.CrossbowLoadLeft,
        aim: Poses.CrossbowAim,
        aim_left: Poses.CrossbowAimLeft,
        aim_air: Poses.FallingCrossbowAim,
        aim_air_left: Poses.FallingCrossbowAimLeft,
        aim_slide: Poses.SlidingCrossbowAim,
        aim_slide_left: Poses.SlidingCrossbowAimLeft,
        aim_roll: Poses.RisingCrossbowAim,
        aim_roll_left: Poses.RisingCrossbowAimLeft,
        aim_rope: Poses.RopeCrossbowAim,
        aim_rope_left: Poses.RopeCrossbowAimLeft,
        release: Poses.CrossbowShot,
        release_left: Poses.CrossbowShotLeft,
        load_run: Poses.RunningCrossbowLoad,
        load_run_left: Poses.RunningCrossbowLoadLeft,
        release_run: Poses.RunningCrossbowShot,
        release_run_left: Poses.RunningCrossbowShotLeft,
        load_air: Poses.FallingCrossbowLoad,
        load_air_left: Poses.FallingCrossbowLoadLeft,
        release_air: Poses.FallingCrossbowShot,
        release_air_left: Poses.FallingCrossbowShotLeft,
        load_slide: Poses.SlidingCrossbowLoad,
        load_slide_left: Poses.SlidingCrossbowLoadLeft,
        release_slide: Poses.SlidingCrossbowShot,
        release_slide_left: Poses.SlidingCrossbowShotLeft,
        load_roll: Poses.RisingCrossbowLoad,
        load_roll_left: Poses.RisingCrossbowLoadLeft,
        release_roll: Poses.RisingCrossbowShot,
        release_roll_left: Poses.RisingCrossbowShotLeft,
        load_rope: Poses.RopeCrossbowLoad,
        load_rope_left: Poses.RopeCrossbowLoadLeft,
        release_rope: Poses.RopeCrossbowShot,
        release_rope_left: Poses.RopeCrossbowShotLeft,
        crawl_punch: Poses.CrawlingCrossbowJab,
        crawl_punch_left: Poses.CrawlingCrossbowJabLeft,
        load_crawl: Poses.CrawlingCrossbowLoad,
        load_crawl_left: Poses.CrawlingCrossbowLoadLeft,
        aim_crawl: Poses.CrawlingCrossbowAim,
        aim_crawl_left: Poses.CrawlingCrossbowAimLeft,
        release_crawl: Poses.CrawlingCrossbowShot,
        release_crawl_left: Poses.CrawlingCrossbowShotLeft
      }
    }
  end

  # Quick thrusts along a thin line. A lunge reaches half a block further, and one that hits nobody leaves its fighter
  # open for half a second.
  defstyle Fencing do
    %{
      abilities: [
        %Punch{
          hand: :main,
          reach: 3.25,
          width: 0.1,
          kind: :pierce,
          harm: 0.18,
          push: 1.5,
          lift: 0.2,
          moves: %{
            run: %{harm: 0.21, push: 3.0, lift: 0.4},
            air: %{harm: 0.2, push: 2.0, lift: -1.0},
            slide: %{aim: :low, harm: 0.16, push: 1.0, lift: 2.0},
            crawl: %{reach: 3.0, harm: 0.16, push: 1.5},
            roll: %{harm: 0.2, push: 2.0},
            rope: %{width: 0.2, harm: 0.21, push: 3.0}
          },
          cooldown: 0.4,
          chain: 1.1
        },
        %Kick{
          hand: :main,
          reach: 3.75,
          width: 0.1,
          kind: :pierce,
          harm: 0.45,
          push: 4.0,
          lift: 0.5,
          moves: %{
            run: %{reach: 4.0, harm: 0.5, push: 6.0, leap: 3.0},
            air: %{reach: 2.2, width: 0.3, aim: :down, harm: 0.55, push: 2.0, lift: 0.0},
            slide: %{reach: 3.25, harm: 0.42, push: 3.0, lift: 5.0},
            crawl: %{harm: 0.42, push: 3.5},
            roll: %{reach: 3.5, harm: 0.48, push: 4.0, lift: 4.0, leap: 3.0},
            rope: %{reach: 4.0, width: 0.25, harm: 0.5, push: 7.0}
          },
          cooldown: 0.8,
          miss: 0.5
        }
      ],
      poses: %{
        punch: Poses.RapierThrust,
        punch_left: Poses.RapierThrustLeft,
        punch_back: Poses.RapierCross,
        punch_back_left: Poses.RapierCrossLeft,
        kick_charge: Poses.LongLungeCharge,
        kick_charge_left: Poses.LongLungeChargeLeft,
        kick: Poses.LongLunge,
        kick_left: Poses.LongLungeLeft,
        shoulder: Poses.RapierPass,
        shoulder_left: Poses.RapierPassLeft,
        flying_kick_charge: Poses.LongLungeCharge,
        flying_kick_charge_left: Poses.LongLungeChargeLeft,
        flying_kick: Poses.RunningLunge,
        flying_kick_left: Poses.RunningLungeLeft,
        air_kick: Poses.FallingThrust,
        air_kick_left: Poses.FallingThrustLeft,
        stomp_charge: Poses.PointDiveCharge,
        stomp_charge_left: Poses.PointDiveChargeLeft,
        stomp: Poses.PointDive,
        stomp_left: Poses.PointDiveLeft,
        leg_sweep: Poses.RapierLowThrust,
        leg_sweep_left: Poses.RapierLowThrustLeft,
        two_foot_kick_charge: Poses.RisingThrustCharge,
        two_foot_kick_charge_left: Poses.RisingThrustChargeLeft,
        two_foot_kick: Poses.RisingThrust,
        two_foot_kick_left: Poses.RisingThrustLeft,
        uppercut: Poses.KneelingThrust,
        uppercut_left: Poses.KneelingThrustLeft,
        rising_kick_charge: Poses.LongLungeCharge,
        rising_kick_charge_left: Poses.LongLungeChargeLeft,
        rising_kick: Poses.RisingLunge,
        rising_kick_left: Poses.RisingLungeLeft,
        rope_kick: Poses.RapierRopeThrust,
        rope_kick_left: Poses.RapierRopeThrustLeft,
        swing_kick_charge: Poses.SwingingLungeCharge,
        swing_kick_charge_left: Poses.SwingingLungeChargeLeft,
        swing_kick: Poses.SwingingLunge,
        swing_kick_left: Poses.SwingingLungeLeft,
        crawl_punch: Poses.CrawlingPoint,
        crawl_punch_left: Poses.CrawlingPointLeft,
        crawl_kick_charge: Poses.CrawlingLongPointCharge,
        crawl_kick_charge_left: Poses.CrawlingLongPointChargeLeft,
        crawl_kick: Poses.CrawlingLongPoint,
        crawl_kick_left: Poses.CrawlingLongPointLeft
      }
    }
  end

  # Wide cuts that take their time. A full charge of the cleave is worth all of the health of a dwarf without armor.
  defstyle Greatsword do
    %{
      abilities: [
        %Punch{
          hand: :main,
          weight: 1.8,
          reach: 3.5,
          width: 0.2,
          arc: 120.0,
          kind: :cut,
          harm: 0.42,
          push: 5.0,
          lift: 1.0,
          moves: %{
            run: %{arc: 160.0, harm: 0.44, push: 6.5},
            air: %{arc: 60.0, harm: 0.46, push: 4.0, lift: -1.5},
            slide: %{arc: 150.0, aim: :low, harm: 0.36, push: 3.0, lift: 5.0},
            crawl: %{reach: 3.0, arc: 100.0, harm: 0.34, push: 3.0, lift: 0.0},
            roll: %{reach: 3.25, width: 0.15, arc: 0.0, kind: :pierce, harm: 0.38, push: 3.0},
            rope: %{width: 0.3, arc: 170.0, harm: 0.44, push: 7.0}
          },
          cooldown: 1.0,
          chain: 1.8
        },
        %Kick{
          hand: :main,
          weight: 1.4,
          reach: 3.5,
          width: 0.25,
          arc: 30.0,
          kind: :cut,
          harm: 1.0,
          push: 7.0,
          lift: 1.5,
          moves: %{
            run: %{reach: 3.75, push: 9.0, leap: 5.0},
            air: %{
              reach: 2.6,
              width: 0.4,
              arc: 0.0,
              aim: :down,
              kind: :pierce,
              push: 3.0,
              lift: 0.0
            },
            slide: %{arc: 90.0, harm: 0.85, push: 5.0, lift: 7.0},
            crawl: %{width: 0.15, arc: 0.0, kind: :pierce, harm: 0.8, push: 5.0},
            roll: %{arc: 80.0, harm: 0.9, push: 4.0, lift: 8.0},
            rope: %{width: 0.35, arc: 360.0, harm: 0.9, push: 10.0}
          },
          charge: 1.0,
          cooldown: 1.3
        }
      ],
      poses: %{
        punch: Poses.GreatSlash,
        punch_left: Poses.GreatSlashLeft,
        punch_back: Poses.GreatSlashBack,
        punch_back_left: Poses.GreatSlashBackLeft,
        kick_charge: Poses.CleaveCharge,
        kick_charge_left: Poses.CleaveChargeLeft,
        kick: Poses.OverheadCleave,
        kick_left: Poses.OverheadCleaveLeft,
        shoulder: Poses.GreatPassingSlash,
        shoulder_left: Poses.GreatPassingSlashLeft,
        flying_kick_charge: Poses.CleaveCharge,
        flying_kick_charge_left: Poses.CleaveChargeLeft,
        flying_kick: Poses.LeapingCleave,
        flying_kick_left: Poses.LeapingCleaveLeft,
        air_kick: Poses.FallingGreatSlash,
        air_kick_left: Poses.FallingGreatSlashLeft,
        stomp_charge: Poses.GreatPlungeCharge,
        stomp_charge_left: Poses.GreatPlungeChargeLeft,
        stomp: Poses.GreatPlunge,
        stomp_left: Poses.GreatPlungeLeft,
        leg_sweep: Poses.GreatLowSweep,
        leg_sweep_left: Poses.GreatLowSweepLeft,
        two_foot_kick_charge: Poses.GreatRiseSlideCharge,
        two_foot_kick_charge_left: Poses.GreatRiseSlideChargeLeft,
        two_foot_kick: Poses.SlidingGreatRise,
        two_foot_kick_left: Poses.SlidingGreatRiseLeft,
        uppercut: Poses.GreatShortStab,
        uppercut_left: Poses.GreatShortStabLeft,
        rising_kick_charge: Poses.GreatRiseCharge,
        rising_kick_charge_left: Poses.GreatRiseChargeLeft,
        rising_kick: Poses.GreatRise,
        rising_kick_left: Poses.GreatRiseLeft,
        rope_kick: Poses.RopeGreatSlash,
        rope_kick_left: Poses.RopeGreatSlashLeft,
        swing_kick_charge: Poses.RoundCutCharge,
        swing_kick_charge_left: Poses.RoundCutChargeLeft,
        swing_kick: Poses.RoundCut,
        swing_kick_left: Poses.RoundCutLeft,
        crawl_punch: Poses.CrawlingGreatSlash,
        crawl_punch_left: Poses.CrawlingGreatSlashLeft,
        crawl_kick_charge: Poses.CrawlingGreatStabCharge,
        crawl_kick_charge_left: Poses.CrawlingGreatStabChargeLeft,
        crawl_kick: Poses.CrawlingGreatStab,
        crawl_kick_left: Poses.CrawlingGreatStabLeft
      }
    }
  end

  # Short steep chops. A full charge keeps a shield down for twice as long as any other weapon does.
  defstyle Axe do
    %{
      abilities: [
        %Punch{
          hand: :main,
          weight: 1.15,
          reach: 2.5,
          width: 0.15,
          arc: 40.0,
          kind: :cut,
          harm: 0.32,
          push: 3.0,
          lift: -0.5,
          moves: %{
            run: %{arc: 100.0, harm: 0.35, push: 4.5, lift: 0.5},
            air: %{harm: 0.36, push: 2.0, lift: -2.5},
            slide: %{arc: 90.0, aim: :low, harm: 0.27, push: 2.0, lift: 3.5},
            crawl: %{reach: 2.25, arc: 80.0, harm: 0.26, push: 2.0, lift: 0.0},
            roll: %{harm: 0.33, push: 2.0, lift: 4.5},
            rope: %{width: 0.3, arc: 60.0, harm: 0.35, push: 4.0}
          },
          cooldown: 0.75,
          chain: 1.45
        },
        %Kick{
          hand: :main,
          weight: 1.1,
          reach: 2.5,
          width: 0.2,
          arc: 20.0,
          kind: :cut,
          harm: 0.6,
          push: 6.0,
          lift: 1.0,
          opens: 2.0,
          moves: %{
            run: %{reach: 2.75, harm: 0.66, push: 8.0, leap: 5.0},
            air: %{reach: 1.9, width: 0.35, arc: 0.0, aim: :down, harm: 0.7, push: 3.0, lift: 0.0},
            slide: %{harm: 0.54, push: 3.0, lift: 7.5},
            crawl: %{reach: 2.4, harm: 0.5, push: 4.0, lift: 0.0},
            roll: %{harm: 0.62, push: 6.5, leap: 3.0},
            rope: %{reach: 2.75, width: 0.35, arc: 200.0, harm: 0.66, push: 9.0}
          },
          charge: 0.8,
          cooldown: 1.0
        }
      ],
      poses: %{
        punch: Poses.AxeChop,
        punch_left: Poses.AxeChopLeft,
        punch_back: Poses.AxeChopBack,
        punch_back_left: Poses.AxeChopBackLeft,
        kick_charge: Poses.BigChopCharge,
        kick_charge_left: Poses.BigChopChargeLeft,
        kick: Poses.BigChop,
        kick_left: Poses.BigChopLeft,
        shoulder: Poses.AxePassingChop,
        shoulder_left: Poses.AxePassingChopLeft,
        flying_kick_charge: Poses.BigChopCharge,
        flying_kick_charge_left: Poses.BigChopChargeLeft,
        flying_kick: Poses.LeapingChop,
        flying_kick_left: Poses.LeapingChopLeft,
        air_kick: Poses.SteepChop,
        air_kick_left: Poses.SteepChopLeft,
        stomp_charge: Poses.DropChopCharge,
        stomp_charge_left: Poses.DropChopChargeLeft,
        stomp: Poses.DropChop,
        stomp_left: Poses.DropChopLeft,
        leg_sweep: Poses.LowChop,
        leg_sweep_left: Poses.LowChopLeft,
        two_foot_kick_charge: Poses.AxeHookCharge,
        two_foot_kick_charge_left: Poses.AxeHookChargeLeft,
        two_foot_kick: Poses.AxeHook,
        two_foot_kick_left: Poses.AxeHookLeft,
        uppercut: Poses.AxeUpChop,
        uppercut_left: Poses.AxeUpChopLeft,
        rising_kick_charge: Poses.AxeRiseCharge,
        rising_kick_charge_left: Poses.AxeRiseChargeLeft,
        rising_kick: Poses.AxeRise,
        rising_kick_left: Poses.AxeRiseLeft,
        rope_kick: Poses.RopeChop,
        rope_kick_left: Poses.RopeChopLeft,
        swing_kick_charge: Poses.RoundChopCharge,
        swing_kick_charge_left: Poses.RoundChopChargeLeft,
        swing_kick: Poses.RoundChop,
        swing_kick_left: Poses.RoundChopLeft,
        crawl_punch: Poses.FlatChop,
        crawl_punch_left: Poses.FlatChopLeft,
        crawl_kick_charge: Poses.ElbowChopCharge,
        crawl_kick_charge_left: Poses.ElbowChopChargeLeft,
        crawl_kick: Poses.ElbowChop,
        crawl_kick_left: Poses.ElbowChopLeft
      }
    }
  end

  # Wide chops, and a spin that hits everybody around. A full charge of it is worth all of the health of a dwarf without armor.
  defstyle TwinAxe do
    %{
      abilities: [
        %Punch{
          hand: :main,
          weight: 1.8,
          reach: 3.0,
          width: 0.2,
          arc: 110.0,
          kind: :cut,
          harm: 0.42,
          push: 5.5,
          lift: 0.5,
          moves: %{
            run: %{arc: 150.0, harm: 0.44, push: 7.0},
            air: %{arc: 30.0, harm: 0.48, push: 4.0, lift: -2.5},
            slide: %{arc: 130.0, aim: :low, harm: 0.36, push: 3.0, lift: 5.0},
            crawl: %{reach: 2.75, arc: 100.0, harm: 0.34, push: 3.0, lift: 0.0},
            roll: %{arc: 20.0, harm: 0.4, push: 3.0, lift: -0.5},
            rope: %{width: 0.3, arc: 160.0, harm: 0.44, push: 7.0}
          },
          cooldown: 1.0,
          chain: 1.8
        },
        %Kick{
          hand: :main,
          weight: 1.5,
          reach: 2.75,
          width: 0.45,
          arc: 360.0,
          aim: :level,
          kind: :cut,
          harm: 1.0,
          push: 8.0,
          lift: 2.0,
          moves: %{
            run: %{push: 10.0, leap: 5.0},
            air: %{reach: 2.3, width: 0.4, arc: 0.0, aim: :down, push: 4.0, lift: 0.0},
            slide: %{
              reach: 3.0,
              width: 0.25,
              arc: 60.0,
              aim: :look,
              harm: 0.85,
              push: 5.0,
              lift: 8.0
            },
            crawl: %{
              reach: 3.0,
              width: 0.2,
              arc: 160.0,
              aim: :look,
              harm: 0.75,
              push: 5.0,
              lift: 0.0
            },
            roll: %{
              reach: 3.0,
              width: 0.25,
              arc: 50.0,
              aim: :look,
              harm: 0.9,
              push: 5.0,
              lift: 8.5
            },
            rope: %{reach: 3.0, width: 0.35, aim: :look, harm: 0.9, push: 11.0}
          },
          charge: 1.0,
          cooldown: 1.4
        }
      ],
      poses: %{
        punch: Poses.TwinChop,
        punch_left: Poses.TwinChopLeft,
        punch_back: Poses.TwinChopBack,
        punch_back_left: Poses.TwinChopBackLeft,
        kick_charge: Poses.SpinCharge,
        kick_charge_left: Poses.SpinChargeLeft,
        kick: Poses.TwinSpin,
        kick_left: Poses.TwinSpinLeft,
        shoulder: Poses.TwinPassingChop,
        shoulder_left: Poses.TwinPassingChopLeft,
        flying_kick_charge: Poses.SpinCharge,
        flying_kick_charge_left: Poses.SpinChargeLeft,
        flying_kick: Poses.LeapSpin,
        flying_kick_left: Poses.LeapSpinLeft,
        air_kick: Poses.FallingTwinChop,
        air_kick_left: Poses.FallingTwinChopLeft,
        stomp_charge: Poses.TwinDropCharge,
        stomp_charge_left: Poses.TwinDropChargeLeft,
        stomp: Poses.TwinDrop,
        stomp_left: Poses.TwinDropLeft,
        leg_sweep: Poses.LowTwinChop,
        leg_sweep_left: Poses.LowTwinChopLeft,
        two_foot_kick_charge: Poses.TwinRiseSlideCharge,
        two_foot_kick_charge_left: Poses.TwinRiseSlideChargeLeft,
        two_foot_kick: Poses.SlidingTwinRise,
        two_foot_kick_left: Poses.SlidingTwinRiseLeft,
        uppercut: Poses.ShortTwinChop,
        uppercut_left: Poses.ShortTwinChopLeft,
        rising_kick_charge: Poses.TwinRiseCharge,
        rising_kick_charge_left: Poses.TwinRiseChargeLeft,
        rising_kick: Poses.TwinRise,
        rising_kick_left: Poses.TwinRiseLeft,
        rope_kick: Poses.RopeTwinChop,
        rope_kick_left: Poses.RopeTwinChopLeft,
        swing_kick_charge: Poses.RopeSpinCharge,
        swing_kick_charge_left: Poses.RopeSpinChargeLeft,
        swing_kick: Poses.RopeSpin,
        swing_kick_left: Poses.RopeSpinLeft,
        crawl_punch: Poses.FlatTwinChop,
        crawl_punch_left: Poses.FlatTwinChopLeft,
        crawl_kick_charge: Poses.LongTwinChopCharge,
        crawl_kick_charge_left: Poses.LongTwinChopChargeLeft,
        crawl_kick: Poses.LongTwinChop,
        crawl_kick_left: Poses.LongTwinChopLeft
      }
    }
  end

  # Plain knocks and blows, without a rule of their own.
  defstyle Club do
    %{
      abilities: [
        %Punch{
          hand: :main,
          weight: 1.1,
          reach: 2.25,
          width: 0.2,
          arc: 70.0,
          harm: 0.22,
          push: 4.5,
          lift: 0.5,
          moves: %{
            run: %{arc: 90.0, harm: 0.24, push: 6.0, lift: 1.5},
            air: %{arc: 40.0, harm: 0.25, push: 3.5, lift: -1.5},
            slide: %{arc: 80.0, aim: :low, harm: 0.19, push: 2.5, lift: 4.0},
            crawl: %{reach: 2.1, arc: 50.0, harm: 0.18, push: 3.0, lift: 0.0},
            roll: %{aim: :low, harm: 0.22, push: 3.0, lift: 2.5},
            rope: %{width: 0.3, arc: 110.0, harm: 0.24, push: 6.0}
          },
          cooldown: 0.6,
          chain: 1.2
        },
        %Kick{
          hand: :main,
          reach: 2.25,
          width: 0.25,
          arc: 20.0,
          harm: 0.45,
          push: 8.0,
          lift: 2.0,
          moves: %{
            run: %{reach: 2.5, harm: 0.49, push: 10.0, leap: 5.0},
            air: %{reach: 1.8, width: 0.4, arc: 0.0, aim: :down, harm: 0.52, push: 4.0, lift: 0.0},
            slide: %{harm: 0.42, push: 4.0, lift: 8.0},
            crawl: %{arc: 60.0, harm: 0.38, push: 4.0, lift: 5.0},
            roll: %{harm: 0.46, push: 5.0, lift: 8.5},
            rope: %{reach: 2.5, width: 0.35, arc: 360.0, harm: 0.49, push: 12.0}
          },
          charge: 0.8,
          cooldown: 0.9
        }
      ],
      poses: %{
        punch: Poses.ClubKnock,
        punch_left: Poses.ClubKnockLeft,
        punch_back: Poses.ClubKnockBack,
        punch_back_left: Poses.ClubKnockBackLeft,
        kick_charge: Poses.BigBlowCharge,
        kick_charge_left: Poses.BigBlowChargeLeft,
        kick: Poses.BigBlow,
        kick_left: Poses.BigBlowLeft,
        shoulder: Poses.PassingKnock,
        shoulder_left: Poses.PassingKnockLeft,
        flying_kick_charge: Poses.BigBlowCharge,
        flying_kick_charge_left: Poses.BigBlowChargeLeft,
        flying_kick: Poses.LeapingBlow,
        flying_kick_left: Poses.LeapingBlowLeft,
        air_kick: Poses.FallingKnock,
        air_kick_left: Poses.FallingKnockLeft,
        stomp_charge: Poses.DropBlowCharge,
        stomp_charge_left: Poses.DropBlowChargeLeft,
        stomp: Poses.DropBlow,
        stomp_left: Poses.DropBlowLeft,
        leg_sweep: Poses.ShinKnock,
        leg_sweep_left: Poses.ShinKnockLeft,
        two_foot_kick_charge: Poses.UpwardKnockCharge,
        two_foot_kick_charge_left: Poses.UpwardKnockChargeLeft,
        two_foot_kick: Poses.UpwardKnock,
        two_foot_kick_left: Poses.UpwardKnockLeft,
        uppercut: Poses.KneeKnock,
        uppercut_left: Poses.KneeKnockLeft,
        rising_kick_charge: Poses.RisingBlowCharge,
        rising_kick_charge_left: Poses.RisingBlowChargeLeft,
        rising_kick: Poses.RisingBlow,
        rising_kick_left: Poses.RisingBlowLeft,
        rope_kick: Poses.RopeKnock,
        rope_kick_left: Poses.RopeKnockLeft,
        swing_kick_charge: Poses.RoundBlowCharge,
        swing_kick_charge_left: Poses.RoundBlowChargeLeft,
        swing_kick: Poses.RoundBlow,
        swing_kick_left: Poses.RoundBlowLeft,
        crawl_punch: Poses.ShortKnock,
        crawl_punch_left: Poses.ShortKnockLeft,
        crawl_kick_charge: Poses.GroundKnockCharge,
        crawl_kick_charge_left: Poses.GroundKnockChargeLeft,
        crawl_kick: Poses.GroundKnock,
        crawl_kick_left: Poses.GroundKnockLeft
      }
    }
  end

  # Quick sweeps with either end, and a spin that pushes everybody around away. It harms little.
  defstyle Staff do
    %{
      abilities: [
        %Punch{
          hand: :main,
          weight: 1.25,
          reach: 3.5,
          width: 0.2,
          arc: 110.0,
          harm: 0.22,
          push: 6.0,
          lift: 0.5,
          moves: %{
            run: %{arc: 150.0, harm: 0.24, push: 8.0, lift: 1.0},
            air: %{arc: 30.0, harm: 0.25, push: 4.0, lift: -1.5},
            slide: %{arc: 140.0, aim: :low, harm: 0.19, push: 3.0, lift: 5.0},
            crawl: %{reach: 3.25, width: 0.15, arc: 0.0, harm: 0.18, push: 4.0, lift: 0.0},
            roll: %{width: 0.15, arc: 0.0, harm: 0.2, push: 7.0},
            rope: %{width: 0.3, arc: 160.0, harm: 0.24, push: 8.0}
          },
          cooldown: 0.5,
          chain: 1.2
        },
        %Kick{
          hand: :main,
          weight: 1.2,
          reach: 3.5,
          width: 0.4,
          arc: 360.0,
          aim: :level,
          harm: 0.45,
          push: 11.0,
          lift: 2.0,
          moves: %{
            run: %{
              reach: 2.75,
              width: 0.45,
              arc: 0.0,
              aim: :look,
              harm: 0.49,
              push: 13.0,
              lift: 2.5,
              leap: 7.0
            },
            air: %{reach: 2.6, width: 0.4, arc: 0.0, aim: :down, harm: 0.52, push: 5.0, lift: 0.0},
            slide: %{width: 0.25, arc: 60.0, aim: :look, harm: 0.42, push: 5.0, lift: 8.0},
            crawl: %{
              reach: 3.75,
              width: 0.2,
              arc: 0.0,
              aim: :look,
              harm: 0.38,
              push: 8.0,
              lift: 1.0
            },
            roll: %{width: 0.25, arc: 50.0, aim: :look, harm: 0.46, push: 6.0, lift: 8.0},
            rope: %{width: 0.35, aim: :look, harm: 0.49, push: 13.0}
          },
          charge: 0.8,
          cooldown: 0.9
        }
      ],
      poses: %{
        punch: Poses.StaffSweep,
        punch_left: Poses.StaffSweepLeft,
        punch_back: Poses.StaffSweepBack,
        punch_back_left: Poses.StaffSweepBackLeft,
        kick_charge: Poses.StaffSpinCharge,
        kick_charge_left: Poses.StaffSpinChargeLeft,
        kick: Poses.StaffSpin,
        kick_left: Poses.StaffSpinLeft,
        shoulder: Poses.StaffPassingSweep,
        shoulder_left: Poses.StaffPassingSweepLeft,
        flying_kick_charge: Poses.VaultCharge,
        flying_kick_charge_left: Poses.VaultChargeLeft,
        flying_kick: Poses.StaffVault,
        flying_kick_left: Poses.StaffVaultLeft,
        air_kick: Poses.FallingStaffStrike,
        air_kick_left: Poses.FallingStaffStrikeLeft,
        stomp_charge: Poses.StaffSlamCharge,
        stomp_charge_left: Poses.StaffSlamChargeLeft,
        stomp: Poses.StaffSlam,
        stomp_left: Poses.StaffSlamLeft,
        leg_sweep: Poses.LowStaffSweep,
        leg_sweep_left: Poses.LowStaffSweepLeft,
        two_foot_kick_charge: Poses.StaffFlickCharge,
        two_foot_kick_charge_left: Poses.StaffFlickChargeLeft,
        two_foot_kick: Poses.StaffFlick,
        two_foot_kick_left: Poses.StaffFlickLeft,
        uppercut: Poses.StaffPoke,
        uppercut_left: Poses.StaffPokeLeft,
        rising_kick_charge: Poses.StaffRiseCharge,
        rising_kick_charge_left: Poses.StaffRiseChargeLeft,
        rising_kick: Poses.StaffRise,
        rising_kick_left: Poses.StaffRiseLeft,
        rope_kick: Poses.RopeStaffSweep,
        rope_kick_left: Poses.RopeStaffSweepLeft,
        swing_kick_charge: Poses.RopeStaffSpinCharge,
        swing_kick_charge_left: Poses.RopeStaffSpinChargeLeft,
        swing_kick: Poses.RopeStaffSpin,
        swing_kick_left: Poses.RopeStaffSpinLeft,
        crawl_punch: Poses.LowStaffPoke,
        crawl_punch_left: Poses.LowStaffPokeLeft,
        crawl_kick_charge: Poses.LongStaffPokeCharge,
        crawl_kick_charge_left: Poses.LongStaffPokeChargeLeft,
        crawl_kick: Poses.LongStaffPoke,
        crawl_kick_left: Poses.LongStaffPokeLeft
      }
    }
  end
end
