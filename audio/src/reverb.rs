//! A room after Freeverb: eight damped echoes a side, smeared by four all-pass filters.
struct Echo {
    line: Vec<f32>,
    at: usize,
    low: f32,
}
struct Side {
    echoes: Vec<Echo>,
    smear: Vec<(Vec<f32>, usize)>,
}
pub struct Reverb {
    sides: [Side; 2],
    mix: f32,
    size: f32,
    step: f32,
}
const DAMP: f32 = 0.3;

impl Reverb {
    pub fn new(rate: u32) -> Self {
        let length = |n: usize| (n * rate as usize / 44_100).max(1);
        let side = |spread: usize| Side {
            echoes: [1116, 1188, 1277, 1356, 1422, 1491, 1557, 1617]
                .map(|n| Echo {
                    line: vec![0.0; length(n + spread)],
                    at: 0,
                    low: 0.0,
                })
                .into(),
            smear: [556, 441, 341, 225]
                .map(|n| (vec![0.0; length(n + spread)], 0))
                .into(),
        };
        Self {
            sides: [side(0), side(23)],
            mix: 0.0,
            size: 0.5,
            step: 20.0 / rate as f32,
        }
    }
    /// More of it means a larger room as well as a louder one. Changes slide, so nothing clicks.
    pub fn process(&mut self, amount: f32, frame: &mut [f32]) {
        self.mix += (amount - self.mix).clamp(-self.step, self.step);
        if self.mix == 0.0 {
            return;
        }
        if amount > 0.0 {
            self.size += (amount - self.size).clamp(-self.step, self.step)
        }
        // The feedback of each echo: 0.70 in a small room and 0.95 in a hall.
        let room = 0.70 + 0.25 * self.size;
        let input = frame.iter().take(2).sum::<f32>() * 0.034 / frame.len().min(2) as f32;
        for (side, out) in self.sides.iter_mut().zip(frame) {
            let mut wet = 0.0;
            for e in &mut side.echoes {
                let old = e.line[e.at];
                wet += old;
                e.low = still(old * (1.0 - DAMP) + e.low * DAMP);
                e.line[e.at] = input + e.low * room;
                e.at = (e.at + 1) % e.line.len();
            }
            for (line, at) in &mut side.smear {
                let old = line[*at];
                line[*at] = still(wet + old * 0.5);
                wet = old - wet;
                *at = (*at + 1) % line.len();
            }
            *out += self.mix * (wet * (1.35 - 0.75 * self.size) - *out * 0.3);
        }
    }
}
/// Fading echoes end in numbers so small that processors slow down on them.
fn still(x: f32) -> f32 {
    if x.abs() < 1e-15 {
        0.0
    } else {
        x
    }
}
