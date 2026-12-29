use super::{
    deck::{spread, Rng},
    json,
    plays::{lead, unix, Plays},
    sources, thread, transfer, wifi, Events, PathBuf, Player, Value,
};
use glyph_framework::{
    image_url, Artist, ArtistPage, Hit, ImageSize, Lookup, ProviderError, Source,
};
use serde::{Deserialize, Serialize};
use std::{
    collections::{BTreeMap, HashMap, HashSet},
    fs, io,
    path::Path,
    sync::{
        atomic::{AtomicBool, Ordering::Relaxed},
        mpsc, Arc,
    },
    time::Duration,
};

#[derive(Clone, Debug, Serialize, Deserialize, Default)]
pub struct Song {
    pub id: String,
    pub title: String,
    pub artist: String,
    pub album: String,
    pub cover: String,
    pub duration: Option<u64>,
    pub isrc: Option<String>,
    pub sources: Vec<(String, String)>,
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub why: Option<String>,
}
pub fn cover(url: &str) -> String {
    if url.starts_with("https://") {
        image_url(url, ImageSize::Medium)
    } else if url.starts_with("file:///") {
        // From inside of an audio file on this computer.
        url.into()
    } else {
        String::new()
    }
}
impl From<&Hit> for Song {
    fn from(h: &Hit) -> Self {
        Self {
            id: format!("{}\u{1f}{}", h.artist.trim(), h.title.trim()).to_lowercase(),
            title: h.title.clone(),
            artist: h.artist.clone(),
            album: h.album.clone().unwrap_or_default(),
            cover: h.cover_url.as_deref().map(cover).unwrap_or_default(),
            duration: h.duration_ms,
            isrc: h.isrc.clone(),
            sources: h
                .sources
                .iter()
                .map(|s| (s.provider.clone(), s.track_id.clone()))
                .collect(),
            why: None,
        }
    }
}
/// A song's own speed, pitch and sound. The rest is the same for all songs.
#[derive(Clone, Copy, Debug, PartialEq, Serialize, Deserialize)]
pub struct Tuned {
    pub rate: f32,
    pub pitch: f32,
    pub reverb: f32,
    pub vinyl: bool,
}
impl Tuned {
    pub fn over(self, usual: rodio::Tune) -> rodio::Tune {
        rodio::Tune {
            speed: self.rate.clamp(0.5, 2.0),
            semitones: self.pitch,
            reverb: self.reverb,
            vinyl: self.vinyl,
            ..usual
        }
    }
}
fn compact_fans(n: u64) -> String {
    if n >= 1_000_000 {
        format!("{:.1}m", n as f64 / 1_000_000.0)
    } else if n >= 1_000 {
        format!("{:.1}k", n as f64 / 1_000.0)
    } else {
        n.to_string()
    }
}
impl Song {
    /// Without what only means something on this computer.
    pub fn travel(&mut self) {
        if !self.cover.starts_with("https://") {
            self.cover.clear()
        }
        self.sources.retain(|(from, _)| from != sources::FILE)
    }
    pub fn hit(&self) -> Hit {
        Hit {
            artist: self.artist.clone(),
            title: self.title.clone(),
            album: (!self.album.is_empty()).then(|| self.album.clone()),
            cover_url: (!self.cover.is_empty()).then(|| self.cover.clone()),
            isrc: self.isrc.clone(),
            duration_ms: self.duration,
            sources: self
                .sources
                .iter()
                .map(|(provider, track_id)| Source {
                    provider: provider.clone(),
                    track_id: track_id.clone(),
                })
                .collect(),
        }
    }
}
pub fn songs(h: &[Hit]) -> Vec<Song> {
    h.iter().map(Song::from).collect()
}
#[derive(Clone, Debug, Serialize, Deserialize, Default)]
pub struct Session {
    pub queue: Vec<Song>,
    pub index: usize,
    pub position: f64,
    pub volume: f32,
}
impl Session {
    pub fn load(file: &Path) -> Option<Self> {
        let data = fs::read(file).ok()?;
        let session: Self = serde_json::from_slice(&data).ok()?;
        (!session.queue.is_empty()).then_some(session)
    }
    pub fn save(&self, file: &Path) -> io::Result<()> {
        let dir = file
            .parent()
            .ok_or_else(|| io::Error::other("Missing directory"))?;
        fs::create_dir_all(dir)?;
        let mut temp = tempfile::NamedTempFile::new_in(dir)?;
        serde_json::to_writer(&mut temp, self)?;
        temp.as_file().sync_all()?;
        temp.persist(file).map_err(|e| e.error)?;
        Ok(())
    }
}
#[derive(Clone, Serialize, Deserialize, Default)]
struct Collection {
    key: String,
    name: String,
    songs: Vec<Song>,
    all: Vec<Song>,
    #[serde(default, skip_serializing_if = "String::is_empty")]
    folder: String,
    /// `scene:4` for a dotted scene or the address of a picture in the data folder.
    #[serde(default, skip_serializing_if = "String::is_empty")]
    cover: String,
    /// A smart playlist keeps this rule. Its songs are found again every time.
    #[serde(default, skip_serializing_if = "String::is_empty")]
    rule: String,
}
#[derive(Clone, Serialize, Deserialize, Default)]
struct Mark {
    song: Song,
    at: f64,
}
#[derive(Clone, Serialize, Deserialize, Default)]
struct Library {
    version: u32,
    likes: Vec<Song>,
    albums: Vec<Collection>,
    recent: Vec<Song>,
    lists: Vec<Collection>,
    serial: u64,
    #[serde(default)]
    pins: Vec<String>,
    /// Songs that recommendations leave out.
    #[serde(default)]
    hidden: Vec<Song>,
    #[serde(default)]
    marks: Vec<Mark>,
    /// When a song was liked. Songs liked before 1.1 have no entry.
    #[serde(default)]
    liked: BTreeMap<String, u64>,
    /// Songs that open with a speed and sound of their own.
    #[serde(default)]
    tunes: BTreeMap<String, Tuned>,
}
const DAY: u64 = 86_400;
/// The songs of a smart playlist.
fn smart(rule: &str, db: &Library, plays: &Plays) -> Vec<Song> {
    let now = unix();
    match rule {
        "month" => {
            let since = now.saturating_sub(30 * DAY);
            let mut found = db
                .likes
                .iter()
                .filter_map(|s| Some((*db.liked.get(&s.id).filter(|t| **t >= since)?, s)))
                .collect::<Vec<_>>();
            found.sort_by_key(|(at, _)| std::cmp::Reverse(*at));
            found.into_iter().map(|(_, s)| s.clone()).collect()
        }
        "forgotten" => {
            let last = plays.last_played();
            let recent = db.recent.iter().map(|s| &s.id).collect::<HashSet<_>>();
            let old = |s: &&Song| match last.get(s.id.as_str()) {
                Some(at) => *at < now.saturating_sub(30 * DAY),
                None => !recent.contains(&s.id),
            };
            db.likes.iter().filter(old).take(100).cloned().collect()
        }
        "most" | "week" => {
            let since = if rule == "week" {
                now.saturating_sub(7 * DAY)
            } else {
                0
            };
            plays.top(since, 50).into_iter().map(|(s, ..)| s).collect()
        }
        _ => vec![],
    }
}
/// Two entries of one recording: the same title without "feat." or "Remastered" notes by the same lead artist.
/// Live takes, remixes and other versions stay separate.
fn same_recording(s: &Song) -> String {
    let note = |t: &str| {
        [
            "feat", "ft.", "with ", "remaster", "official", "explicit", "audio", "lyric", "video",
        ]
        .iter()
        .any(|w| t.contains(w))
    };
    let mut title = String::new();
    let low = s.title.to_lowercase();
    let mut rest = low.as_str();
    while let Some(open) = rest.find(['(', '[']) {
        title.push_str(&rest[..open]);
        let end = rest[open..]
            .find([')', ']'])
            .map_or(rest.len(), |i| open + i + 1);
        if !note(&rest[open..end]) {
            title.push_str(&rest[open..end])
        }
        rest = &rest[end..];
    }
    title.push_str(rest);
    if let Some((name, tail)) = title.rsplit_once(" - ") {
        if note(tail) {
            title = name.to_owned()
        }
    }
    let words = title.split_whitespace().collect::<Vec<_>>().join(" ");
    format!("{}\u{1f}{words}", lead(&s.artist).to_lowercase())
}
fn twins(list: &[Song]) -> Vec<(Song, Vec<Song>)> {
    let mut groups = Vec::<(Song, Vec<Song>)>::new();
    let mut known = HashMap::<String, usize>::new();
    for s in list {
        let key = same_recording(s);
        match known.get(&key) {
            Some(&i)
                if groups[i]
                    .0
                    .duration
                    .zip(s.duration)
                    .is_none_or(|(a, b)| a.abs_diff(b) <= 5000) =>
            {
                groups[i].1.push(s.clone())
            }
            Some(_) => {}
            None => {
                known.insert(key, groups.len());
                groups.push((s.clone(), vec![]))
            }
        }
    }
    groups.retain(|g| !g.1.is_empty());
    groups
}
/// Puts one item somewhere else and lets the others close the gap.
fn relocate<T>(items: &mut Vec<T>, from: usize, to: usize) {
    if from < items.len() && to < items.len() {
        let item = items.remove(from);
        items.insert(to, item)
    }
}
fn toggle(list: &mut Vec<Song>, s: Song) {
    if let Some(i) = list.iter().position(|x| x.id == s.id) {
        list.remove(i);
    } else {
        list.push(s)
    }
}
impl Library {
    /// Queue for a single started song: the song first, then tracks from the same
    /// saved album, likes, other saved albums, recent songs and current search results.
    pub fn queue_for(&self, seed: &Song, search: &[Song]) -> Vec<Song> {
        let mut out = vec![seed.clone()];
        let mut seen = std::collections::HashSet::new();
        seen.insert(seed.id.clone());
        let mut add = |list: &mut Vec<Song>, item: &Song| {
            if list.len() < 30 && seen.insert(item.id.clone()) {
                list.push(item.clone());
            }
        };
        for album in self.albums.iter().filter(|a| {
            a.songs.iter().any(|s| s.id == seed.id) || a.all.iter().any(|s| s.id == seed.id)
        }) {
            let tracks = if album.all.is_empty() {
                &album.songs
            } else {
                &album.all
            };
            for s in tracks {
                add(&mut out, s);
            }
        }
        for s in &self.likes {
            add(&mut out, s);
        }
        for album in self.albums.iter().rev() {
            for s in &album.songs {
                add(&mut out, s);
            }
        }
        for s in &self.recent {
            add(&mut out, s);
        }
        for s in search {
            add(&mut out, s);
        }
        out
    }
    fn read(file: &Path) -> io::Result<Self> {
        match fs::read(file) {
            Ok(data) => {
                let lib: Self = serde_json::from_slice(&data)?;
                if lib.version != 1 {
                    return Err(io::Error::other("Unsupported library version"));
                }
                Ok(lib)
            }
            Err(e) if e.kind() == io::ErrorKind::NotFound => Ok(Self {
                version: 1,
                ..Self::default()
            }),
            Err(e) => Err(e),
        }
    }
    fn save(&self, file: &Path) -> io::Result<()> {
        let dir = file
            .parent()
            .ok_or_else(|| io::Error::other("Missing directory"))?;
        fs::create_dir_all(dir)?;
        let mut temp = tempfile::NamedTempFile::new_in(dir)?;
        serde_json::to_writer(&mut temp, self)?;
        temp.as_file().sync_all()?;
        temp.persist(file).map_err(|e| e.error)?;
        #[cfg(unix)]
        fs::File::open(dir)?.sync_all()?;
        Ok(())
    }
    fn alb(&mut self, s: Song) -> bool {
        if let Some(a) = self
            .albums
            .iter_mut()
            .find(|a| a.songs.iter().any(|x| x.id == s.id))
        {
            a.songs.retain(|x| x.id != s.id);
            self.albums.retain(|a| !a.songs.is_empty());
            return false;
        }
        if let Some(a) = self
            .albums
            .iter_mut()
            .find(|a| a.all.iter().any(|x| matches_song(&s, x)) && a.name == s.album)
        {
            a.songs.push(s);
            return false;
        }
        self.albums.push(Collection {
            key: format!("solo:{}", s.id),
            name: s.title.clone(),
            songs: vec![s],
            ..Default::default()
        });
        true
    }
    fn resolve(&mut self, id: &str, mut verified: Collection) {
        let Some(i) = self
            .albums
            .iter()
            .position(|a| a.key == format!("solo:{id}"))
        else {
            return;
        };
        let solo = self.albums.remove(i);
        if let Some(a) = self.albums.iter_mut().find(|a| a.key == verified.key) {
            a.songs.extend(solo.songs)
        } else {
            verified.songs = solo.songs;
            self.albums.insert(i, verified)
        }
    }
    /// Files transferred music and describes where each list went.
    fn receive(&mut self, lists: Vec<transfer::List>, to_likes: bool) -> Vec<Value> {
        let mut done = vec![];
        for mut list in lists {
            let mut seen = HashSet::new();
            list.songs.retain(|s| seen.insert(s.id.clone()));
            let count = list.songs.len();
            let mut key = Value::Null;
            let kind = if to_likes || list.likes {
                let known = self
                    .likes
                    .iter()
                    .map(|s| s.id.clone())
                    .collect::<HashSet<_>>();
                list.songs.retain(|s| !known.contains(&s.id));
                self.likes.extend(list.songs);
                "likes"
            } else if let Some(release) = list.key.clone().filter(|_| list.album) {
                key = json!(release);
                // The whole release replaces songs that were waiting on their own.
                self.albums.retain(|a| {
                    !a.key.starts_with("solo:") || !a.songs.iter().all(|s| seen.contains(&s.id))
                });
                if let Some(a) = self.albums.iter_mut().find(|a| a.key == release) {
                    list.songs.retain(|s| !a.songs.iter().any(|x| x.id == s.id));
                    a.songs.extend(list.songs)
                } else {
                    self.albums.push(Collection {
                        key: release,
                        name: list.name.clone(),
                        all: list.songs.clone(),
                        songs: list.songs,
                        ..Default::default()
                    })
                }
                "album"
            } else {
                let own = list.key.unwrap_or_else(|| {
                    self.serial += 1;
                    self.serial.to_string()
                });
                key = json!(own);
                if list.name.is_empty() {
                    list.name = "Transferred playlist".into()
                }
                // A playlist that was copied before only gains the songs it lacks.
                if let Some(old) = self.lists.iter_mut().find(|l| l.key == own) {
                    list.songs
                        .retain(|s| !old.songs.iter().any(|x| x.id == s.id));
                    old.songs.extend(list.songs);
                    list.name = old.name.clone()
                } else {
                    self.lists.push(Collection {
                        key: own,
                        name: list.name.chars().take(100).collect(),
                        songs: list.songs,
                        ..Default::default()
                    })
                }
                "playlist"
            };
            done.push(
                json!({"kind":kind,"key":key,"name":list.name,"count":count,"note":list.note}),
            )
        }
        done
    }
    fn is_empty(&self) -> bool {
        self.likes.is_empty() && self.albums.is_empty() && self.lists.is_empty()
    }
    /// The music another computer gets. What was played, hidden or bookmarked here stays here.
    fn share(&self) -> Self {
        let mut own = Self {
            version: 1,
            likes: self.likes.clone(),
            liked: self.liked.clone(),
            albums: self.albums.clone(),
            lists: self.lists.clone(),
            ..Self::default()
        };
        own.drop_files();
        own
    }
    /// Chosen pictures and songs are files on one computer. Only drawn covers and web addresses can travel.
    fn drop_files(&mut self) {
        let groups = self.albums.iter_mut().chain(&mut self.lists);
        for c in groups {
            if !c.cover.starts_with("scene:") {
                c.cover.clear()
            }
            c.songs.iter_mut().chain(&mut c.all).for_each(Song::travel)
        }
        self.likes.iter_mut().for_each(Song::travel)
    }
    /// Adds the music of another computer. Nothing is removed, and a second time adds only what is new.
    fn join(&mut self, mut other: Self) -> Vec<Value> {
        other.drop_files();
        let mut done = vec![];
        let mut say = |kind: &str, key: &str, name: &str, count: usize| {
            done.push(json!({"kind":kind,"key":key,"name":name,"count":count,"note":""}))
        };
        fn add(to: &mut Vec<Song>, from: Vec<Song>) {
            let mut known = to.iter().map(|s| s.id.clone()).collect::<HashSet<_>>();
            to.extend(from.into_iter().filter(|s| known.insert(s.id.clone())))
        }
        if !other.likes.is_empty() {
            say("likes", "", "Liked Songs", other.likes.len());
            let known = self
                .likes
                .iter()
                .map(|s| s.id.clone())
                .collect::<HashSet<_>>();
            other.liked.retain(|id, _| !known.contains(id));
            self.liked.append(&mut other.liked);
            add(&mut self.likes, other.likes)
        }
        // Keys of playlists only mean something on their own computer, so the name decides.
        let mut taken = HashSet::new();
        for list in other.lists {
            let count = list.songs.len();
            let same = self.lists.iter_mut().find(|l| {
                l.rule == list.rule
                    && (l.name == list.name || !l.rule.is_empty())
                    && !taken.contains(&l.key)
            });
            let key = if let Some(own) = same {
                add(&mut own.songs, list.songs);
                own.key.clone()
            } else {
                self.serial += 1;
                let key = self.serial.to_string();
                self.lists.push(Collection {
                    key: key.clone(),
                    ..list.clone()
                });
                key
            };
            if list.rule.is_empty() {
                say("playlist", &key, &list.name, count)
            }
            taken.insert(key);
        }
        for album in other.albums {
            let (name, count) = (album.name.clone(), album.songs.len());
            let mut key = album.key.clone();
            if key.starts_with("solo:") {
                for s in album.songs {
                    let holds = |a: &Collection| a.songs.iter().any(|x| x.id == s.id);
                    if !self.albums.iter().any(holds) {
                        self.alb(s.clone());
                    }
                    let holder = self.albums.iter().find(|a| holds(a));
                    key = holder.map_or(key, |a| a.key.clone())
                }
            } else {
                // The verified release replaces songs that were waiting on their own.
                self.albums.retain(|a| {
                    !a.key.starts_with("solo:")
                        || !a
                            .songs
                            .iter()
                            .all(|s| album.songs.iter().any(|x| x.id == s.id))
                });
                match self.albums.iter_mut().find(|a| a.key == key) {
                    Some(own) => add(&mut own.songs, album.songs),
                    None => self.albums.push(album),
                }
            }
            say("album", &key, &name, count)
        }
        done
    }
}
fn matches_song(a: &Song, b: &Song) -> bool {
    a.id == b.id
        && match (&a.isrc, &b.isrc) {
            (Some(x), Some(y)) => x == y,
            _ => match (a.duration, b.duration) {
                (Some(x), Some(y)) => x.abs_diff(y) <= 2000,
                _ => !a.cover.is_empty() && a.cover == b.cover,
            },
        }
}
fn verify(p: &Player, s: &Song) -> Option<Collection> {
    if s.album.trim().is_empty() {
        return None;
    }
    let exact_release = |a: &&glyph_framework::Album| {
        !a.id.is_empty()
            && a.title.to_lowercase() == s.album.to_lowercase()
            && a.artist.to_lowercase() == s.artist.to_lowercase()
    };
    let mut candidates = p
        .find_albums(format!("{} {}", s.artist, s.album))
        .wait()
        .clone()
        .unwrap_or_default();
    if !candidates.iter().any(|a| exact_release(&a)) {
        candidates = p.artist(&s.artist).wait().clone().ok()??.albums;
    }
    let mut exact = candidates.iter().filter(exact_release);
    let album = exact.next()?;
    if exact.next().is_some() {
        return None;
    }
    let all = songs(&p.album_songs(album).wait().clone().ok()?);
    if all.iter().filter(|x| matches_song(s, x)).count() != 1 {
        return None;
    }
    Some(Collection {
        key: format!("{}:{}", album.provider, album.id),
        name: album.title.clone(),
        all,
        ..Default::default()
    })
}
/// Artist pages, all at once. The catalog takes fifty requests in five seconds and one page needs five,
/// so pages it turned away or sent half empty are asked for once more after a pause.
fn pages<A>(who: &[A], ask: impl Fn(&A) -> Lookup<Option<ArtistPage>>) -> Vec<Option<ArtistPage>> {
    let mut out = who.iter().map(|_| None).collect::<Vec<_>>();
    let mut open = (0..who.len()).collect::<Vec<_>>();
    for again in [false, true] {
        if again && !open.is_empty() {
            thread::sleep(Duration::from_millis(5200))
        }
        let asked = open.iter().map(|&i| ask(&who[i])).collect::<Vec<_>>();
        let mut left = vec![];
        for (&i, page) in open.iter().zip(&asked) {
            match page.wait() {
                Ok(page) => out[i] = page.clone(),
                Err(ProviderError::RetryAfter(_)) => left.push(i),
                Err(_) => {}
            }
            if out[i]
                .as_ref()
                .is_some_and(|p| p.top_songs.is_empty() || p.related.is_empty())
            {
                left.push(i)
            }
        }
        open = left
    }
    out
}
/// Songs around some artists: their own, then those of related artists. No artist follows itself.
fn gather(
    p: &Player,
    seeds: &[String],
    want: usize,
    skip: &HashSet<String>,
    rng: &mut Rng,
) -> Vec<Song> {
    let seeds = &seeds[..seeds.len().min(6)];
    // Four songs of each artist are theirs and each related artist adds up to three.
    let share = (want / seeds.len().max(1)).div_ceil(3).clamp(1, 8);
    let mut found = vec![];
    let mut related = vec![];
    let mut asked = HashSet::new();
    for page in pages(seeds, |a| p.artist(a.as_str())).iter().flatten() {
        let mut own = songs(&page.top_songs);
        own.truncate(10);
        rng.shuffle(&mut own);
        found.extend(own.into_iter().take(4));
        let mut near = page.related.iter().take(14).cloned().collect::<Vec<_>>();
        rng.shuffle(&mut near);
        near.retain(|a| asked.insert(a.id.clone()));
        related.extend(near.into_iter().take(share))
    }
    let near = pages(&related, |a: &Artist| {
        let a = a.clone();
        p.lookup(|sdk| async move { sdk.artist_page(&a).await.map(Some) })
    });
    for page in near.iter().flatten() {
        let mut top = songs(&page.top_songs);
        top.truncate(8);
        rng.shuffle(&mut top);
        found.extend(top.into_iter().take(3))
    }
    let mut seen = HashSet::new();
    found.retain(|s| !skip.contains(&s.id) && seen.insert(same_recording(s)));
    rng.shuffle(&mut found);
    found.truncate(want);
    let artists = found
        .iter()
        .map(|s| lead(&s.artist).to_lowercase())
        .collect::<Vec<_>>();
    let order = spread(&artists, None, rng);
    order.into_iter().map(|i| found[i].clone()).collect()
}
/// Results of background work. A transfer carries its stop flag, so a stopped one is ignored.
enum Done {
    Album(String, Option<Collection>),
    Progress(Arc<AtomicBool>, Value),
    Transfer(Arc<AtomicBool>, Vec<transfer::List>, Vec<String>, bool),
    Music(Arc<AtomicBool>, Library),
    Mix(usize, Mix, Vec<Song>),
}
/// What happens with the songs of a finished mix.
pub enum Mix {
    /// Starts it. A song radio opens with its own song.
    Play(String, Vec<Song>),
    /// Adds them to a queue that is about to end.
    Extend,
}
pub struct Store {
    file: PathBuf,
    pub plays: Plays,
    mixes: usize,
    db: Library,
    tx: Events,
    read_only: bool,
    resolved: mpsc::Receiver<Done>,
    send: mpsc::Sender<Done>,
    pending: Vec<String>,
    transfer: Option<Arc<AtomicBool>>,
    generation: Arc<std::sync::atomic::AtomicUsize>,
}
impl Store {
    pub fn open(file: PathBuf, tx: Events) -> Self {
        let (send, resolved) = mpsc::channel();
        let data = Library::read(&file);
        let read_only = data.is_err();
        let store = Self {
            plays: Plays::open(file.with_file_name("plays.jsonl")),
            mixes: 0,
            file,
            tx,
            db: data.unwrap_or_default(),
            read_only,
            resolved,
            send,
            pending: vec![],
            transfer: None,
            generation: Default::default(),
        };
        store.publish();
        if read_only {
            store.error("Could not read your library. Saving is disabled to protect it.")
        }
        store.event(
            "genres",
            serde_json::from_str(include_str!("genres.json")).unwrap(),
        );
        store
    }
    fn event(&self, k: &str, v: Value) {
        let _ = self.tx.send((k.into(), v));
    }
    pub fn error(&self, e: impl Into<String>) {
        self.event("notice", Value::String(e.into()))
    }
    pub fn publish(&self) {
        let mut shown = json!(self.db);
        for (i, list) in self
            .db
            .lists
            .iter()
            .enumerate()
            .filter(|(_, l)| !l.rule.is_empty())
        {
            shown["lists"][i]["songs"] = json!(smart(&list.rule, &self.db, &self.plays))
        }
        self.event("library", shown);
        self.event("pending", json!(self.pending))
    }
    fn commit(&mut self, next: Library) -> bool {
        if self.read_only || next.save(&self.file).is_err() {
            self.error("Could not save changes. Check the library folder and free space.");
            return false;
        }
        self.db = next;
        self.publish();
        true
    }
    /// Finds songs in the background. Only the newest request is used.
    pub fn mix(
        &mut self,
        p: &Player,
        what: Mix,
        seeds: Vec<String>,
        want: usize,
        mut skip: HashSet<String>,
        seed: Option<u64>,
    ) {
        self.mixes += 1;
        if let Mix::Play(name, _) = &what {
            self.event("mix", json!({"busy": true, "name": name}))
        }
        skip.extend(self.db.hidden.iter().map(|s| s.id.clone()));
        let (id, p, send) = (self.mixes, p.clone(), self.send.clone());
        thread::spawn(move || {
            let mut rng = seed.map_or_else(Rng::random, Rng::new);
            let found = gather(&p, &seeds, want, &skip, &mut rng);
            let _ = send.send(Done::Mix(id, what, found));
        });
    }
    /// The artists this listener comes back to, most played first, then likes and saved songs.
    fn favourites(&self, count: usize) -> Vec<String> {
        let mut out = vec![];
        let mut seen = HashSet::new();
        let played = self.plays.top(0, 60);
        let newest = self
            .db
            .likes
            .iter()
            .rev()
            .chain(self.db.albums.iter().rev().flat_map(|a| &a.songs));
        let lists = self.db.lists.iter().flat_map(|l| l.songs.iter().take(12));
        for s in played
            .iter()
            .map(|(s, ..)| s)
            .chain(newest)
            .chain(&self.db.recent)
            .chain(lists)
        {
            let name = lead(&s.artist);
            if out.len() < count && seen.insert(name.to_lowercase()) {
                out.push(name.to_owned())
            }
        }
        out
    }
    fn start_mix(&mut self, p: &Player, v: Value) {
        let text = |v: &Value| v.as_str().map(str::to_owned);
        let name = text(&v["name"]).unwrap_or_else(|| "Mix".into());
        let mut seeds = v["artists"]
            .as_array()
            .map(|a| a.iter().filter_map(text).collect::<Vec<_>>())
            .unwrap_or_default();
        let song = serde_json::from_value::<Song>(v["song"].clone()).ok();
        let mut skip = HashSet::new();
        let mut seed = None;
        if let Some(song) = &song {
            seeds = vec![lead(&song.artist).to_owned()];
            skip.insert(song.id.clone());
        }
        match v["kind"].as_str() {
            Some("daily") => {
                // The day chooses the artists and the order.
                let day = v["day"].as_u64().unwrap_or_default();
                let mut own = self.favourites(24);
                Rng::new(day).shuffle(&mut own);
                own.truncate(6);
                (seeds, seed) = (own, Some(day))
            }
            Some("surprise") => {
                let mut rng = Rng::random();
                rng.shuffle(&mut seeds);
                seeds.truncate(3);
                let mut own = self.favourites(20);
                rng.shuffle(&mut own);
                seeds.extend(own.into_iter().take(1));
                skip.extend(
                    self.db
                        .recent
                        .iter()
                        .chain(&self.db.likes)
                        .map(|s| s.id.clone()),
                )
            }
            Some("mood") => Rng::random().shuffle(&mut seeds),
            _ => {}
        }
        if seeds.is_empty() {
            return self.error("Like or play a few songs first. Mixes grow from them.");
        }
        let first = song.into_iter().collect();
        self.mix(p, Mix::Play(name, first), seeds, 30, skip, seed)
    }
    /// Keeps the music going when the last song of the queue is on.
    pub fn extend(&mut self, p: &Player, queue: &[Song]) {
        let mut seeds = vec![];
        for s in queue.iter().rev() {
            let name = lead(&s.artist).to_owned();
            if seeds.len() < 3 && !seeds.contains(&name) {
                seeds.push(name)
            }
        }
        let known = queue.iter().map(|s| s.id.clone()).collect();
        self.mix(p, Mix::Extend, seeds, 12, known, None)
    }
    /// The listener's artists, the artists near them and the links between.
    fn map(&self, p: &Player) {
        let own = self.favourites(9);
        let (p, tx) = (p.clone(), self.tx.clone());
        thread::spawn(move || {
            let found = pages(&own, |a| p.artist(a.as_str()));
            let found = found.iter().flatten().collect::<Vec<_>>();
            let mut nodes = Vec::<Value>::new();
            let mut at = HashMap::<String, usize>::new();
            let mut links = vec![];
            let mut add =
                |nodes: &mut Vec<Value>, name: &str, image: &Option<String>, own: bool| {
                    *at.entry(name.to_lowercase()).or_insert_with(|| {
                        nodes.push(json!({"name": name, "image": image, "own": own}));
                        nodes.len() - 1
                    })
                };
            for page in &found {
                add(&mut nodes, &page.artist.name, &page.artist.image_url, true);
            }
            for page in &found {
                let from = add(&mut nodes, &page.artist.name, &None, true);
                for near in page.related.iter().take(6) {
                    let to = add(&mut nodes, &near.name, &near.image_url, false);
                    if from != to && !links.contains(&json!([to, from])) {
                        links.push(json!([from, to]))
                    }
                }
            }
            let _ = tx.send((
                "map".into(),
                json!({"busy": false, "nodes": nodes, "links": links}),
            ));
        });
    }
    /// Replaces the library with a backup. The current one stays beside it as a second copy.
    fn restore(&mut self, file: &Path) {
        // A missing file would read as an empty library.
        let next = if file.is_file() {
            Library::read(file)
        } else {
            Err(io::ErrorKind::NotFound.into())
        };
        match next {
            Err(_) => self.error("This file is not a Nitrogen backup."),
            Ok(next) => {
                let spare = self.file.with_file_name("library-before-restore.json");
                if !self.read_only && self.db.save(&spare).is_err() {
                    return self.error(
                        "Could not keep a copy of your current library, so nothing was changed.",
                    );
                }
                let count = next.likes.len();
                if self.commit(next) {
                    self.error(format!("Library restored with {count} liked songs."))
                }
            }
        }
    }
    pub fn receive(&mut self, p: &Player) {
        while let Ok(done) = self.resolved.try_recv() {
            let current = |store: &Self, job: &Arc<AtomicBool>| {
                store.transfer.as_ref().is_some_and(|t| Arc::ptr_eq(t, job))
            };
            match done {
                Done::Album(id, result) => {
                    self.pending.retain(|x| x != &id);
                    if let Some(album) = result {
                        let mut db = self.db.clone();
                        db.resolve(&id, album);
                        self.commit(db);
                    } else {
                        self.publish()
                    }
                }
                Done::Mix(id, what, found) if id == self.mixes => match what {
                    Mix::Extend => found.iter().for_each(|s| p.enqueue(s.hit())),
                    Mix::Play(name, mut queue) => {
                        queue.extend(found);
                        let done = queue.len() > 1;
                        if done {
                            p.play_queue(queue.iter().map(Song::hit))
                        }
                        self.event("mix", json!({"busy": false, "name": name, "failed": !done, "count": queue.len()}))
                    }
                },
                Done::Progress(job, at) if current(self, &job) => {
                    if at["busy"] == false {
                        self.transfer = None
                    }
                    self.event("transfer", at)
                }
                Done::Transfer(job, lists, failed, to_likes) if current(self, &job) => {
                    let mut db = self.db.clone();
                    let done = db.receive(lists, to_likes);
                    self.arrived(db, done, failed)
                }
                Done::Music(job, music) if current(self, &job) => {
                    let mut db = self.db.clone();
                    let done = db.join(music);
                    self.arrived(db, done, vec![])
                }
                _ => {}
            }
        }
    }
    fn arrived(&mut self, db: Library, mut done: Vec<Value>, failed: Vec<String>) {
        self.transfer = None;
        if !done.is_empty() && !self.commit(db) {
            done.clear()
        }
        self.event(
            "transfer",
            json!({"busy":false,"done":done,"failed":failed}),
        )
    }
    /// Sends the library to another computer on this network, or takes one from there.
    fn start_wifi(&self, job: Arc<AtomicBool>, v: Value) {
        let send = self.send.clone();
        let net = wifi::Net::from(&v["net"]);
        let own = self.db.share();
        let sends = v["wifi"] == "send";
        thread::spawn(move || {
            let say = |at: Value| {
                let _ = send.send(Done::Progress(job.clone(), at));
            };
            let fail = |why: &str| say(json!({"busy":false,"done":[],"failed":[why]}));
            if sends {
                if own.is_empty() {
                    return fail("There is no music in your library to send yet.");
                }
                let code = wifi::code();
                say(json!({"busy":true,"step":"Ready to send","at":0,"of":0,"code":code}));
                match wifi::send(&net, &code, json!(own).to_string().as_bytes(), &job) {
                    Ok(name) => say(json!({"busy":false,"done":[],"failed":[],"sent":name})),
                    Err(why) => fail(&why),
                }
                return;
            }
            let step = |step: &str| say(json!({"busy":true,"step":step,"at":0,"of":0}));
            step("Looking for the other computer");
            let code = v["code"].as_str().unwrap_or_default();
            match wifi::receive(&net, code, &job, || step("Copying your music")) {
                Ok(data) => match serde_json::from_slice::<Library>(&data) {
                    Ok(music) if music.version == 1 => {
                        let _ = send.send(Done::Music(job.clone(), music));
                    }
                    _ => fail("The other computer has a different version of Nitrogen. Update both and try again."),
                },
                Err(why) => fail(&why),
            }
        });
    }
    /// Reads the pasted links or an app on this computer in the background. Nothing is saved until all of them are read.
    fn start_transfer(&mut self, p: &Player, v: Value) {
        if self.read_only {
            return self.error("Your library could not be read, so nothing can be added to it.");
        }
        if self.transfer.is_some() {
            return;
        }
        let job = Arc::new(AtomicBool::new(false));
        self.transfer = Some(job.clone());
        self.event(
            "transfer",
            json!({"busy":true,"step":"Getting ready","at":0,"of":0}),
        );
        if v["wifi"].is_string() {
            return self.start_wifi(job, v);
        }
        let (p, send) = (p.clone(), self.send.clone());
        let covers = self.file.with_file_name("covers");
        thread::spawn(move || {
            let say = |step: &str, at: usize, of: usize| {
                let _ = send.send(Done::Progress(
                    job.clone(),
                    json!({"busy":true,"step":step,"at":at,"of":of}),
                ));
            };
            if v["files"].is_array() {
                let (songs, bad) = sources::songs(&v["files"], &covers, &job, &say);
                let failed = match (songs.len(), bad) {
                    (0, 0) => vec!["There is no music in that place. Nitrogen plays MP3, M4A, AAC, FLAC, OGG and WAV files.".into()],
                    (_, 0) => vec![],
                    (_, 1) => vec!["One file could not be read.".into()],
                    (_, n) => vec![format!("{n} files could not be read.")],
                };
                let list = transfer::List {
                    key: Some("files".into()),
                    name: "My files".into(),
                    songs,
                    ..Default::default()
                };
                let lists = if list.songs.is_empty() {
                    vec![]
                } else {
                    vec![list]
                };
                let _ = send.send(Done::Transfer(job.clone(), lists, failed, false));
                return;
            }
            let to_likes = v["likes"] == true;
            let pasted = v["text"].as_str().unwrap_or_default();
            let (mut lists, failed) = match v["app"].as_str() {
                Some(app) => transfer::copy(&p, app, &job, &say),
                None => transfer::read(&p, pasted, &job, &say),
            };
            for list in lists
                .iter_mut()
                .filter(|l| l.album && l.key.is_none() && !to_likes)
            {
                // Only a verified release of the same length counts as this album.
                let same = list.songs.iter().take(3).find_map(|s| verify(&p, s));
                if let Some(found) = same.filter(|a| a.all.len() == list.songs.len()) {
                    list.key = Some(found.key);
                    list.songs = found.all;
                } else if list.note.is_empty() {
                    list.note =
                        "Saved as a playlist because the release could not be verified.".into()
                }
            }
            let _ = send.send(Done::Transfer(job.clone(), lists, failed, to_likes));
        });
    }
    pub fn played(&mut self, s: Song) {
        let mut db = self.db.clone();
        db.recent.retain(|x| x.id != s.id);
        db.recent.insert(0, s);
        db.recent.truncate(100);
        self.commit(db);
    }
    pub fn tune(&self, id: &str) -> Option<Tuned> {
        self.db.tunes.get(id).copied()
    }
    pub fn liked(&self, id: &str) -> bool {
        self.db.likes.iter().any(|s| s.id == id)
    }
    /// Starting one song still leaves Next and Shuffle material in the queue.
    pub fn queue_for(&self, seed: &Song, search: &[Song]) -> Vec<Song> {
        self.db.queue_for(seed, search)
    }
    pub fn command(&mut self, p: &Player, action: &str, v: Value) {
        if action == "discover" {
            return self.discover(p);
        }
        if action == "transfer" {
            return self.start_transfer(p, v);
        }
        if action == "apps" {
            let tx = self.tx.clone();
            thread::spawn(move || tx.send(("apps".into(), transfer::apps())));
            return;
        }
        match action {
            "mix" => return self.start_mix(p, v),
            "map" => return self.map(p),
            "recap" => {
                let since = v["since"].as_u64().unwrap_or_default();
                let data = self
                    .plays
                    .recap(since, v["offset"].as_i64().unwrap_or_default());
                return self.event("recap", data);
            }
            "backup" => {
                let file = Path::new(v.as_str().unwrap_or_default());
                return self.error(match self.db.save(file) {
                    Ok(()) if !self.read_only => "Backup saved. Keep the file somewhere safe.",
                    _ => "Could not save the backup there.",
                });
            }
            "restore" => return self.restore(Path::new(v.as_str().unwrap_or_default())),
            "duplicates" => {
                let mut found = vec![];
                let lists = self
                    .db
                    .lists
                    .iter()
                    .enumerate()
                    .filter(|(_, l)| l.rule.is_empty());
                let all = std::iter::once((-1, "Liked Songs", &self.db.likes));
                for (list, name, songs) in
                    all.chain(lists.map(|(i, l)| (i as i64, l.name.as_str(), &l.songs)))
                {
                    for (keep, extra) in twins(songs) {
                        found
                            .push(json!({"list": list, "name": name, "keep": keep, "extra": extra}))
                    }
                }
                return self.event("duplicates", json!(found));
            }
            _ => {}
        }
        if action == "transferStop" {
            if let Some(job) = self.transfer.take() {
                job.store(true, Relaxed)
            }
            return self.event("transfer", json!({"busy":false}));
        }
        if action == "albumFor" {
            let Ok(song) = serde_json::from_value::<Song>(v) else {
                return;
            };
            let (p, tx) = (p.clone(), self.tx.clone());
            thread::spawn(move || {
                let found = verify(&p, &song).map(|mut album| {
                    album.key = format!("found:{}", song.id);
                    album.songs.clear();
                    album
                });
                match found {
                    Some(album) => {
                        let _ = tx.send((
                            "foundAlbum".into(),
                            json!({"songId": song.id, "album": album}),
                        ));
                    }
                    None => {
                        let _ = tx.send((
                            "foundAlbum".into(),
                            json!({"songId": song.id, "album": null}),
                        ));
                        let _ = tx.send((
                            "notice".into(),
                            Value::String("Couldn't identify this song's album.".into()),
                        ));
                    }
                }
            });
            return;
        }
        let mut db = self.db.clone();
        let idx = v["index"].as_u64().unwrap_or(u64::MAX) as usize;
        let name = v["name"].as_str().unwrap_or("").trim();
        let picked = || serde_json::from_value::<Vec<Song>>(v["songs"].clone()).unwrap_or_default();
        match action {
            "like" | "alb" => {
                let Ok(song) = serde_json::from_value::<Song>(v) else {
                    return;
                };
                if action == "like" {
                    if db.likes.iter().any(|x| x.id == song.id) {
                        db.liked.remove(&song.id);
                    } else {
                        db.liked.insert(song.id.clone(), unix());
                    }
                    toggle(&mut db.likes, song)
                } else if db.alb(song.clone()) && !self.pending.contains(&song.id) {
                    self.pending.push(song.id.clone());
                    let (p, tx) = (p.clone(), self.send.clone());
                    thread::spawn(move || {
                        let result = verify(&p, &song);
                        let _ = tx.send(Done::Album(song.id, result));
                    });
                }
            }
            "create" if !name.is_empty() => {
                db.serial += 1;
                let mut seen = HashSet::new();
                let mut songs = picked();
                songs.extend(serde_json::from_value::<Song>(v["song"].clone()));
                songs.retain(|s| seen.insert(s.id.clone()));
                db.lists.push(Collection {
                    key: db.serial.to_string(),
                    name: name.to_owned(),
                    songs,
                    rule: v["rule"].as_str().unwrap_or_default().to_owned(),
                    ..Default::default()
                })
            }
            "pin" => {
                let Some(key) = v.as_str() else { return };
                match db.pins.iter().position(|k| k == key) {
                    Some(i) => drop(db.pins.remove(i)),
                    None => db.pins.push(key.to_owned()),
                }
            }
            "hide" => {
                let Ok(song) = serde_json::from_value::<Song>(v) else {
                    return;
                };
                toggle(&mut db.hidden, song)
            }
            "showHidden" => db.hidden.clear(),
            "tune" => {
                let Some(id) = v["id"].as_str().map(str::to_owned) else {
                    return;
                };
                match serde_json::from_value::<Tuned>(v["tune"].clone()) {
                    Ok(tune) => db.tunes.insert(id, tune),
                    Err(_) => db.tunes.remove(&id),
                };
            }
            "mark" => {
                let (Ok(song), Some(at)) = (
                    serde_json::from_value::<Song>(v["song"].clone()),
                    v["at"].as_f64(),
                ) else {
                    return;
                };
                // The same moment twice removes it, which also makes Undo work.
                match db
                    .marks
                    .iter()
                    .position(|m| m.song.id == song.id && (m.at - at).abs() < 1.5)
                {
                    Some(i) => drop(db.marks.remove(i)),
                    None => db.marks.insert(0, Mark { song, at }),
                }
            }
            // Several selected songs at once.
            "likeAll" | "unlikeAll" => {
                let mut known = db
                    .likes
                    .iter()
                    .map(|s| s.id.clone())
                    .collect::<HashSet<_>>();
                for song in picked() {
                    if action == "likeAll" {
                        if known.insert(song.id.clone()) {
                            db.liked.insert(song.id.clone(), unix());
                            db.likes.push(song)
                        }
                    } else {
                        db.liked.remove(&song.id);
                        db.likes.retain(|s| s.id != song.id)
                    }
                }
            }
            "dedupe" => {
                for (keep, extra) in twins(&db.likes.clone()) {
                    // A like given to any copy counts for the one that stays.
                    let first = extra.iter().filter_map(|s| db.liked.remove(&s.id)).min();
                    if let Some(at) = first {
                        db.liked.entry(keep.id).or_insert(at);
                    }
                    db.likes.retain(|s| !extra.iter().any(|x| x.id == s.id))
                }
                for list in db.lists.iter_mut().filter(|l| l.rule.is_empty()) {
                    for (_, extra) in twins(&list.songs.clone()) {
                        list.songs.retain(|s| !extra.iter().any(|x| x.id == s.id))
                    }
                }
            }

            "artist" => {
                let (p, tx) = (p.clone(), self.tx.clone());
                let q = v.as_str().unwrap_or_default().to_owned();
                thread::spawn(move || {
                    let mut results = vec![];
                    for name in q.split('|') {
                        if let Ok(Some(page)) = p.artist(name).wait() {
                            results.extend(songs(&page.top_songs))
                        }
                    }
                    let _ = tx.send(("artist".into(), json!({"query":q,"songs":results})));
                });
                return;
            }
            _ if idx < db.lists.len() => {
                let list = &mut db.lists[idx];
                let fixed = !list.rule.is_empty();
                match action {
                    "add" | "moveSong" | "addAll" | "removeAll" if fixed => return,
                    "folder" => list.folder = name.chars().take(60).collect(),
                    "cover" => list.cover = v["cover"].as_str().unwrap_or_default().to_owned(),
                    "addAll" => {
                        for song in picked() {
                            if !list.songs.iter().any(|s| s.id == song.id) {
                                list.songs.push(song)
                            }
                        }
                    }
                    "removeAll" => {
                        let gone = picked().into_iter().map(|s| s.id).collect::<HashSet<_>>();
                        list.songs.retain(|s| !gone.contains(&s.id))
                    }
                    "rename" if !name.is_empty() => list.name = name.into(),
                    "delete" => {
                        let key = format!("list:{}", list.key);
                        db.pins.retain(|k| *k != key);
                        db.lists.remove(idx);
                    }
                    "add" => {
                        if let Ok(s) = serde_json::from_value(v["song"].clone()) {
                            toggle(&mut list.songs, s)
                        }
                    }
                    "move" | "moveSong" => {
                        let Some(to) = v["to"].as_u64().map(|i| i as usize) else {
                            return;
                        };
                        if action == "move" && to < db.lists.len() {
                            relocate(&mut db.lists, idx, to)
                        } else if action == "moveSong" {
                            let from = v["from"].as_u64().unwrap_or(u64::MAX) as usize;
                            relocate(&mut db.lists[idx].songs, from, to)
                        }
                    }
                    _ => return,
                }
            }
            _ => return,
        }
        self.commit(db);
    }
    pub fn discover(&self, p: &Player) {
        let generation = self.generation.clone();
        let token = generation.fetch_add(1, Relaxed) + 1;
        let (tx, p) = (self.tx.clone(), p.clone());
        let mut seeds = vec![];
        for s in self
            .db
            .likes
            .iter()
            .rev()
            .take(2)
            .chain(self.db.albums.iter().rev().flat_map(|a| &a.songs).take(2))
            .chain(self.db.recent.iter().take(3))
        {
            if !seeds.contains(&s.artist) {
                seeds.push(s.artist.clone())
            }
        }
        if seeds.is_empty() {
            seeds = vec!["Bonobo".into(), "The xx".into(), "SZA".into()]
        }
        thread::spawn(move || {
            let mut picks = vec![];
            let mut gems = vec![];
            let mut errors = 0;
            let mut used = std::collections::HashSet::new();
            for seed in seeds {
                if generation.load(Relaxed) != token {
                    return;
                }
                let Ok(Some(page)) = p.artist(seed).wait().clone() else {
                    continue;
                };
                let mut related = page.related;
                let mut selected = related.iter().take(3).cloned().collect::<Vec<_>>();
                related.sort_by_key(|a| a.fans.unwrap_or(u64::MAX));
                selected.extend(related.into_iter().take(2));
                let lookups = selected
                    .into_iter()
                    .filter(|a| used.insert(a.id.clone()))
                    .map(|a| p.artist_page(&a))
                    .collect::<Vec<_>>();
                for lookup in lookups {
                    if generation.load(Relaxed) != token {
                        return;
                    }
                    match lookup.wait() {
                        Ok(page) => {
                            let top = songs(&page.top_songs);
                            if let Some(fans) = page.artist.fans.filter(|n| *n < 100_000) {
                                for mut gem in top.iter().take(3).cloned() {
                                    gem.why = Some(format!(
                                        "{} fans · top track from a smaller related artist",
                                        compact_fans(fans)
                                    ));
                                    gems.push(gem)
                                }
                            }
                            picks.extend(top.into_iter().take(2));
                            let _ = tx.send((
                                "feed".into(),
                                json!({"picks":picks,"gems":gems,"busy":true,"failed":false}),
                            ));
                        }
                        Err(_) => errors += 1,
                    }
                }
            }
            let _ = tx.send((
                "feed".into(),
                json!({"picks":picks,"gems":gems,"busy":false,"failed":errors > 0}),
            ));
        });
    }
}

#[cfg(test)]
#[path = "tests.rs"]
mod tests;
