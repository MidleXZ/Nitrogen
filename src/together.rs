//! Two or more computers on one network play the same song at the same moment. One decides and tells
//! the others several times a second where it is. Only names and positions travel, never audio.
use super::{json, wifi, Song, Value};
use glyph_framework::Status;
use serde::{Deserialize, Serialize};
use std::{
    io::Write,
    net::TcpStream,
    sync::{
        atomic::{AtomicBool, Ordering::Relaxed},
        mpsc, Arc,
    },
    thread::{self, sleep},
    time::{Duration, Instant},
};

/// Closer than this, two rooms sound like one.
const CLOSE: f64 = 0.015;
/// Farther than this, a jump is less of a disturbance than a long catch-up.
const FAR: f64 = 0.35;
const MOST: usize = 64 * 1024;

/// What the deciding computer plays right now.
#[derive(Clone, Debug, Default, Serialize, Deserialize)]
pub struct Beat {
    pub count: u64,
    pub song: Option<Song>,
    /// Opened early, so the next song starts without a wait.
    pub next: Option<Song>,
    pub position: f64,
    pub playing: bool,
    pub speed: f64,
    pub semitones: f64,
}
pub enum News {
    /// For the interface.
    Say(Value),
    Beat(Box<Beat>, Instant),
    /// It is over, and why if there is something to tell.
    Over(String),
}
pub struct Together {
    pub guest: bool,
    stop: Arc<AtomicBool>,
    beats: mpsc::Sender<Beat>,
    pub news: mpsc::Receiver<News>,
    last: (Beat, Instant),
    pub follow: Follow,
}
impl Drop for Together {
    fn drop(&mut self) {
        self.stop.store(true, Relaxed)
    }
}
impl Together {
    /// Without a code this computer decides and shows one. With a code it follows the other.
    pub fn start(net: wifi::Net, code: Option<String>) -> Self {
        let stop = Arc::new(AtomicBool::new(false));
        let (beats, inbox) = mpsc::channel();
        let (send, news) = mpsc::channel();
        let guest = code.is_some();
        let halt = stop.clone();
        thread::spawn(move || {
            let why = match code {
                Some(code) => join(&net, &code, &halt, &send),
                None => host(&net, inbox, &halt, &send),
            };
            let _ = send.send(News::Over(why));
        });
        Self {
            guest,
            stop,
            beats,
            news,
            last: (Beat::default(), Instant::now()),
            follow: Follow::default(),
        }
    }
    /// Tells the others about a change at once, and where the song is twice a second.
    pub fn tell(&mut self, mut beat: Beat) {
        let id = |b: &Beat| b.song.as_ref().map(|s| s.id.clone());
        let (old, at) = &self.last;
        let moved = at.elapsed().as_secs_f64() * if old.playing { old.speed } else { 0.0 };
        let same = id(old) == id(&beat)
            && old.playing == beat.playing
            && (old.speed, old.semitones) == (beat.speed, beat.semitones)
            && (old.position + moved - beat.position).abs() < 0.3;
        if same && at.elapsed() < Duration::from_millis(500) {
            return;
        }
        beat.count = old.count + 1;
        self.last = (beat.clone(), Instant::now());
        let _ = self.beats.send(beat);
    }
}

