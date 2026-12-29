//! What was listened to on this computer. One line per listen in `plays.jsonl`, never sent anywhere.
use super::{library::Song, Value};
use serde::{Deserialize, Serialize};
use serde_json::json;
use std::{
    collections::{BTreeSet, HashMap, HashSet},
    fs, io,
    io::Write,
    path::PathBuf,
    time::{Instant, SystemTime, UNIX_EPOCH},
};

#[derive(Clone, Serialize, Deserialize)]
pub struct Play {
    pub at: u64,
    pub secs: u32,
    pub song: Song,
}
pub struct Plays {
    file: PathBuf,
    pub all: Vec<Play>,
    now: Option<(Song, f64)>,
    seen: Instant,
    last: f64,
}
pub fn unix() -> u64 {
    SystemTime::now()
        .duration_since(UNIX_EPOCH)
        .map_or(0, |d| d.as_secs())
}
impl Plays {
    pub fn open(file: PathBuf) -> Self {
        // A line cut short by a crash is skipped. Every other line stays.
        let all = fs::read_to_string(&file)
            .unwrap_or_default()
            .lines()
            .filter_map(|l| serde_json::from_str(l).ok())
            .collect();
        Self {
            file,
            all,
            now: None,
            seen: Instant::now(),
            last: 0.0,
        }
    }
    /// Follows the player and returns true when a listen was added.
    pub fn follow(&mut self, song: Option<&Song>, playing: bool, position: f64) -> bool {
        let step = self.seen.elapsed().as_secs_f64().min(1.0);
        self.seen = Instant::now();
        let same = match (&self.now, song) {
            // A repeated song starts over. Seeking back a little does not count.
            (Some((old, heard)), Some(new)) => {
                old.id == new.id && !(position < 3.0 && self.last > 60.0 && *heard > 60.0)
            }
            (None, None) => true,
            _ => false,
        };
        self.last = position;
        let mut added = false;
        if !same {
            added = self.finish();
            self.now = song.map(|s| (s.clone(), 0.0));
        }
        if let (Some((_, heard)), true) = (&mut self.now, playing) {
            *heard += step;
        }
        added
    }
    /// Half a minute or half of a short song counts as a listen.
    pub fn finish(&mut self) -> bool {
        let Some((mut song, heard)) = self.now.take() else {
            return false;
        };
        let half = song.duration.map_or(30.0, |ms| ms as f64 / 2000.0);
        if heard < half.min(30.0) || heard < 5.0 {
            return false;
        }
        song.sources.clear();
        song.why = None;
        let play = Play {
            at: unix().saturating_sub(heard as u64),
            secs: heard as u32,
            song,
        };
        if let Err(e) = self.append(&play) {
            eprintln!("Could not note a listen: {e}");
        }
        self.all.push(play);
        true
    }
    fn append(&self, play: &Play) -> io::Result<()> {
        let mut line = serde_json::to_string(play)?;
        line.push('\n');
        let mut file = fs::OpenOptions::new()
            .create(true)
            .append(true)
            .open(&self.file)?;
        file.write_all(line.as_bytes())
    }
    pub fn last_played(&self) -> HashMap<&str, u64> {
        self.all
            .iter()
            .map(|p| (p.song.id.as_str(), p.at))
            .collect()
    }
    /// Songs by number of listens since a moment, most played first.
    pub fn top(&self, since: u64, count: usize) -> Vec<(Song, usize, u64)> {
        let mut found = HashMap::<&str, (usize, usize, u64)>::new();
        for (i, p) in self.all.iter().enumerate().filter(|(_, p)| p.at >= since) {
            let entry = found.entry(&p.song.id).or_insert((i, 0, 0));
            entry.0 = i;
            entry.1 += 1;
            entry.2 += p.secs as u64;
        }
        let mut list = found.into_values().collect::<Vec<_>>();
        list.sort_by_key(|(i, n, secs)| std::cmp::Reverse((*n, *secs, *i)));
        list.truncate(count);
        list.into_iter()
            .map(|(i, n, secs)| (self.all[i].song.clone(), n, secs))
            .collect()
    }
    /// `offset` is the local time difference to UTC in seconds.
    pub fn recap(&self, since: u64, offset: i64) -> Value {
        let mut artists = HashMap::<String, (String, usize, u64, String)>::new();
        let (mut secs, mut count) = (0, 0);
        let mut hours = [0u64; 24];
        let mut days = HashSet::new();
        for p in self.all.iter().filter(|p| p.at >= since) {
            let local = p.at.saturating_add_signed(offset);
            hours[(local / 3600 % 24) as usize] += p.secs as u64;
            days.insert(local / 86_400);
            secs += p.secs as u64;
            count += 1;
            let name = lead(&p.song.artist);
            let a = artists
                .entry(name.to_lowercase())
                .or_insert_with(|| (name.to_owned(), 0, 0, String::new()));
            a.1 += 1;
            a.2 += p.secs as u64;
            if !p.song.cover.is_empty() {
                a.3 = p.song.cover.clone();
            }
        }
        let new = artists.len();
        let mut artists = artists.into_values().collect::<Vec<_>>();
        artists.sort_by(|a, b| b.2.cmp(&a.2).then_with(|| a.0.cmp(&b.0)));
        let badges = self.badges(offset);
        // Consecutive days up to today, or up to yesterday before the first song of the day.
        let today = unix().saturating_add_signed(offset) / 86_400;
        let start = if days.contains(&today) {
            today
        } else {
            today - 1
        };
        let streak = (0..).take_while(|n| days.contains(&(start - n))).count();
        json!({
            "secs": secs, "plays": count, "days": days.len(), "streak": streak, "artistCount": new, "badges": badges,
            "hours": hours, "first": self.all.first().map(|p| p.at),
            "songs": self.top(since, 10).into_iter().map(|(song, plays, secs)| json!({"song": song, "plays": plays, "secs": secs})).collect::<Vec<_>>(),
            "artists": artists.into_iter().take(10).map(|(name, plays, secs, cover)| json!({"name": name, "plays": plays, "secs": secs, "cover": cover})).collect::<Vec<_>>(),
        })
    }
}
impl Plays {
    /// Every award with how far the listener is, over all time. The order is the one they are shown in.
    pub fn badges(&self, offset: i64) -> Value {
        let mut songs = HashMap::<&str, u64>::new();
        let (mut artists, mut days) = (HashSet::new(), BTreeSet::new());
        let (mut secs, mut night, mut morning) = (0, 0, 0);
        for p in &self.all {
            let local = p.at.saturating_add_signed(offset);
            *songs.entry(&p.song.id).or_default() += 1;
            artists.insert(lead(&p.song.artist).to_lowercase());
            days.insert(local / 86_400);
            secs += p.secs as u64;
            match local / 3600 % 24 {
                0..=4 => night += 1,
                5..=7 => morning += 1,
                _ => {}
            }
        }
        // The longest run of days in a row, ever.
        let (mut best, mut run, mut last) = (0, 0, None);
        for day in days {
            run = if last == Some(day - 1) { run + 1 } else { 1 };
            best = best.max(run);
            last = Some(day)
        }
        let most = songs.values().max().copied().unwrap_or_default();
        let plays = self.all.len() as u64;
        let new = artists.len() as u64;
        let list = [
            ("First song", "Listen to a song", "music", plays, 1),
            (
                "Three in a row",
                "Listen on 3 days in a row",
                "flame",
                best,
                3,
            ),
            ("One week", "Listen on 7 days in a row", "flame", best, 7),
            ("One month", "Listen on 30 days in a row", "flame", best, 30),
            (
                "Hundred songs",
                "Listen to 100 songs",
                "list-music",
                plays,
                100,
            ),
            (
                "Thousand songs",
                "Listen to 1,000 songs",
                "list-music",
                plays,
                1000,
            ),
            (
                "Ten hours",
                "Listen for 10 hours",
                "headphones",
                secs / 3600,
                10,
            ),
            (
                "Hundred hours",
                "Listen for 100 hours",
                "headphones",
                secs / 3600,
                100,
            ),
            ("Explorer", "Listen to 50 artists", "waypoints", new, 50),
            (
                "On repeat",
                "Listen to one song 25 times",
                "repeat-1",
                most,
                25,
            ),
            (
                "Night owl",
                "20 songs between midnight and 5 AM",
                "moon",
                night,
                20,
            ),
            (
                "Early bird",
                "20 songs between 5 and 8 AM",
                "sunrise",
                morning,
                20,
            ),
        ];
        list.iter()
            .map(|(name, what, glyph, have, want)| {
                json!({"name": name, "what": what, "glyph": glyph, "have": have.min(want), "want": want})
            })
            .collect()
    }
    /// The badge that the newest listen earned, if it did.
    pub fn earned(&mut self, offset: i64) -> Option<String> {
        let done = |badges: &Value| {
            let all = badges.as_array().into_iter().flatten();
            let done = all.filter(|b| b["have"] == b["want"]);
            done.filter_map(|b| b["name"].as_str().map(str::to_owned))
                .collect::<Vec<_>>()
        };
        let now = done(&self.badges(offset));
        let newest = self.all.pop()?;
        let before = done(&self.badges(offset));
        self.all.push(newest);
        now.into_iter().find(|b| !before.contains(b))
    }
}
/// The first of several credited artists.
pub fn lead(artist: &str) -> &str {
    let low = artist.to_lowercase();
    // Lowercase can change the length of a few letters, so cut only at a valid place.
    let at = [", ", " & ", " feat", " ft.", " x "]
        .iter()
        .filter_map(|s| low.find(s))
        .min();
    at.and_then(|i| artist.get(..i))
        .map(str::trim)
        .filter(|s| !s.is_empty())
        .unwrap_or(artist)
}

