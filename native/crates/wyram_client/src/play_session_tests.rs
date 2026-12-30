use super::*;
use crate::outbound::Outbound;
use serde_json::{Value, json};

/// A client without a window, and everything that it sends.
fn play(run: impl FnOnce(&mut Game)) -> Vec<Value> {
    let (outbound, worker) = Outbound::start(Vec::<u8>::new(), |_| panic!("write failed"));
    let mut game = Game::new();
    game.outbound = Some(outbound);
    run(&mut game);
    drop(game);
    let bytes = worker.join().unwrap().unwrap();
    let mut bytes = &bytes[..];
    let mut packets = Vec::new();
    while let Some((length, rest)) = bytes.split_first_chunk::<4>() {
        let (packet, rest) = rest.split_at(u32::from_be_bytes(*length) as usize);
        packets.push(serde_json::from_slice(packet).unwrap());
        bytes = rest;
    }
    packets
}

fn ask(game: &mut Game, request: u64, mut command: Value) {
    command["type"] = "play".into();
    command["request"] = request.into();
    command["pictures"] = "unused".into();
    let packet = crate::decode_packet(&serde_json::to_vec(&command).unwrap()).unwrap();
    game.apply_server_packet(packet);
}

/// The outcome and the reason of each report on a request.
fn outcomes(packets: &[Value], request: u64) -> Vec<(String, String)> {
    let text = |value: &Value| value.as_str().unwrap_or_default().to_owned();
    let mine = |packet: &&Value| packet["type"] == "play" && packet["request"] == request;
    let reports = packets.iter().filter(mine);
    reports
        .map(|report| (text(&report["outcome"]), text(&report["reason"])))
        .collect()
}

fn outcome(outcome: &str, reason: &str) -> (String, String) {
    (outcome.into(), reason.into())
}

/// Moves the clock of the session on.
fn pass(game: &mut Game, milliseconds: u64) {
    game.play.clock -= std::time::Duration::from_millis(milliseconds);
}

#[test]
fn a_script_plays_through_the_same_input_as_the_keys_and_lets_go_at_its_end() {
    let packets = play(|game| {
        ask(game, 1, json!({"command": "take"}));
        let steps = json!([{"look": [1.0, 0.25]}, {"press": "KeyW"}, {"press": "Space"},
            {"release": "Space"}, {"wait": 200}, {"turn": [0.5, 0.0]}, {"wait": 100}]);
        ask(
            game,
            2,
            json!({"command": "start", "turn": 1, "steps": steps}),
        );
        game.step();
        let intent = game.last_intent.unwrap();
        // A tap that is over before the packet still counts.
        assert_eq!((intent.jump_request, intent.jump), (1, false));
        assert_eq!((intent.forward, intent.yaw, intent.pitch), (1.0, 1.0, 0.25));
        pass(game, 250);
        game.step();
        let intent = game.last_intent.unwrap();
        assert_eq!((intent.forward, intent.yaw), (1.0, 1.5));
        pass(game, 100);
        game.step();
        assert_eq!(game.last_intent.unwrap().forward, 0.0);
        assert!(game.play.held());
    });
    assert_eq!(outcomes(&packets, 1), [outcome("taken", "")]);
    let done = [outcome("started", ""), outcome("finished", "")];
    assert_eq!(outcomes(&packets, 2), done);
}

#[test]
fn a_person_takes_over_in_the_middle_of_a_press() {
    let packets = play(|game| {
        ask(game, 1, json!({"command": "take"}));
        let steps =
            json!([{"press": "KeyW"}, {"press": "KeyZ"}, {"wait": 500}, {"press": "Space"}]);
        ask(
            game,
            2,
            json!({"command": "start", "turn": 1, "steps": steps}),
        );
        game.step();
        assert_eq!(game.last_intent.unwrap().forward, 1.0);
        game.touched();
        // Everything is let go in the same event, before the key of the person counts.
        let intent = game.last_intent.unwrap();
        assert!(intent.forward == 0.0 && !intent.gadgets.0[0].held && intent.cancel_actions);
        game.press_key(KeyCode::KeyS, false);
        ask(
            game,
            3,
            json!({"command": "start", "turn": 1, "steps": [{"press": "Space"}]}),
        );
        ask(game, 4, json!({"command": "take"}));
        pass(game, 1_000);
        game.step();
        let intent = game.last_intent.unwrap();
        assert_eq!((intent.forward, intent.jump_request), (-1.0, 0));
    });
    let cut = [
        outcome("started", ""),
        outcome("interrupted", "person_plays"),
    ];
    assert_eq!(outcomes(&packets, 2), cut);
    assert_eq!(outcomes(&packets, 3), [outcome("refused", "old_turn")]);
    assert_eq!(outcomes(&packets, 4), [outcome("refused", "person_plays")]);
}

