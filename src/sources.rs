//! Where songs come from besides the open catalogs: YouTube with sessions that renew themselves, and
//! audio files on this computer.
use super::{json, Song, Value};
use glyph_framework::{
    async_trait, engine::EngineTrack, engine::PlaybackSource, engine::ProviderId, online::YouTube,
    AudioStream, Embed, Framework, Lyrics, Provider, ProviderConfig, ProviderError, Track,
};
use std::{
    fs,
    path::{Path, PathBuf},
    sync::{
        atomic::{AtomicBool, Ordering::Relaxed},
        Arc, Mutex,
    },
    time::Duration,
};
use symphonia::core::{
    formats::FormatOptions,
    io::MediaSourceStream,
    meta::{MetadataOptions, MetadataRevision, StandardTagKey, Visual},
    probe::Hint,
};

/// The name of files on this computer among the sources of a song. The id is the path.
pub const FILE: &str = "file";
const KINDS: [&str; 9] = [
    "mp3", "m4a", "mp4", "aac", "flac", "ogg", "oga", "wav", "mka",
];
const MOST_FILES: usize = 10_000;

/// YouTube refuses all but the start of a song to some anonymous sessions, for as long as the session
/// lives. A new one usually works, so a refusal asks again as somebody new.
struct Renewed<P> {
    make: fn() -> Result<P, ProviderError>,
    now: Mutex<Arc<P>>,
}
impl<P: Provider> Renewed<P> {
    fn new(make: fn() -> Result<P, ProviderError>) -> Result<Self, ProviderError> {
        Ok(Self {
            make,
            now: Mutex::new(Arc::new(make()?)),
        })
    }
    fn now(&self) -> Arc<P> {
        self.now.lock().unwrap_or_else(|e| e.into_inner()).clone()
    }
}
#[async_trait]
impl<P: Provider> Provider for Renewed<P> {
    fn id(&self) -> &str {
        "youtube"
    }
    async fn search(&self, query: &str) -> Result<Vec<Track>, ProviderError> {
        self.now().search(query).await
    }
    async fn lyrics(&self, id: &str) -> Result<Option<Lyrics>, ProviderError> {
        self.now().lyrics(id).await
    }
    fn stream_failed(&self, id: &str) {
        self.now().stream_failed(id)
    }
    fn embed(&self, id: &str) -> Option<Embed> {
        self.now().embed(id)
    }
    async fn open(&self, id: &str) -> Result<Box<dyn AudioStream>, ProviderError> {
        let mut left = 4;
        loop {
            let used = self.now();
            let result = used.open(id).await;
            left -= 1;
            match &result {
                Err(ProviderError::Other(why)) if left > 0 && why.contains("only the start") => {
                    let fresh = Arc::new((self.make)()?);
                    let mut now = self.now.lock().unwrap_or_else(|e| e.into_inner());
                    // The song after this one may have asked for a new session already.
                    if Arc::ptr_eq(&now, &used) {
                        *now = fresh
                    }
                }
                _ => return result,
            }
        }
    }
}

struct Files;
#[async_trait]
impl Provider for Files {
    fn id(&self) -> &str {
        FILE
    }
    /// Files are found in the library, not through the search.
    async fn search(&self, _: &str) -> Result<Vec<Track>, ProviderError> {
        Ok(vec![])
    }
    async fn engine_track(&self, id: &str) -> Result<EngineTrack, ProviderError> {
        // The decoder also opens web addresses, so only the full path of a file gets through.
        if !Path::new(id).is_absolute() || !Path::new(id).is_file() || !playable(Path::new(id)) {
            return Err(ProviderError::Other("the file is no longer there".into()));
        }
        let track = json!({"id": id, "source": ProviderId::Archive, "title": "", "artist": ""});
        Ok(EngineTrack {
            track: serde_json::from_value(track)
                .map_err(|e| ProviderError::Other(e.to_string()))?,
            source: PlaybackSource::Stream {
                provider: ProviderId::Archive,
                url: id.into(),
                mime: None,
            },
        })
    }
}

/// Everything besides the open catalogs, which the player adds itself.
pub fn own() -> Result<Framework, glyph_framework::PlayerError> {
    let mut sdk = Framework::default();
    let first = ProviderConfig {
        priority: 1,
        ..Default::default()
    };
    sdk.register(Files, first)?;
    let last = ProviderConfig {
        search_timeout: Duration::from_secs(8),
        // Room for a few new sessions.
        start_timeout: Duration::from_secs(25),
        ..Default::default()
    };
    sdk.register_fallback(Renewed::new(YouTube::new)?, last)?;
    Ok(sdk)
}

