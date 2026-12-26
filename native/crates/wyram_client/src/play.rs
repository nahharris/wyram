//! Who holds the controls in a development session: a person, or an agent that plays by script.
//!
//! An agent gets a numbered turn. A person who touches the controls ends that turn at once, together
//! with the script that runs in it. A request names its turn, so one that was sent before the takeover
//! and arrives after it does nothing.
use std::collections::VecDeque;

/// How long a person has to leave the controls alone before an agent can take them, in milliseconds.
pub const QUIET: u64 = 3_000;
/// The longest script, in milliseconds. An agent that is gone holds a key no longer than this.
pub const LONGEST: u64 = 30_000;
/// The most actions of one script.
pub const MOST: usize = 512;

#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum Refusal {
    /// A person used the controls a moment ago.
    PersonPlays,
    /// The turn is over, or never was.
    OldTurn,
    /// A script still runs.
    Busy,
    /// Too many actions, too long, or not in order of time.
    BadScript,
}

struct Script<A> {
    id: u64,
    start: u64,
    /// What to do, and when, counted from the start.
    actions: VecDeque<(u64, A)>,
    end: u64,
}

/// All times are milliseconds of one clock that never goes back.
pub struct Control<A> {
    turn: u64,
    held: bool,
    /// When a person last touched the controls.
    touched: Option<u64>,
    script: Option<Script<A>>,
}

impl<A> Default for Control<A> {
    fn default() -> Self {
        Self {
            turn: 0,
            held: false,
            touched: None,
            script: None,
        }
    }
}

impl<A> Control<A> {
    /// Whether an agent holds the controls.
    pub fn held(&self) -> bool {
        self.held
    }

    /// Gives the controls to an agent and returns the number of its turn.
    pub fn take(&mut self, now: u64) -> Result<u64, Refusal> {
        if self.script.is_some() {
            return Err(Refusal::Busy);
        }
        if self
            .touched
            .is_some_and(|then| now.saturating_sub(then) < QUIET)
        {
            return Err(Refusal::PersonPlays);
        }
        self.turn += 1;
        self.held = true;
        Ok(self.turn)
    }

    /// Runs a script in a turn. `end` is when it is over, which can be after its last action.
    pub fn start(
        &mut self,
        turn: u64,
        id: u64,
        now: u64,
        actions: VecDeque<(u64, A)>,
        end: u64,
    ) -> Result<(), Refusal> {
        if !self.held || turn != self.turn {
            return Err(Refusal::OldTurn);
        }
        if self.script.is_some() {
            return Err(Refusal::Busy);
        }
        let mut last = 0;
        for (at, _) in &actions {
            if *at < last {
                return Err(Refusal::BadScript);
            }
            last = *at;
        }
        if actions.len() > MOST || last > end || end > LONGEST {
            return Err(Refusal::BadScript);
        }
        self.script = Some(Script {
            id,
            start: now,
            actions,
            end,
        });
        Ok(())
    }

    /// The next action that is due. Ask again until there is none.
    pub fn next(&mut self, now: u64) -> Option<A> {
        let script = self.script.as_mut()?;
        let (at, _) = script.actions.front()?;
        if now.saturating_sub(script.start) < *at {
            return None;
        }
        script.actions.pop_front().map(|(_, action)| action)
    }

    /// The script that runs.
    pub fn script(&self) -> Option<u64> {
        self.script.as_ref().map(|script| script.id)
    }

    /// Ends a script that has nothing left to do and returns its id. The turn goes on.
    pub fn finish(&mut self, now: u64) -> Option<u64> {
        let script = self.script.as_ref()?;
        if !script.actions.is_empty() || now.saturating_sub(script.start) < script.end {
            return None;
        }
        self.script.take().map(|script| script.id)
    }

    /// Ends the turn of an agent. Returns whether it was the current one.
    pub fn leave(&mut self, turn: u64) -> bool {
        let current = self.held && turn == self.turn;
        if current {
            self.held = false;
            self.script = None;
        }
        current
    }

    /// A person touched the controls. If an agent held them, returns the script that this cut off.
    pub fn touch(&mut self, now: u64) -> Option<Option<u64>> {
        self.touched = Some(now);
        if !self.held {
            return None;
        }
        self.held = false;
        Some(self.script.take().map(|script| script.id))
    }
}

#[cfg(test)]
#[path = "play_tests.rs"]
mod tests;