#[cfg(test)]
mod tests {
    use super::*;
    fn song(id: &str, artist: &str) -> Song {
        Song {
            id: id.into(),
            title: id.into(),
            artist: artist.into(),
            duration: Some(200_000),
            ..Default::default()
        }
    }
    #[test]
    fn listens_survive_a_restart_and_a_torn_line() {
        let dir = tempfile::tempdir().unwrap();
        let file = dir.path().join("plays.jsonl");
        let mut plays = Plays::open(file.clone());
        plays.follow(Some(&song("a", "X & Y")), true, 0.0);
        plays.now.as_mut().unwrap().1 = 90.0;
        assert!(plays.follow(Some(&song("b", "X")), true, 0.0));
        // Skipped after two seconds, so it is not a listen.
        plays.now.as_mut().unwrap().1 = 2.0;
        assert!(!plays.follow(Some(&song("a", "X & Y")), true, 0.0));
        plays.now.as_mut().unwrap().1 = 100.0;
        plays.last = 199.0;
        // The same song from the start again is a second listen.
        assert!(plays.follow(Some(&song("a", "X & Y")), true, 0.5));
        fs::OpenOptions::new()
            .append(true)
            .open(&file)
            .unwrap()
            .write_all(b"{\"at\":12,\"se")
            .unwrap();
        let again = Plays::open(file);
        assert_eq!(again.all.len(), 2);
        let recap = again.recap(0, 3600);
        assert_eq!(recap["plays"], 2);
        assert_eq!(recap["songs"][0]["plays"], 2);
        assert_eq!(recap["artists"][0]["name"], "X");
        assert_eq!(recap["streak"], 1);
        assert_eq!(again.recap(unix() + 60, 0)["plays"], 0);
    }
    #[test]
    fn badges_are_earned_once() {
        let dir = tempfile::tempdir().unwrap();
        let mut plays = Plays::open(dir.path().join("plays.jsonl"));
        let mut listen = |day: u64, hour: u64| {
            plays.all.push(Play {
                at: day * 86_400 + hour * 3600,
                secs: 200,
                song: song("a", "X"),
            });
            plays.earned(3600)
        };
        assert_eq!(listen(100, 12).as_deref(), Some("First song"));
        assert_eq!(listen(100, 13), None);
        // An hour east of Greenwich this is already the next day.
        assert_eq!(listen(100, 23), None);
        assert_eq!(listen(102, 12).as_deref(), Some("Three in a row"));
        assert_eq!(listen(104, 12), None);
        assert_eq!(listen(105, 12), None);
        assert_eq!(listen(106, 12), None);
        let night = plays.badges(3600)[10]["have"].clone();
        assert_eq!(night, 1);
    }
    #[test]
    fn lead_artist() {
        assert_eq!(lead("Daft Punk feat. Pharrell"), "Daft Punk");
        assert_eq!(lead("A, B & C"), "A");
        assert_eq!(lead("İx & Y"), lead("İx & Y"));
        assert_eq!(lead("The xx"), "The xx");
    }
}
