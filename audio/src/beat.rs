//! Finds the beat of a song while it plays and lines up a song that fades in with the one that fades out.
use std::sync::{
    atomic::{AtomicU64, Ordering::Relaxed},
    Mutex,
};

/// Energy is looked at 200 times a second, and the last eight seconds count.
const HOPS: f32 = 200.0;
const MEMORY: usize = 1600;
/// Farther apart than this, songs keep their own speed.
const MOST: f32 = 0.10;

struct Live {
    id: u64,
    /// Seconds of output so far. The mixer takes from all songs in step, so they share a clock.
    now: f64,
    /// Seconds between two beats, and the moment of one of them, both as they are heard.
    beat: Option<(f32, f64)>,
}
static LIVE: Mutex<Vec<Live>> = Mutex::new(Vec::new());
static NEXT: AtomicU64 = AtomicU64::new(1);

pub struct Follower {
    id: u64,
    rate: f32,
    channels: usize,
    hop: usize,
    // The part that listens. It counts in the time of the song.
    count: usize,
    low: f32,
    energy: [f32; 2],
    last: [f32; 2],
    onsets: Vec<f32>,
    heard: usize,
    found: Option<(f32, f32)>,
    // The part that follows. It counts in the time of the listener.
    frames: u64,
    pace: f32,
}
impl Drop for Follower {
    fn drop(&mut self) {
        LIVE.lock()
            .unwrap_or_else(|e| e.into_inner())
            .retain(|l| l.id != self.id)
    }
}
impl Follower {
    pub fn new(rate: u32, channels: usize) -> Self {
        Self {
            id: NEXT.fetch_add(1, Relaxed),
            rate: rate as f32,
            channels,
            hop: (rate as f32 / HOPS) as usize * channels,
            count: 0,
            low: 0.0,
            energy: [0.0; 2],
            last: [0.0; 2],
            onsets: vec![],
            heard: 0,
            found: None,
            frames: 0,
            pace: 1.0,
        }
    }
    pub fn hear(&mut self, sample: f32) {
        // Kicks carry the beat. The whole sound helps where there are none.
        self.low += (sample - self.low) * 0.02;
        self.energy[0] += self.low * self.low;
        self.energy[1] += sample * sample;
        self.count += 1;
        if self.count < self.hop {
            return;
        }
        self.count = 0;
        let mut rise = 0.0;
        for (e, last) in self.energy.iter_mut().zip(&mut self.last) {
            let level = (*e / self.hop as f32 + 1e-6).ln();
            rise += (level - *last).clamp(0.0, 3.0);
            *last = level;
            *e = 0.0;
        }
        if self.onsets.len() == MEMORY {
            self.onsets.rotate_left(1);
            self.onsets.pop();
        }
        self.onsets.push(rise);
        self.heard += 1;
        if self.heard % 100 == 0 && self.onsets.len() >= 500 {
            self.found = find(&self.onsets)
        }
    }
    /// How much faster to play so that the beats meet. `ahead` is how many frames were read but not heard yet.
    pub fn pace(&mut self, on: bool, speed: f32, ahead: f64) -> f32 {
        self.frames += 1;
        if !self.frames.is_multiple_of(240) {
            return self.pace;
        }
        let step = 240.0 / self.rate;
        let mut want = 1.0;
        if on {
            let now = self.frames as f64 / self.rate as f64;
            // A song's own beat, moved from the time of the song to what is heard at this moment.
            let own = self.found.map(|(period, since)| {
                let unheard = (ahead / self.rate as f64) as f32;
                let since = since + (self.count / self.channels) as f32 / self.rate - unheard
                    + (self.heard % 100) as f32 / HOPS;
                let real = speed * self.pace;
                (period / real, now - (since / real) as f64)
            });
            if let Ok(mut live) = LIVE.try_lock() {
                let old = live.iter().find(|l| l.id < self.id);
                if let (Some(other), Some((period, beat))) = (old, own) {
                    if let Some((theirs, at)) = other.beat {
                        want = meet(self.pace, period, now - beat, theirs, other.now - at)
                    }
                }
                match live.iter_mut().find(|l| l.id == self.id) {
                    Some(l) => (l.now, l.beat) = (now, own),
                    None => live.push(Live {
                        id: self.id,
                        now,
                        beat: own,
                    }),
                }
            } else {
                want = self.pace
            }
        }
        // Slides there, so nobody hears the speed jump.
        let most = step * if want == 1.0 { 0.02 } else { 0.10 };
        self.pace += (want - self.pace).clamp(-most, most);
        if (self.pace - 1.0).abs() < 1e-4 && want == 1.0 {
            self.pace = 1.0
        }
        self.pace
    }
}
/// The pace at which one beat meets the other. Half and double time count as the same beat.
fn meet(pace: f32, period: f32, since: f64, theirs: f32, their_since: f64) -> f32 {
    let natural = period * pace;
    let fold = [1.0, 2.0, 0.5]
        .into_iter()
        .min_by(|a, b| {
            let far = |f: &f32| (natural / (theirs * f)).ln().abs();
            far(a).total_cmp(&far(b))
        })
        .unwrap();
    let ratio = natural / (theirs * fold);
    if (ratio - 1.0).abs() > MOST {
        return 1.0;
    }
    // Lines up on the shorter of both beats, so a half-time song has two places to land.
    let grid = theirs.min(theirs * fold) as f64;
    let late = (their_since - since) / grid;
    let late = ((late - late.round()) * grid) as f32;
    // The first song is still louder here, so the second may hurry.
    ratio * (1.0 + (late * 0.6).clamp(-0.08, 0.08))
}
/// Seconds between beats and since the last one, if there is a clear beat.
fn find(onsets: &[f32]) -> Option<(f32, f32)> {
    let n = onsets.len();
    let mean = onsets.iter().sum::<f32>() / n as f32;
    let at = |i: usize| onsets[i] - mean;
    let echo = |lag: usize| {
        if lag + 100 > n {
            return 0.0;
        }
        (lag..n).map(|i| at(i) * at(i - lag)).sum::<f32>() / (n - lag) as f32
    };
    // From 60 to 180 beats a minute. A true beat repeats after two and four of its lengths as well.
    let lag = (66..=200)
        .map(|lag| (lag, echo(lag) + 0.7 * echo(lag * 2) + 0.4 * echo(lag * 4)))
        .max_by(|a, b| a.1.total_cmp(&b.1))?
        .0;
    // Where every half of it is just as strong, the half is the beat. Its place is certain then.
    let half = (lag / 2..=lag / 2 + 1).max_by(|a, b| echo(*a).total_cmp(&echo(*b)))?;
    let lag = if half >= 66 && echo(half) > 0.7 * echo(lag) {
        half
    } else {
        lag
    };
    // Many beats in a row tell the length much more exactly than two neighbours.
    let comb = |period: f32, back: f32| {
        let beats = ((n as f32 - 3.0 - back) / period) as usize;
        let sum: f32 = (0..=beats)
            .map(|k| {
                let i = (n as f32 - 2.0 - back - k as f32 * period).max(1.0);
                let (whole, part) = (i as usize, i.fract());
                at(whole) * (1.0 - part) + at(whole + 1) * part + 0.5 * at(whole - 1)
            })
            .sum();
        sum / (beats + 1) as f32
    };
    let mut best = (0.0, f32::MIN, 0.0);
    for step in -20..=20 {
        let period = lag as f32 + step as f32 * 0.05;
        for back in 0..lag {
            let score = comb(period, back as f32);
            if score > best.1 {
                best = (period, score, back as f32)
            }
        }
    }
    let spread = (onsets.iter().map(|x| (x - mean).powi(2)).sum::<f32>() / n as f32).sqrt();
    (best.1 > spread * 0.9).then_some((best.0 / HOPS, (best.2 + 1.0) / HOPS))
}
