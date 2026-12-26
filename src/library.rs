use super::{json, thread, transfer, Events, PathBuf, Player, Value};
use glyph_framework::{image_url, Hit, ImageSize, Source};
use serde::{Deserialize, Serialize};
use std::{
    collections::HashSet,
    fs, io,
    path::Path,
    sync::{
        atomic::{AtomicBool, Ordering::Relaxed},
        mpsc, Arc,
    },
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
}
#[derive(Clone, Serialize, Deserialize, Default)]
struct Library {
    version: u32,
    likes: Vec<Song>,
    albums: Vec<Collection>,
    recent: Vec<Song>,
    lists: Vec<Collection>,
    serial: u64,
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
            all: vec![],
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
                        all: vec![],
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
        songs: vec![],
    })
}
/// Results of background work. A transfer carries its stop flag, so a stopped one is ignored.
enum Done {
    Album(String, Option<Collection>),
    Progress(Arc<AtomicBool>, Value),
    Transfer(Arc<AtomicBool>, Vec<transfer::List>, Vec<String>, bool),
}
pub struct Store {
    file: PathBuf,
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
    fn publish(&self) {
        self.event("library", json!(self.db));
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
    pub fn receive(&mut self) {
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
                Done::Progress(job, at) if current(self, &job) => self.event("transfer", at),
                Done::Transfer(job, lists, failed, to_likes) if current(self, &job) => {
                    self.transfer = None;
                    let mut db = self.db.clone();
                    let mut done = db.receive(lists, to_likes);
                    if !done.is_empty() && !self.commit(db) {
                        done.clear()
                    }
                    self.event(
                        "transfer",
                        json!({"busy":false,"done":done,"failed":failed}),
                    )
                }
                _ => {}
            }
        }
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
        let (p, send) = (p.clone(), self.send.clone());
        thread::spawn(move || {
            let say = |step: &str, at: usize, of: usize| {
                let _ = send.send(Done::Progress(
                    job.clone(),
                    json!({"busy":true,"step":step,"at":at,"of":of}),
                ));
            };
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
        match action {
            "like" | "alb" => {
                let Ok(song) = serde_json::from_value::<Song>(v) else {
                    return;
                };
                if action == "like" {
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
                db.lists.push(Collection {
                    key: db.serial.to_string(),
                    name: name.to_owned(),
                    songs: serde_json::from_value(v["song"].clone())
                        .into_iter()
                        .collect(),
                    all: vec![],
                })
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
                match action {
                    "rename" if !name.is_empty() => list.name = name.into(),
                    "delete" => {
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
                            db.lists.swap(idx, to)
                        } else if action == "moveSong" {
                            let items = &mut db.lists[idx].songs;
                            let from = v["from"].as_u64().unwrap_or(u64::MAX) as usize;
                            if from < items.len() && to < items.len() {
                                items.swap(from, to)
                            }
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
