//! rodio with speed, pitch and effects on every player. Glyph counts the frames a song hands over,
//! so its position, lyrics and crossfade stay right at any speed.
pub use original::*;
use std::sync::Mutex;
mod beat;
mod effects;
mod reverb;
mod stretch;
use beat::Follower;
use effects::Effects;
use stretch::Stretch;

/// How everything sounds that plays now or later.
#[derive(Clone, Copy, PartialEq)]
pub struct Tune {
    pub speed: f32,
    pub semitones: f32,
    /// From 0 for none to 1 for a hall.
    pub reverb: f32,
    /// Softer highs and a little crackle.
    pub vinyl: bool,
    /// Brings quiet and loud songs to about the same level.
    pub even: bool,
    /// Turns down what sits in the middle of the stereo image, which is mostly the voice.
    pub karaoke: bool,
    /// Lets a song that fades in find the beat of the one that fades out.
    pub dj: bool,
}
impl Tune {
    pub const PLAIN: Self = Self {
        speed: 1.0,
        semitones: 0.0,
        reverb: 0.0,
        vinyl: false,
        even: false,
        karaoke: false,
        dj: false,
    };
}
static TUNE: Mutex<Tune> = Mutex::new(Tune::PLAIN);

pub fn tune(tune: Tune) {
    let tune = Tune {
        speed: tune.speed.clamp(0.25, 2.0),
        semitones: tune.semitones.clamp(-12.0, 12.0),
        reverb: tune.reverb.clamp(0.0, 1.0),
        ..tune
    };
    *TUNE.lock().unwrap_or_else(|e| e.into_inner()) = tune;
}

pub struct Player(original::Player);
impl Player {
    pub fn new() -> (Self, queue::SourcesQueueOutput) {
        let (player, output) = original::Player::new();
        (Self(player), output)
    }
    pub fn connect_new(mixer: &mixer::Mixer) -> Self {
        Self(original::Player::connect_new(mixer))
    }
    pub fn append(&self, source: impl Source + Send + 'static) {
        self.0.append(Shaped::new(source))
    }
}
impl std::ops::Deref for Player {
    type Target = original::Player;
    fn deref(&self) -> &Self::Target {
        &self.0
    }
}

/// Frames between two looks at the settings.
const LOOK: u32 = 64;

struct Shaped<S> {
    source: S,
    channels: usize,
    rate: u32,
    tune: Tune,
    pitch: f32,
    age: u32,
    /// Stays in use once it was needed. At normal speed and pitch it changes nothing.
    stretch: Option<Stretch>,
    beat: Follower,
    effects: Effects,
    frame: Vec<f32>,
    at: usize,
}
impl<S: Source> Shaped<S> {
    fn new(source: S) -> Self {
        let channels = source.channels().get() as usize;
        let rate = source.sample_rate().get();
        Self {
            channels,
            rate,
            tune: Tune::PLAIN,
            pitch: 1.0,
            age: 0,
            stretch: None,
            beat: Follower::new(rate, channels),
            effects: Effects::new(rate),
            frame: vec![0.0; channels],
            at: channels,
            source,
        }
    }
    fn fill(&mut self) -> Option<()> {
        if self.age.is_multiple_of(LOOK) {
            // The audio callback never waits. A busy lock leaves the settings of a moment ago.
            if let Ok(tune) = TUNE.try_lock() {
                self.tune = *tune;
                self.pitch = 2f32.powf(tune.semitones / 12.0);
            }
        }
        let begun = self.age > 0;
        self.age = self.age.wrapping_add(1).max(1);
        let ahead = self.stretch.as_ref().map_or(0.0, Stretch::ahead);
        let pace = self.beat.pace(self.tune.dj, self.tune.speed, ahead);
        let speed = self.tune.speed * pace;
        if self.stretch.is_none() && (speed != 1.0 || self.pitch != 1.0) {
            // The stretcher reads ahead. A moment of silence lets a song that just opened fill its queue.
            let wait = if begun { 0 } else { self.rate as usize / 25 };
            self.stretch = Some(Stretch::new(self.rate, self.channels, wait));
        }
        let (source, beat, listen) = (&mut self.source, &mut self.beat, self.tune.dj);
        let mut heard = std::iter::from_fn(|| {
            let sample = source.next()?;
            if listen {
                beat.hear(sample)
            }
            Some(sample)
        });
        match &mut self.stretch {
            Some(stretch) => stretch.fill(&mut heard, speed, self.pitch, &mut self.frame)?,
            None => {
                for sample in &mut self.frame {
                    *sample = heard.next()?;
                }
            }
        }
        self.effects.process(&self.tune, &mut self.frame);
        Some(())
    }
}
impl<S: Source> Iterator for Shaped<S> {
    type Item = Sample;
    fn next(&mut self) -> Option<Sample> {
        if self.at == self.channels {
            self.fill()?;
            self.at = 0;
        }
        self.at += 1;
        Some(self.frame[self.at - 1])
    }
}
impl<S: Source> Source for Shaped<S> {
    fn current_span_len(&self) -> Option<usize> {
        None
    }
    fn channels(&self) -> ChannelCount {
        self.source.channels()
    }
    fn sample_rate(&self) -> SampleRate {
        self.source.sample_rate()
    }
    fn total_duration(&self) -> Option<std::time::Duration> {
        None
    }
}