#[test]
fn a_script_with_a_mistake_does_nothing() {
    let packets = play(|game| {
        ask(game, 1, json!({"command": "take"}));
        let steps = json!([{"press": "KeyW"}, {"press": "KeyÜ"}]);
        ask(
            game,
            2,
            json!({"command": "start", "turn": 1, "steps": steps}),
        );
        game.step();
        assert!(game.pressed.is_empty());
    });
    assert_eq!(
        outcomes(&packets, 2),
        [outcome("refused", "unknown key KeyÜ")]
    );
}

#[test]
fn a_picture_that_no_frame_shows_does_not_hold_the_script_up_for_ever() {
    let packets = play(|game| {
        ask(game, 1, json!({"command": "take"}));
        let steps = json!(["picture", {"press": "Space"}]);
        ask(
            game,
            2,
            json!({"command": "start", "turn": 1, "steps": steps}),
        );
        game.step();
        assert!(game.play.wants_picture() && game.pressed.is_empty());
        pass(game, PATIENCE + 1);
        game.step();
        assert_eq!(game.presses.jump, 1);
    });
    let failed = outcome("picture_failed", "no frame was shown");
    assert_eq!(
        outcomes(&packets, 2)[1..],
        [failed, outcome("finished", "")]
    );
}

#[test]
fn a_request_with_missing_or_unknown_parts_is_refused() {
    let packets = play(|game| {
        ask(game, 1, json!({"command": "take"}));
        ask(game, 2, json!({"command": "leave"}));
        ask(
            game,
            3,
            json!({"command": "start", "turn": 1, "steps": [{"dance": 1}]}),
        );
        assert!(game.play.held());
        ask(game, 4, json!({"command": "leave", "turn": 1}));
        assert!(!game.play.held());
    });
    for (request, part) in [(2, "turn"), (3, "dance")] {
        let answers = outcomes(&packets, request);
        assert_eq!(answers.len(), 1);
        assert_eq!(answers[0].0, "refused");
        assert!(answers[0].1.starts_with("invalid_request") && answers[0].1.contains(part));
    }
    assert_eq!(outcomes(&packets, 4), [outcome("left", "")]);
}

/// Makes the right button seem to be down for this much longer.
fn hold(game: &mut Game, milliseconds: u64) {
    let since = game.buttons.right.as_mut().unwrap();
    *since -= std::time::Duration::from_millis(milliseconds);
    game.update_input(true);
}

/// A game in front of a block, with something to place in the hand.
fn before_a_block(game: &mut Game) {
    use base64::Engine;
    let mut bytes = vec![0; wyram_core::BYTE_COUNT];
    bytes[((3 * 16 + 4) * 16 + 8) * 2] = 1;
    let bytes = base64::engine::general_purpose::STANDARD.encode(bytes);
    game.world.receive_chunk([0, 0, 0], 1, &bytes);
    game.hud.hotbar.slots[0] = Some(
        crate::hotbar::Item {
            places: Some(1),
            ..Default::default()
        }
        .into(),
    );
    game.position = glam::Vec3::new(8.5, 3.5, 8.5);
    (game.yaw, game.pitch) = (0., 0.);
}

/// The cells of the edits that were sent, and the slots that they placed from.
fn edits(packets: &[Value]) -> Vec<(i64, Option<i64>)> {
    let edits = packets.iter().filter(|packet| packet["type"] == "edit");
    edits
        .map(|p| (p["z"].as_i64().unwrap(), p["slot"].as_i64()))
        .collect()
}

