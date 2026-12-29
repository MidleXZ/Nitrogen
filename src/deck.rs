//! Playback behaviour on top of the player: fades, the sleep timer, a looped section and shuffle orders.
use glyph_framework::{Player, PlayerState, Status};
use serde_json::{json, Value};
use std::{
    collections::HashMap,
    time::{Duration, Instant},
};

const FADE: Duration = Duration::from_millis(260);
/// Practice starts here and gains this much each round.
const SLOW: f64 = 0.6;
const GAIN: f64 = 0.05;
const SLEEP_FADE: f64 = 12.0;

struct Fade {
    from: f32,
    to: f32,
    began: Instant,
    length: Duration,
    pause: bool,
}
enum Sleep {
    At(Instant),
    EndOfSong(String),
}
pub struct Section {
    pub song: String,
    pub from: f64,
    pub to: Option<f64>,
    /// Practice: how fast this round goes. Each one is a little faster until the song has its own speed.
    pub pace: Option<f64>,
    jumped: Instant,
}
/// The listener's volume and the gain of a running fade reach the player as one value.
pub struct Deck {
    pub volume: f32,
    pub soft: bool,
    /// How fast the song runs. Its position and length count in the time of the song.
    pub speed: f64,
    gain: f32,
    sent: f32,
    fade: Option<Fade>,
    /// Set from our pause until the player reports it, so the fade back in waits for a real resume.
    holding: Option<Instant>,
    sleep: Option<Sleep>,
    pub section: Option<Section>,
}
impl Deck {
    pub fn new(volume: f32) -> Self {
        Self {
            volume,
            soft: true,
            speed: 1.0,
            gain: 1.0,
            sent: volume,
            fade: None,
            holding: None,
            sleep: None,
            section: None,
        }
    }
    /// True while the music fades towards a pause. Views show it as paused already.
    pub fn stopping(&self) -> bool {
        self.fade
            .as_ref()
            .is_some_and(|f| f.pause && f.length <= FADE)
            || self.holding.is_some()
    }
    fn fade(&mut self, to: f32, length: Duration, pause: bool) {
        self.fade = Some(Fade {
            from: self.gain,
            to,
            began: Instant::now(),
            length,
            pause,
        });
    }
    pub fn toggle(&mut self, player: &Player, state: &PlayerState) {
        if self.stopping() {
            // A second press during the fade brings the music back.
            self.holding = None;
            player.resume();
            self.fade(1.0, FADE, false);
        } else if state.status == Status::Playing && self.soft {
            self.fade(0.0, FADE, true);
        } else if state.status == Status::Failed {
            player.resume();
        } else {
            player.toggle();
        }
    }
    /// Another song was chosen, so a running pause or fade no longer applies.
    pub fn wake(&mut self) {
        self.holding = None;
        self.fade = self.fade.take().filter(|f| !f.pause);
    }
    pub fn pause(&mut self, player: &Player, state: &PlayerState, paused: bool) {
        if paused == (state.status == Status::Playing && !self.stopping()) {
            self.toggle(player, state);
        }
    }
    /// `{"minutes": 30}`, `{"end": true}` or null.
    pub fn set_sleep(&mut self, v: &Value, song: &str) {
        self.sleep = if v["end"] == true {
            Some(Sleep::EndOfSong(song.to_owned()))
        } else {
            v["minutes"]
                .as_f64()
                .filter(|m| (0.0..=1440.0).contains(m))
                .map(|m| Sleep::At(Instant::now() + Duration::from_secs_f64(m * 60.0)))
        };
        if self.fade.as_ref().is_some_and(|f| f.pause) {
            self.fade(1.0, FADE, false);
        }
    }
    pub fn sleep_state(&self) -> Value {
        match &self.sleep {
            None => Value::Null,
            Some(Sleep::EndOfSong(_)) => json!({"end": true}),
            Some(Sleep::At(at)) => {
                json!({"left": at.saturating_duration_since(Instant::now()).as_secs()})
            }
        }
    }
    pub fn set_section(&mut self, v: &Value, song: &str) {
        self.section = v["from"].as_f64().map(|from| {
            let to = v["to"].as_f64().filter(|to| *to >= from + 1.0);
            Section {
                song: song.to_owned(),
                from,
                to,
                pace: (v["practice"] == true && to.is_some()).then_some(SLOW),
                jumped: Instant::now(),
            }
        });
    }
    /// How much of the chosen speed is left while a section is practised.
    pub fn pace(&self) -> f64 {
        self.section.as_ref().and_then(|s| s.pace).unwrap_or(1.0)
    }
    /// Runs on every turn of the core loop.
    pub fn tick(&mut self, player: &Player, state: &PlayerState, song: &str) {
        let playing = state.status == Status::Playing;
        let position = state.position.as_secs_f64();
        if let Some(section) = &mut self.section {
            if section.song != song {
                self.section = None;
            } else if section.to.is_some_and(|to| position >= to)
                && section.jumped.elapsed() > Duration::from_millis(600)
            {
                section.jumped = Instant::now();
                section.pace = section.pace.map(|p| (p + GAIN).min(1.0));
                player.seek(Duration::from_secs_f64(section.from));
            }
        }
        if let Some(since) = self.holding {
            if !playing || since.elapsed() > Duration::from_secs(2) {
                self.holding = None;
            }
        }
        let left = match &self.sleep {
            Some(Sleep::At(at)) => Some(at.saturating_duration_since(Instant::now()).as_secs_f64()),
            // Without a known length the timer still stops at the next song.
            Some(Sleep::EndOfSong(id)) if id != song => Some(0.0),
            Some(Sleep::EndOfSong(_)) => state.duration.map(|d| {
                (d.as_secs_f64() - position - state.crossfade.as_secs_f64()) / self.speed - 0.4
            }),
            None => None,
        };
        if let Some(left) = left.filter(|left| *left <= SLEEP_FADE) {
            if !playing {
                if matches!(self.sleep, Some(Sleep::At(_))) && left <= 0.0 {
                    self.sleep = None;
                }
            } else if !self.fade.as_ref().is_some_and(|f| f.pause) && self.holding.is_none() {
                self.fade(0.0, Duration::from_secs_f64(left.max(0.3)), true);
            }
        }
        if let Some(f) = &self.fade {
            let at = (f.began.elapsed().as_secs_f32() / f.length.as_secs_f32()).min(1.0);
            self.gain = f.from + (f.to - f.from) * at;
            if at >= 1.0 {
                if f.pause {
                    player.pause();
                    self.holding = Some(Instant::now());
                    self.sleep = None;
                }
                self.fade = None;
            }
        } else if self.gain < 1.0 && playing && self.holding.is_none() {
            self.fade(1.0, FADE, false);
        }
        let volume = (self.volume * self.gain).clamp(0.0, 1.0);
        if (volume - self.sent).abs() > 0.0005 {
            self.sent = volume;
            player.set_volume(volume);
        }
    }
}

