//! What happens to the sound after speed and pitch: karaoke, even volume, vinyl and reverb.
use super::{reverb::Reverb, Tune};
use std::sync::atomic::{AtomicU32, Ordering::Relaxed};

/// The level every song is brought to, and how far a song may be turned up or down for it.
const TARGET: f32 = 0.14;
const LEAST: f32 = 0.15;
const MOST: f32 = 2.8;
/// The last song's change is the best guess for the next one.
static GAIN: AtomicU32 = AtomicU32::new(1f32.to_bits());

pub struct Effects {
    step: f32,
    rate: f32,
    reverb: Reverb,
    // Karaoke.
    mix: f32,
    bass: [f32; 2],
    air: [f32; 2],
    middle: f32,
    sides: f32,
    // Even volume.
    gain: f32,
    power: f32,
    seconds: f32,
    block: (f32, u32),
    // Vinyl.
    soft: [f32; 2],
    wear: f32,
    dice: u32,
    pop: f32,
}
impl Effects {
    pub fn new(rate: u32) -> Self {
        Self {
            step: 20.0 / rate as f32,
            rate: rate as f32,
            reverb: Reverb::new(rate),
            mix: 0.0,
            bass: [0.0; 2],
            air: [0.0; 2],
            middle: 0.0,
            sides: 0.0,
            gain: 0.0,
            power: 0.0,
            seconds: 0.0,
            block: (0.0, 0),
            soft: [0.0; 2],
            wear: 0.0,
            dice: 0x9E37_79B9,
            pop: 0.0,
        }
    }
    /// Every effect takes a twentieth of a second to come and go, so nothing clicks.
    fn toward(&self, now: f32, on: bool) -> f32 {
        (now + if on { self.step } else { -self.step }).clamp(0.0, 1.0)
    }
    pub fn process(&mut self, tune: &Tune, frame: &mut [f32]) {
        self.mix = self.toward(self.mix, tune.karaoke);
        if self.mix > 0.0 && frame.len() > 1 {
            self.karaoke(frame)
        }
        self.even(tune.even, frame);
        self.wear = self.toward(self.wear, tune.vinyl);
        if self.wear > 0.0 {
            self.vinyl(frame)
        }
        self.reverb.process(tune.reverb, frame);
    }
    /// Voices sit in the middle, the same on both sides. Bass and air also do, so they are kept.
    fn karaoke(&mut self, frame: &mut [f32]) {
        let (mid, side) = ((frame[0] + frame[1]) / 2.0, (frame[0] - frame[1]) / 2.0);
        let hz = |f: f32| 1.0 - (-std::f32::consts::TAU * f / self.rate).exp();
        let (low, high, slow) = (hz(170.0), hz(8000.0), hz(1.0));
        self.bass[0] += (mid - self.bass[0]) * low;
        self.bass[1] += (self.bass[0] - self.bass[1]) * low;
        self.air[0] += (mid - self.air[0]) * high;
        self.air[1] += (self.air[0] - self.air[1]) * high;
        self.middle += (mid * mid - self.middle) * slow;
        self.sides += (side * side - self.sides) * slow;
        // A recording in mono is all middle. It would fall silent, so it stays as it is.
        let wide = (self.sides / (self.middle + 1e-9) * 60.0 - 0.1).clamp(0.0, 1.0);
        let mix = self.mix * wide;
        let kept = self.bass[1] + (mid - self.air[1]) * 0.6;
        for (out, side) in frame.iter_mut().zip([side, -side]) {
            *out += mix * (kept + side * 1.5 - *out)
        }
    }
    fn even(&mut self, on: bool, frame: &mut [f32]) {
        if self.gain == 0.0 {
            self.gain = if on {
                f32::from_bits(GAIN.load(Relaxed))
            } else {
                1.0
            }
        }
        if !on && self.gain == 1.0 {
            return;
        }
        let n = frame.len() as f32;
        self.block.0 += frame.iter().map(|x| x * x).sum::<f32>() / n;
        self.block.1 += 1;
        if self.block.1 as f32 >= self.rate / 10.0 {
            let power = self.block.0 / self.block.1 as f32;
            self.block = (0.0, 0);
            // Silence between notes says nothing about the song.
            if power > 1e-5 {
                self.seconds = (self.seconds + 0.1).min(20.0);
                self.power += (power - self.power) * (0.1 / self.seconds);
            }
        }
        let want = if !on {
            1.0
        } else if self.seconds < 0.5 {
            self.gain
        } else {
            (TARGET / self.power.sqrt().max(1e-4)).clamp(LEAST, MOST)
        };
        // Finds the level quickly at the start, then only drifts, so quiet parts stay quiet.
        let speed = if on && self.seconds > 5.0 { 0.15 } else { 1.0 } / self.rate;
        self.gain += (want - self.gain).clamp(-speed, speed);
        if !on && (self.gain - 1.0).abs() < 1e-3 {
            self.gain = 1.0
        }
        let peak = frame.iter().fold(0f32, |a, x| a.max(x.abs()));
        if self.gain > 1.0 && peak * self.gain > 0.98 {
            self.gain = (0.98 / peak).max(1.0)
        }
        frame.iter_mut().for_each(|x| *x *= self.gain);
        if on && self.block.1 == 0 {
            GAIN.store(self.gain.to_bits(), Relaxed)
        }
    }
    fn vinyl(&mut self, frame: &mut [f32]) {
        self.dice ^= self.dice << 13;
        self.dice ^= self.dice >> 17;
        self.dice ^= self.dice << 5;
        let noise = self.dice as f32 / u32::MAX as f32;
        // About nine pops a second, most of them faint.
        if noise < 9.0 / self.rate {
            let size = (self.dice >> 3) as f32 % 997.0 / 997.0;
            self.pop = (size - 0.5) * size * size * 0.22
        }
        self.pop *= 0.72;
        let hiss = (noise - 0.5) * 0.0016;
        for (x, soft) in frame.iter_mut().zip(&mut self.soft) {
            *soft += (*x - *soft) * 0.52;
            *x += self.wear * (*soft + self.pop + hiss - *x)
        }
    }
}