fn host(
    net: &wifi::Net,
    beats: mpsc::Receiver<Beat>,
    stop: &AtomicBool,
    news: &mpsc::Sender<News>,
) -> String {
    let code = wifi::code();
    let Ok(door) = wifi::Door::open(net, wifi::PLAY, &code) else {
        return "Could not start. Check whether another app or copy of Nitrogen is in the way."
            .into();
    };
    let mut guests = Vec::<(TcpStream, String)>::new();
    let say = |guests: &[(TcpStream, String)]| {
        let names = guests.iter().map(|g| &g.1).collect::<Vec<_>>();
        let _ = news.send(News::Say(
            json!({"role": "host", "code": code, "people": names}),
        ));
    };
    say(&guests);
    let welcome = |mut to: TcpStream| -> std::io::Result<(TcpStream, String)> {
        // Short, because the others wait for their beats meanwhile.
        wifi::patient(&to, Duration::from_secs(2))?;
        match door.lock.take(&mut to, b"ask", 1024) {
            Ok(name) => {
                to.write_all(b"y")?;
                door.lock.put(&mut to, b"welcome", net.name.as_bytes())?;
                Ok((to, wifi::called(name)))
            }
            Err(e) => {
                to.write_all(b"n")?;
                Err(e)
            }
        }
    };
    while !stop.load(Relaxed) {
        if let Some(Ok(guest)) = door.next().map(&welcome) {
            guests.push(guest);
            say(&guests)
        }
        for beat in beats.try_iter() {
            let before = guests.len();
            let data = json!(beat).to_string();
            guests.retain_mut(|(to, _)| door.lock.put(to, b"beat", data.as_bytes()).is_ok());
            if guests.len() != before {
                say(&guests)
            }
        }
        sleep(Duration::from_millis(20))
    }
    String::new()
}
fn join(net: &wifi::Net, code: &str, stop: &AtomicBool, news: &mpsc::Sender<News>) -> String {
    let say = |v: Value| {
        let _ = news.send(News::Say(v));
    };
    say(json!({"role": "guest", "busy": true}));
    let meet = |from, lock: &wifi::Lock| {
        let mut s = wifi::enter(from, lock, &net.name)?;
        let lost = |_| wifi::Miss::Lost;
        wifi::patient(&s, Duration::from_secs(5)).map_err(lost)?;
        let name = wifi::called(lock.take(&mut s, b"welcome", 1024).map_err(lost)?);
        say(json!({"role": "guest", "name": name}));
        let mut count = 0;
        while !stop.load(Relaxed) {
            let data = lock.take(&mut s, b"beat", MOST);
            let at = Instant::now();
            let beat = data
                .ok()
                .and_then(|d| serde_json::from_slice::<Beat>(&d).ok());
            // Every beat counts up, so a recorded one cannot be played back.
            let Some(mut beat) = beat.filter(|b| b.count > count) else {
                return Ok(format!("{name} is no longer sharing."));
            };
            count = beat.count;
            beat.position = beat.position.clamp(0.0, 1e6);
            beat.speed = beat.speed.clamp(0.25, 2.0);
            // Another computer has no say in which files are opened here.
            for song in beat.song.iter_mut().chain(&mut beat.next) {
                song.travel()
            }
            let _ = news.send(News::Beat(Box::new(beat), at));
        }
        Ok(String::new())
    };
    wifi::seek(net, wifi::PLAY, code, stop, meet).unwrap_or_else(|why| why)
}