/// Small and seedable, so a daily mix can stay the same all day.
pub struct Rng(u64);
impl Rng {
    pub fn new(seed: u64) -> Self {
        Self(seed)
    }
    pub fn random() -> Self {
        use std::hash::{BuildHasher, RandomState};
        Self(RandomState::new().hash_one(0u8))
    }
    pub fn below(&mut self, n: usize) -> usize {
        self.0 = self.0.wrapping_add(0x9E37_79B9_7F4A_7C15);
        let mut z = self.0;
        z = (z ^ (z >> 30)).wrapping_mul(0xBF58_476D_1CE4_E5B9);
        z = (z ^ (z >> 27)).wrapping_mul(0x94D0_49BB_1331_11EB);
        ((z ^ (z >> 31)) % n.max(1) as u64) as usize
    }
    pub fn shuffle<T>(&mut self, items: &mut [T]) {
        for last in (1..items.len()).rev() {
            items.swap(last, self.below(last + 1));
        }
    }
}

/// A random order in which one artist never follows itself, as long as the songs allow it.
pub fn spread(artists: &[String], before: Option<&str>, rng: &mut Rng) -> Vec<usize> {
    let mut left = (0..artists.len()).collect::<Vec<_>>();
    rng.shuffle(&mut left);
    let mut counts = HashMap::<&str, usize>::new();
    for a in artists {
        *counts.entry(a).or_default() += 1;
    }
    let mut last = before;
    let mut order = Vec::with_capacity(left.len());
    while !left.is_empty() {
        // An artist with more than half of what is left has to go now.
        let urgent = counts
            .iter()
            .find(|(a, n)| **n * 2 > left.len() && Some(**a) != last)
            .map(|(a, _)| *a);
        let at = left
            .iter()
            .position(|&i| match urgent {
                Some(a) => artists[i] == a,
                None => Some(artists[i].as_str()) != last,
            })
            .unwrap_or(0);
        let pick = left.remove(at);
        *counts.get_mut(artists[pick].as_str()).unwrap() -= 1;
        last = Some(&artists[pick]);
        order.push(pick);
    }
    order
}
/// The single moves that turn `0..n` into `order`.
pub fn moves(order: &[usize]) -> Vec<(usize, usize)> {
    let mut now = (0..order.len()).collect::<Vec<_>>();
    let mut out = vec![];
    for (to, want) in order.iter().enumerate() {
        let from = now.iter().position(|x| x == want).unwrap();
        if from != to {
            let item = now.remove(from);
            now.insert(to, item);
            out.push((from, to));
        }
    }
    out
}