#[test]
fn the_left_button_punches_once_and_breaks_the_block_ahead() {
    let packets = play(|game| {
        before_a_block(game);
        game.release_input();
        game.press_button(MouseButton::Left);
        // The other events of a press that lasts change nothing.
        game.press_button(MouseButton::Left);
        game.update_input(false);
        let intent = game.last_intent.unwrap();
        assert!(intent.punching && !intent.cancel_actions);
        assert_eq!((intent.punch_request, intent.kick_request), (1, 0));
        game.release_button(MouseButton::Left);
        game.update_input(false);
        assert!(!game.last_intent.unwrap().punching);
    });
    assert_eq!(edits(&packets), [(4, None)]);
}

#[test]
fn whoever_stands_before_a_block_is_struck_instead_of_it() {
    for (z, breaks) in [(6.5, false), (2.5, true)] {
        let packets = play(|game| {
            before_a_block(game);
            let other = json!({"id": "other", "x": 8.5, "y": 4.0, "z": z, "feet": [8.5, 2.5, z],
                "velocity": [0, 0, 0], "radius": 0.3, "height": 1.8, "eye_height": 1.6,
                "yaw": 0.0, "pitch": 0.0, "sequence": 1, "epoch": 0, "unavailable": false});
            game.characters
                .receive(vec![serde_json::from_value(other).unwrap()]);
            game.press_button(MouseButton::Left);
            assert_eq!(game.presses.punch, 1);
            // Placing goes on as before.
            game.press_button(MouseButton::Right);
            game.release_button(MouseButton::Right);
        });
        let placed = (5, Some(0));
        let broken = if breaks {
            vec![(4, None), placed]
        } else {
            vec![placed]
        };
        assert_eq!(edits(&packets), broken);
    }
}

#[test]
fn the_right_button_places_on_a_tap_and_kicks_when_held() {
    let packets = play(|game| {
        before_a_block(game);
        game.press_button(MouseButton::Right);
        game.update_input(false);
        assert_eq!(game.presses.kick, 0);
        game.release_button(MouseButton::Right);
        game.update_input(false);
        assert!(!game.last_intent.unwrap().kicking && game.presses.kick == 0);

        game.press_button(MouseButton::Right);
        hold(game, 250);
        assert!(game.last_intent.unwrap().kicking);
        hold(game, 250);
        assert_eq!(game.last_intent.unwrap().kick_request, 1);
        game.release_button(MouseButton::Right);
        game.update_input(false);
        let intent = game.last_intent.unwrap();
        assert_eq!((intent.kick_request, intent.kicking), (1, false));

        // A menu forgets the button, so letting go of it later does nothing.
        game.press_button(MouseButton::Right);
        game.release_input();
        game.release_button(MouseButton::Right);
        // In a menu the buttons belong to it.
        game.press_key(KeyCode::Escape, false);
        game.press_button(MouseButton::Left);
        assert_eq!(game.presses.punch, 0);
    });
    assert_eq!(edits(&packets), [(5, Some(0))]);
}

#[test]
fn a_script_holds_and_lets_go_of_the_buttons() {
    play(|game| {
        ask(game, 1, json!({"command": "take"}));
        let steps = json!([{"press": "MouseLeft"}, {"wait": 100}, {"release": "MouseLeft"},
            {"press": "MouseRight"}, {"wait": 500}, {"release": "MouseRight"}, {"wait": 100}]);
        ask(
            game,
            2,
            json!({"command": "start", "turn": 1, "steps": steps}),
        );
        game.step();
        assert!(game.last_intent.unwrap().punching);
        pass(game, 150);
        game.step();
        assert!(!game.last_intent.unwrap().punching);
        hold(game, 400);
        assert!(game.last_intent.unwrap().kicking);
        pass(game, 500);
        game.step();
        let intent = game.last_intent.unwrap();
        assert_eq!((intent.punch_request, intent.kick_request), (1, 1));
        assert!(!intent.kicking);
    });
}
