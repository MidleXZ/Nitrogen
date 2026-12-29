//! Plays made-up sounds through the layer that shapes every song and measures what comes out.
use rodio::{ChannelCount, SampleRate, Source, Tune};
use std::{f32::consts::TAU, sync::Mutex, time::Duration};

/// The settings are shared by every player, so only one test may use them at a time.
static ONE: Mutex<()> = Mutex::new(());
const RATE: f32 = 48_000.;

struct Sound<F>(F, usize, usize);
impl<F: Fn(f32) -> [f32; 2]> Iterator for Sound<F> {
    type Item = f32;
    fn next(&mut self) -> Option<f32> {
        let i = self.1;
        self.1 += 1;
        (i < self.2).then(|| self.0((i / 2) as f32 / RATE)[i % 2])
    }
}
impl<F: Fn(f32) -> [f32; 2]> Source for Sound<F> {
    fn current_span_len(&self) -> Option<usize> {
        None
    }
    fn channels(&self) -> ChannelCount {
        ChannelCount::new(2).unwrap()
    }
    fn sample_rate(&self) -> SampleRate {
        SampleRate::new(RATE as u32).unwrap()
    }
    fn total_duration(&self) -> Option<Duration> {
        None
    }
}
fn sound<F: Fn(f32) -> [f32; 2]>(seconds: f32, f: F) -> Sound<F> {
    Sound(f, 0, (seconds * RATE) as usize * 2)
}
fn wave(t: f32, hertz: f32) -> f32 {
    ((t * hertz).fract() * TAU).sin()
}
/// Both channels of everything that is heard.
fn play(tune: Tune, source: impl Source + Send + 'static) -> Vec<[f32; 2]> {
    rodio::tune(tune);
    let (player, mut output) = rodio::Player::new();
    player.append(source);
    let mut heard = vec![];
    while !player.empty() {
        heard.push([output.next().unwrap(), output.next().unwrap()])
    }
    rodio::tune(Tune::PLAIN);
    heard
}
fn level(frames: &[[f32; 2]]) -> f32 {
    let power = frames.iter().map(|f| f[0] * f[0] + f[1] * f[1]);
    (power.sum::<f32>() / frames.len() as f32 / 2.).sqrt()
}