fn playable(path: &Path) -> bool {
    let kind = path.extension().and_then(|e| e.to_str());
    kind.is_some_and(|k| KINDS.contains(&k.to_lowercase().as_str()))
}
/// The audio files among these files and in these folders.
fn find(paths: Vec<PathBuf>, stop: &AtomicBool) -> Vec<PathBuf> {
    let mut found = vec![];
    let mut open = paths;
    while let Some(path) = open.pop() {
        if stop.load(Relaxed) || found.len() == MOST_FILES {
            break;
        }
        if path.is_dir() {
            let inside = fs::read_dir(&path).into_iter().flatten().flatten();
            // Links are left out, because they can lead back to where they came from.
            let real = inside.filter(|e| e.file_type().is_ok_and(|t| !t.is_symlink()));
            open.extend(real.map(|e| e.path()))
        } else if playable(&path) {
            found.push(path)
        }
    }
    found.sort();
    found
}
/// A song from the tags of a file, or from its name when it has none.
fn read(path: &Path, covers: &Path) -> Option<Song> {
    let source = MediaSourceStream::new(Box::new(fs::File::open(path).ok()?), Default::default());
    let mut hint = Hint::new();
    hint.with_extension(path.extension()?.to_str()?);
    let mut found = symphonia::default::get_probe()
        .format(
            &hint,
            source,
            &FormatOptions::default(),
            &MetadataOptions::default(),
        )
        .ok()?;
    let track = found.format.default_track()?;
    let duration = track
        .codec_params
        .n_frames
        .zip(track.codec_params.time_base);
    let duration = duration.map(|(n, base)| {
        let t = base.calc_time(n);
        t.seconds * 1000 + (t.frac * 1000.0) as u64
    });
    let (mut title, mut artist, mut album) = (String::new(), String::new(), String::new());
    let mut isrc = None;
    let mut picture = None::<Visual>;
    let mut look = |tags: &MetadataRevision| {
        for tag in tags.tags() {
            let text = tag.value.to_string().replace('\0', "").trim().to_owned();
            if text.is_empty() {
                continue;
            }
            match tag.std_key {
                Some(StandardTagKey::TrackTitle) => title = text,
                Some(StandardTagKey::Artist) => artist = text,
                Some(StandardTagKey::AlbumArtist) if artist.is_empty() => artist = text,
                Some(StandardTagKey::Album) => album = text,
                Some(StandardTagKey::IdentIsrc) => isrc = Some(text),
                _ => {}
            }
        }
        if picture.is_none() {
            picture = tags.visuals().first().cloned()
        }
    };
    // Some formats keep their tags in front of the audio and others inside of it.
    if let Some(tags) = found.metadata.get().as_ref().and_then(|m| m.current()) {
        look(tags)
    }
    if let Some(tags) = found.format.metadata().current() {
        look(tags)
    }
    if title.is_empty() {
        let name = path.file_stem()?.to_string_lossy();
        // "01 - Artist - Title" and "Artist - Title" are how most files are named.
        let name = name.trim_start_matches(|c: char| c.is_ascii_digit() || " .-_".contains(c));
        let name = if name.is_empty() {
            path.file_stem()?.to_string_lossy().into_owned()
        } else {
            name.to_owned()
        };
        match name.split_once(" - ") {
            Some((who, what)) if artist.is_empty() => {
                (artist, title) = (who.trim().into(), what.trim().into())
            }
            _ => title = name,
        }
    }
    if artist.is_empty() {
        artist = "Unknown artist".into()
    }
    Some(Song {
        id: format!("{}\u{1f}{}", artist, title).to_lowercase(),
        cover: picture
            .and_then(|p| keep(&p.data, covers))
            .unwrap_or_default(),
        title,
        artist,
        album,
        duration,
        isrc,
        sources: vec![(FILE.into(), path.to_str()?.into())],
        why: None,
    })
}
/// Puts the cover from inside a file into the data folder, once for a whole album.
fn keep(picture: &[u8], covers: &Path) -> Option<String> {
    let kind = match picture {
        [0xFF, 0xD8, ..] => "jpg",
        [0x89, b'P', b'N', b'G', ..] => "png",
        _ => return None,
    };
    let name = ring::digest::digest(&ring::digest::SHA256, picture);
    let name = name.as_ref()[..8].iter().map(|b| format!("{b:02x}"));
    let file = covers.join(format!("{}.{kind}", name.collect::<String>()));
    if !file.is_file() {
        fs::create_dir_all(covers).ok()?;
        fs::write(&file, picture).ok()?
    }
    reqwest::Url::from_file_path(file).ok().map(String::from)
}
/// Reads the chosen files and folders. Files that are no music are counted, not fatal.
pub fn songs(
    paths: &Value,
    covers: &Path,
    stop: &AtomicBool,
    say: &dyn Fn(&str, usize, usize),
) -> (Vec<Song>, usize) {
    let paths = paths.as_array().into_iter().flatten();
    let paths = paths.filter_map(|p| p.as_str().map(PathBuf::from));
    let files = find(paths.filter(|p| p.is_absolute()).collect(), stop);
    let mut out = vec![];
    for (i, file) in files.iter().enumerate() {
        if stop.load(Relaxed) {
            break;
        }
        if i % 10 == 0 {
            say("Reading your files", i, files.len())
        }
        out.extend(read(file, covers))
    }
    let bad = files.len() - out.len();
    (out, bad)
}