#[cfg(test)]
mod tests {
    use super::*;
    #[test]
    fn shuffle_keeps_artists_apart() {
        let list = |s: &str| s.chars().map(String::from).collect::<Vec<_>>();
        for seed in 0..300 {
            let artists = list("aaaaabbbccd");
            let order = spread(&artists, Some("a"), &mut Rng::new(seed));
            let mut all = order.clone();
            all.sort();
            assert_eq!(all, (0..artists.len()).collect::<Vec<_>>());
            assert_ne!(artists[order[0]], "a");
            assert!(order.windows(2).all(|w| artists[w[0]] != artists[w[1]]));
            // The moves have to rebuild exactly this order.
            let mut now = (0..order.len()).collect::<Vec<_>>();
            for (from, to) in moves(&order) {
                let item = now.remove(from);
                now.insert(to, item);
            }
            assert_eq!(now, order);
        }
        assert_eq!(spread(&list("aaa"), None, &mut Rng::new(1)).len(), 3);
        assert!(spread(&[], None, &mut Rng::new(1)).is_empty());
    }
    #[test]
    fn sleep_accepts_only_sane_timers() {
        let mut deck = Deck::new(0.5);
        deck.set_sleep(&json!({"minutes": 30}), "a");
        assert!(deck.sleep_state()["left"].as_u64().unwrap() > 1700);
        for bad in [json!({"minutes": -1}), json!({"minutes": 1e9}), Value::Null] {
            deck.set_sleep(&bad, "a");
            assert!(deck.sleep_state().is_null());
        }
        deck.set_sleep(&json!({"end": true}), "a");
        assert_eq!(deck.sleep_state(), json!({"end": true}));
        // A section shorter than a second would only stutter.
        deck.set_section(&json!({"from": 10.0, "to": 10.2}), "a");
        assert!(deck.section.as_ref().unwrap().to.is_none());
        // Practice needs both ends, or there would be no next round.
        deck.set_section(&json!({"from": 10.0, "practice": true}), "a");
        assert_eq!(deck.pace(), 1.0);
        deck.set_section(&json!({"from": 10.0, "to": 20.0, "practice": true}), "a");
        assert_eq!(deck.pace(), SLOW);
    }
}