#[test]
fn speed_and_pitch_change_apart_and_together() {
    let _one = ONE.lock().unwrap_or_else(|e| e.into_inner());
    let up = |semitones: f32| 440. * 2f64.powf(semitones as f64 / 12.);
    for (speed, semitones) in [
        (1., 0.),
        (0.8, 12. * 0.8f32.log2()),
        (1.35, 0.),
        (0.5, 0.),
        (2., 0.),
        (1., 7.),
        (1.25, -12.),
        (0.5, 12.),
    ] {
        let tune = Tune {
            speed,
            semitones,
            ..Tune::PLAIN
        };
        let heard = play(tune, sound(2., |t| [wave(t, 440.) * 0.5; 2]));
        let seconds = heard.len() as f64 / RATE as f64;
        let middle = &heard[9_600..heard.len() - 9_600];
        let rises = middle.windows(2).filter(|w| w[0][0] < 0. && w[1][0] >= 0.);
        let hertz = rises.count() as f64 * RATE as f64 / middle.len() as f64;
        let jumps = middle.windows(2).map(|w| (w[1][0] - w[0][0]).abs());
        let jump = jumps.fold(0f32, f32::max);
        let loud = middle.iter().fold(0f32, |a, b| a.max(b[0].abs()));
        let case = format!("{speed} {semitones}: {seconds} s, {hertz} Hz, {jump}, {loud}");
        assert!((seconds - 2. / speed as f64).abs() < 0.2, "{case}");
        assert!((hertz / up(semitones) - 1.).abs() < 0.01, "{case}");
        // A click at a join would show as a jump steeper than the wave itself.
        let slope = 0.5 * std::f64::consts::TAU * up(semitones) / RATE as f64;
        assert!((jump as f64) < slope * 1.3, "{case}");
        assert!((0.45..0.55).contains(&loud), "{case}");
    }
}
#[test]
fn a_hall_rings_longer_than_a_room() {
    let _one = ONE.lock().unwrap_or_else(|e| e.into_inner());
    // A short burst, then silence. What is left of it after a second is the room.
    let tail = |reverb| {
        let burst = sound(3., |t| [if t < 0.3 { wave(t, 440.) * 0.5 } else { 0. }; 2]);
        let heard = play(
            Tune {
                reverb,
                ..Tune::PLAIN
            },
            burst,
        );
        let loud = heard.iter().flatten().fold(0f32, |a, b| a.max(b.abs()));
        assert!(loud < 1., "{reverb} peaks at {loud}");
        level(&heard[62_400..])
    };
    let (none, room, hall) = (tail(0.), tail(0.25), tail(1.));
    assert!(
        none == 0. && room > 0. && hall > room * 5.,
        "{none} {room} {hall}"
    );
}
#[test]
fn quiet_and_loud_songs_meet() {
    let _one = ONE.lock().unwrap_or_else(|e| e.into_inner());
    let even = Tune {
        even: true,
        ..Tune::PLAIN
    };
    let end = |loud: f32| {
        let heard = play(even, sound(9., move |t| [wave(t, 440.) * loud; 2]));
        let peak = heard.iter().flatten().fold(0f32, |a, b| a.max(b.abs()));
        assert!(peak <= loud.max(0.99), "{loud} peaks at {peak}");
        level(&heard[heard.len() - 48_000..])
    };
    let (loud, quiet) = (end(0.9), end(0.1));
    // Nine to one before, less than a decibel after.
    assert!((loud / quiet).log10().abs() < 0.05, "{loud} {quiet}");
}
#[test]
fn karaoke_takes_the_middle_and_keeps_the_rest() {
    let _one = ONE.lock().unwrap_or_else(|e| e.into_inner());
    let karaoke = Tune {
        karaoke: true,
        ..Tune::PLAIN
    };
    let voice = |t: f32| wave(t, 900.) * 0.3;
    let kept = |bass: f32, side: f32, voice: f32| {
        let heard = play(
            karaoke,
            sound(4., move |t| {
                let (low, wide) = (wave(t, 60.) * bass, wave(t, 2_000.) * side);
                let mid = low + wave(t, 900.) * voice;
                [mid + wide, mid - wide]
            }),
        );
        level(&heard[96_000..])
    };
    let (full, without) = (kept(0.3, 0.1, 0.3), kept(0.3, 0.1, 0.));
    assert!((full / without - 1.).abs() < 0.1, "{full} {without}");
    assert!(without > 0.15, "bass and sides are gone: {without}");
    // Mono has nothing but a middle, so it has to stay.
    let mono = play(karaoke, sound(2., move |t| [voice(t); 2]));
    assert!(level(&mono[48_000..]) > 0.2);
}
#[test]
fn a_song_that_fades_in_finds_the_beat() {
    let _one = ONE.lock().unwrap_or_else(|e| e.into_inner());
    let drum = |bpm: f32, late: f32| {
        move |t: f32| {
            let since = (t + late).rem_euclid(60. / bpm);
            [(-since * 40.).exp() * (since * 70. * TAU).sin() * 0.8; 2]
        }
    };
    for (first, second, late) in [
        (120., 124., 0.2),
        (100., 94., 0.33),
        (140., 71., 0.1),
        (64., 122., 0.4),
    ] {
        rodio::tune(Tune {
            dj: true,
            ..Tune::PLAIN
        });
        let (a, mut out_a) = rodio::Player::new();
        let (b, mut out_b) = rodio::Player::new();
        a.append(sound(30., drum(first, 0.)));
        let mut heard = [vec![], vec![]];
        for i in 0..(24. * RATE) as usize {
            // The second song starts after ten seconds.
            if i == (10. * RATE) as usize {
                b.append(sound(30., drum(second, late)))
            }
            heard[0].push(out_a.next().unwrap());
            out_a.next();
            heard[1].push(out_b.next().unwrap());
            out_b.next();
        }
        rodio::tune(Tune::PLAIN);
        // Where drums start in the last six seconds.
        let hits = |sound: &[f32]| {
            let mut found = vec![];
            let mut quiet = 0;
            for (i, x) in sound.iter().enumerate().skip((18. * RATE) as usize) {
                if x.abs() < 0.05 {
                    quiet += 1
                } else {
                    if quiet > 4_000 {
                        found.push(i as f32 / RATE)
                    }
                    quiet = 0
                }
            }
            found
        };
        let (one, two) = (hits(&heard[0]), hits(&heard[1]));
        assert!(one.len() > 4 && two.len() > 4, "{one:?} {two:?}");
        // Every beat of the slower song has to fall on one of the faster.
        let (few, many) = if one.len() < two.len() {
            (&one, &two)
        } else {
            (&two, &one)
        };
        let far = |x: &f32| many.iter().map(|y| (x - y).abs()).fold(9f32, f32::min);
        let worst = few[1..few.len() - 1].iter().map(far).fold(0f32, f32::max);
        assert!(
            worst < 0.03,
            "{first} and {second}: {worst} s apart\n{one:?}\n{two:?}"
        );
    }
}
