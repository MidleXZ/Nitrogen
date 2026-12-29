//! Changes the length by joining pieces where the waves match (WSOLA), then reads faster or slower for the pitch.
pub struct Stretch {
    channels: usize,
    /// Frames in one piece, in the blend between two pieces and in the search to each side.
    piece: usize,
    blend: usize,
    seek: usize,
    /// Source audio. `next` continues the last piece without a seam, `ideal` is where the tempo wants to be.
    input: Vec<f32>,
    next: usize,
    ideal: f64,
    end: Option<usize>,
    /// Stretched audio, read at `phase`. Frame 0 is always a neighbour that was already heard.
    output: Vec<f32>,
    phase: f64,
    wait: usize,
    tempo: f64,
}
impl Stretch {
    pub fn new(rate: u32, channels: usize, wait: usize) -> Self {
        let ms = |n: usize| (rate as usize * n / 1000).max(8);
        Self {
            channels,
            piece: ms(60),
            blend: ms(10),
            seek: ms(12),
            input: vec![],
            next: 0,
            ideal: 0.0,
            end: None,
            output: vec![0.0; channels],
            phase: 1.0,
            wait,
            tempo: 1.0,
        }
    }
    /// Frames of the source that were read but not heard yet.
    pub fn ahead(&self) -> f64 {
        let ch = self.channels;
        (self.input.len() / ch) as f64 - self.ideal
            + ((self.output.len() / ch) as f64 - self.phase) * self.tempo
    }
    /// Writes one frame, or returns None after the last one.
    pub fn fill(
        &mut self,
        source: &mut impl Iterator<Item = f32>,
        speed: f32,
        pitch: f32,
        frame: &mut [f32],
    ) -> Option<()> {
        if self.wait > 0 {
            self.wait -= 1;
            frame.fill(0.0);
            return Some(());
        }
        let ch = self.channels;
        if pitch == 1.0 {
            self.phase = self.phase.round();
        }
        while self.output.len() / ch < self.phase as usize + 3 {
            self.add_piece(source, f64::from(speed) / f64::from(pitch))?;
        }
        let at = self.phase as usize;
        let f = (self.phase - at as f64) as f32;
        // ponytail: a cubic without a low-pass. Raised an octave, sound above 12 kHz folds back faintly.
        for (c, out) in frame.iter_mut().enumerate() {
            let s = |k: usize| self.output[(at + k - 1) * ch + c];
            let (a, b, c, d) = (s(0), s(1), s(2), s(3));
            *out = b + 0.5
                * f
                * (c - a + f * (2.0 * a - 5.0 * b + 4.0 * c - d + f * (3.0 * (b - c) + d - a)));
        }
        self.phase += f64::from(pitch);
        Some(())
    }
    fn add_piece(&mut self, source: &mut impl Iterator<Item = f32>, tempo: f64) -> Option<()> {
        let ch = self.channels;
        self.tempo = tempo;
        if self
            .end
            .is_some_and(|end| self.next.max(self.ideal as usize) >= end)
        {
            return None;
        }
        // Speed and pitch changed together need no joins at all.
        let plain = (tempo - 1.0).abs() < 1e-4;
        if plain {
            self.ideal = self.next as f64;
        }
        let ideal = self.ideal as usize;
        let need = ((ideal + self.seek).max(self.next) + self.piece) * ch;
        while self.input.len() < need {
            match source.next().filter(|_| self.end.is_none()) {
                Some(sample) => self.input.push(sample),
                None => {
                    self.end.get_or_insert(self.input.len() / ch);
                    self.input.resize(need, 0.0);
                }
            }
        }
        let best = if plain {
            self.next
        } else {
            self.closest(ideal)
        };
        // Only what was heard goes, so the reader keeps the frame before its position.
        let heard = self.phase as usize - 1;
        self.output.drain(..heard * ch);
        self.phase -= heard as f64;
        for i in 0..self.piece * ch {
            let new = self.input[best * ch + i];
            let mix = ((i / ch) as f32 / self.blend as f32).min(1.0);
            let old = if mix < 1.0 {
                self.input[self.next * ch + i]
            } else {
                0.0
            };
            self.output.push(old + (new - old) * mix);
        }
        self.next = best + self.piece;
        self.ideal += self.piece as f64 * tempo;
        let done = self
            .next
            .min((self.ideal as usize).saturating_sub(self.seek));
        self.input.drain(..done * ch);
        self.next -= done;
        self.ideal -= done as f64;
        self.end = self.end.map(|end| end.saturating_sub(done));
        Some(())
    }
    /// The start near `ideal` whose wave looks most like the seamless continuation.
    fn closest(&self, ideal: usize) -> usize {
        let ch = self.channels;
        let want = &self.input[self.next * ch..][..self.blend * ch];
        let score = |at: usize, stride: usize| {
            let have = &self.input[at * ch..][..self.blend * ch];
            let (mut dot, mut power) = (0f32, 1e-9f32);
            for i in (0..want.len()).step_by(stride) {
                dot += want[i] * have[i];
                power += have[i] * have[i];
            }
            dot / power.sqrt()
        };
        let best = |range: std::ops::RangeInclusive<usize>, step: usize, stride: usize| {
            range
                .step_by(step)
                .map(|at| (at, score(at, stride)))
                .fold((ideal, f32::MIN), |a, b| if b.1 > a.1 { b } else { a })
                .0
        };
        let (low, high) = (ideal.saturating_sub(self.seek), ideal + self.seek);
        // A rough look everywhere, then a close one around the winner. This runs in the audio callback.
        let rough = best(low..=high, 4, 3);
        best(
            rough.saturating_sub(3).max(low)..=(rough + 3).min(high),
            1,
            1,
        )
    }
}