/// What a guest has to do next.
#[derive(Debug, PartialEq)]
pub enum Do {
    Nothing,
    Play,
    Pause,
    Resume,
    Seek(f64),
}
/// Keeps a guest where the deciding computer is.
pub struct Follow {
    pub beat: Option<(Beat, Instant)>,
    asked: Option<(String, Instant)>,
    /// Seconds that pass here between a jump and its first sound.
    lead: f64,
    jumps: u32,
    /// Measurements in a row that were close enough.
    calm: u32,
    settle: Instant,
    drifts: Vec<f64>,
    /// A little faster or slower than the song, to make up what a jump would be too much for.
    pub pace: f64,
}
impl Default for Follow {
    fn default() -> Self {
        Self {
            beat: None,
            asked: None,
            lead: 0.0,
            jumps: 0,
            calm: 0,
            settle: Instant::now(),
            drifts: vec![],
            pace: 1.0,
        }
    }
}
impl Follow {
    fn wait(&mut self, now: Instant, seconds: f64) {
        self.settle = now + Duration::from_secs_f64(seconds);
        self.drifts.clear();
        self.pace = 1.0
    }
    pub fn step(&mut self, now: Instant, id: Option<&str>, status: Status, position: f64) -> Do {
        let Some((beat, at)) = &self.beat else {
            return Do::Nothing;
        };
        let playing = status == Status::Playing;
        let Some(song) = &beat.song else {
            return if playing { Do::Pause } else { Do::Nothing };
        };
        if id != Some(&song.id) {
            let waits = |(asked, since): &(String, Instant)| {
                *asked == song.id && now.duration_since(*since) < Duration::from_secs(15)
            };
            if self.asked.as_ref().is_some_and(waits) {
                return Do::Nothing;
            }
            self.asked = Some((song.id.clone(), now));
            self.jumps = 0;
            self.wait(now, 0.5);
            return Do::Play;
        }
        let since = now.saturating_duration_since(*at).as_secs_f64();
        let target = beat.position
            + if beat.playing {
                since * beat.speed
            } else {
                0.0
            };
        match (beat.playing, status) {
            (false, Status::Playing) => return Do::Pause,
            (true, Status::Paused) => {
                self.wait(now, 0.5);
                return Do::Resume;
            }
            (true, Status::Playing) => {}
            _ => return Do::Nothing,
        }
        if now < self.settle {
            return Do::Nothing;
        }
        self.drifts.push(target - position);
        // The position moves in steps, so half a second of them makes one measurement.
        if self.drifts.len() < 15 {
            return Do::Nothing;
        }
        let drift = self.drifts.iter().sum::<f64>() / self.drifts.len() as f64;
        self.drifts.clear();
        if drift.abs() > FAR {
            if self.jumps > 0 {
                // The last jump landed late by this much, so the next one aims ahead.
                self.lead = (self.lead + drift).clamp(0.0, 5.0)
            }
            self.jumps += 1;
            self.calm = 0;
            // Each further try waits longer, so a slow connection does not only jump.
            let wait = 1.0 + f64::from(self.jumps.min(8));
            self.wait(now, wait);
            return Do::Seek(target + self.lead);
        }
        self.calm += 1;
        if self.calm == 20 {
            // The first jump into a song waits for the network. Later ones land much sooner.
            self.jumps = 0;
            self.lead = self.lead.min(0.3)
        }
        self.pace = if drift.abs() < CLOSE {
            1.0
        } else {
            1.0 + (drift * 0.5).clamp(-0.05, 0.05)
        };
        Do::Nothing
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use std::net::Ipv4Addr;

    fn song(id: &str) -> Song {
        Song {
            id: id.into(),
            title: id.into(),
            sources: vec![
                ("file".into(), "C:/x.mp3".into()),
                ("youtube".into(), "a".into()),
            ],
            cover: "file:///C:/x.jpg".into(),
            ..Default::default()
        }
    }
    /// A guest whose every jump and start takes most of a second, followed through three minutes.
    #[test]
    fn a_guest_catches_up_and_stays() {
        let start = Instant::now();
        let mut f = Follow::default();
        let (mut own, mut id, mut status) = (0.0, None, Status::Paused);
        let mut silent = 0.0;
        let mut jumps = 0;
        let mut apart = vec![];
        for i in 0..5400 {
            let t = i as f64 / 30.0;
            let now = start + Duration::from_secs_f64(t);
            // The host is 40 seconds in, pauses for a moment and then goes to another song.
            let paused = (60.0..65.0).contains(&t);
            let gone = if t < 60.0 { 0.0 } else { (t - 60.0).min(5.0) };
            let (name, at) = if t < 120.0 {
                ("a", 40.0 + t - gone)
            } else {
                ("b", t - 120.0)
            };
            if i % 15 == 0 || t == 120.0 {
                let beat = Beat {
                    song: Some(song(name)),
                    position: at,
                    playing: !paused,
                    speed: 1.0,
                    ..Default::default()
                };
                f.beat = Some((beat, now))
            }
            match f.step(now, id.as_deref(), status, own) {
                Do::Play => {
                    (id, own, status, silent) = (Some(name.to_owned()), 0.0, Status::Playing, 0.8)
                }
                Do::Seek(to) => {
                    (own, silent) = (to, 0.8);
                    jumps += 1
                }
                Do::Pause => status = Status::Paused,
                Do::Resume => status = Status::Playing,
                Do::Nothing => {}
            }
            if silent > 0.0 {
                silent -= 1.0 / 30.0
            } else if status == Status::Playing {
                own += f.pace / 30.0
            }
            if (20.0..60.0).contains(&t) || (75.0..120.0).contains(&t) || t > 140.0 {
                assert_eq!(id.as_deref(), Some(name));
                apart.push((at - own).abs())
            }
        }
        let worst = apart.iter().fold(0f64, |a, b| a.max(*b));
        assert!(worst < 0.08, "{worst} s apart after {jumps} jumps");
        assert!(jumps <= 5, "{jumps} jumps");
    }
    #[test]
    fn a_guest_needs_the_code_and_gets_no_paths() {
        let net = |name: &str| wifi::Net {
            name: name.into(),
            reach: vec![Ipv4Addr::LOCALHOST],
            own: vec![],
            port: 47211,
        };
        let wait = |t: &Together, test: &dyn Fn(&News) -> bool| {
            let end = Instant::now() + Duration::from_secs(20);
            while Instant::now() < end {
                match t.news.recv_timeout(Duration::from_millis(500)) {
                    Ok(news) if test(&news) => return news,
                    _ => {}
                }
            }
            panic!("no answer")
        };
        let mut host = Together::start(net("Desk"), None);
        let News::Say(shown) = wait(&host, &|n| matches!(n, News::Say(_))) else {
            unreachable!()
        };
        let code = shown["code"].as_str().unwrap().to_owned();
        let wrong = Together::start(net("X"), Some("00000000".into()));
        let over = wait(&wrong, &|n| matches!(n, News::Over(_)));
        assert!(matches!(over, News::Over(why) if why.contains("does not match")));

        let guest = Together::start(net("Laptop"), Some(code));
        wait(
            &host,
            &|n| matches!(n, News::Say(v) if v["people"][0] == "Laptop"),
        );
        host.tell(Beat {
            song: Some(song("a")),
            position: 12.0,
            playing: true,
            speed: 1.0,
            ..Default::default()
        });
        let News::Beat(beat, _) = wait(&guest, &|n| matches!(n, News::Beat(..))) else {
            unreachable!()
        };
        let got = beat.song.unwrap();
        assert_eq!((beat.position, got.id.as_str()), (12.0, "a"));
        assert_eq!(got.sources, [("youtube".to_owned(), "a".to_owned())]);
        assert!(got.cover.is_empty());
        drop(host);
        let over = wait(&guest, &|n| matches!(n, News::Over(_)));
        assert!(matches!(over, News::Over(why) if why.contains("Desk")));
    }
}