#[cfg(test)]
mod tests {
    use super::*;
    use std::sync::atomic::AtomicUsize;

    static MADE: AtomicUsize = AtomicUsize::new(0);
    struct Fake(usize);
    #[async_trait]
    impl Provider for Fake {
        fn id(&self) -> &str {
            "youtube"
        }
        async fn search(&self, _: &str) -> Result<Vec<Track>, ProviderError> {
            Ok(vec![])
        }
        async fn open(&self, id: &str) -> Result<Box<dyn AudioStream>, ProviderError> {
            // The third session is a good one. The song itself is still not there.
            Err(ProviderError::Other(if self.0 < 3 || id == "never" {
                "YouTube: only the start of the song is available to this session".into()
            } else {
                "gone".into()
            }))
        }
    }
    #[test]
    fn a_refused_session_is_replaced() {
        let run = glyph_framework_runtime();
        let make = || Ok(Fake(MADE.fetch_add(1, Relaxed) + 1));
        let youtube = Renewed::new(make).unwrap();
        let why = |id: &str| match run.block_on(youtube.open(id)) {
            Err(ProviderError::Other(why)) => why,
            _ => unreachable!(),
        };
        assert_eq!(why("song"), "gone");
        assert_eq!(MADE.load(Relaxed), 3);
        // The good session stays, and a song that never works does not ask forever.
        assert_eq!(why("song"), "gone");
        assert_eq!(MADE.load(Relaxed), 3);
        assert!(why("never").contains("only the start"));
        assert_eq!(MADE.load(Relaxed), 6);
    }
    fn glyph_framework_runtime() -> tokio::runtime::Runtime {
        tokio::runtime::Builder::new_current_thread()
            .build()
            .unwrap()
    }
    /// A second of silence with tags and a cover, as other programs write them.
    fn wave(file: &Path, tags: &[u8]) {
        let data = vec![0u8; 88_200];
        let mut out = b"RIFF".to_vec();
        out.extend((36 + tags.len() as u32 + data.len() as u32).to_le_bytes());
        out.extend(b"WAVEfmt ");
        out.extend(16u32.to_le_bytes());
        out.extend([1, 0, 1, 0]);
        out.extend(44_100u32.to_le_bytes());
        out.extend(88_200u32.to_le_bytes());
        out.extend([2, 0, 16, 0]);
        out.extend(tags);
        out.extend(b"data");
        out.extend((data.len() as u32).to_le_bytes());
        out.extend(data);
        fs::write(file, out).unwrap();
    }
    #[test]
    fn files_become_songs() {
        let dir = tempfile::tempdir().unwrap();
        let sub = dir.path().join("Album");
        fs::create_dir(&sub).unwrap();
        wave(&sub.join("02 - Some One - A Song.wav"), b"");
        let mut tags = b"LIST".to_vec();
        tags.extend(28u32.to_le_bytes());
        tags.extend(b"INFOINAM\x04\0\0\0Tag\0IART\x04\0\0\0Me!\0");
        wave(&dir.path().join("x.WAV"), &tags);
        fs::write(dir.path().join("broken.mp3"), b"no music").unwrap();
        fs::write(dir.path().join("notes.txt"), b"text").unwrap();
        let paths = json!([dir.path().to_str().unwrap(), "relative.mp3"]);
        let go = AtomicBool::new(false);
        let (found, bad) = songs(&paths, &dir.path().join("covers"), &go, &|_, _, _| ());
        assert_eq!((found.len(), bad), (2, 1));
        assert_eq!(found[0].id, "some one\u{1f}a song");
        assert_eq!(found[0].duration, Some(1000));
        assert_eq!(
            (found[1].title.as_str(), found[1].artist.as_str()),
            ("Tag", "Me!")
        );
        // The way back through the player keeps the file.
        assert_eq!(Song::from(&found[1].hit()).sources, found[1].sources);
        // A picture that comes with a song has to be one, and is kept once.
        let covers = dir.path().join("covers");
        assert!(keep(b"<svg>", &covers).is_none());
        let first = keep(&[0xFF, 0xD8, 1], &covers).unwrap();
        assert!(first.starts_with("file:///") && keep(&[0xFF, 0xD8, 1], &covers) == Some(first));
        // Only a full path to music is opened.
        let run = glyph_framework_runtime();
        for bad in [
            "https://example.com/a.mp3",
            "x.WAV",
            dir.path().join("notes.txt").to_str().unwrap(),
        ] {
            assert!(run.block_on(Files.engine_track(bad)).is_err(), "{bad}");
        }
        assert!(run
            .block_on(Files.engine_track(&found[1].sources[0].1))
            .is_ok());
    }
}
