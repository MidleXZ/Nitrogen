use glyph_framework::{LyricsState, Player, QueueItem, Repeat, Status};
use serde_json::{json, Value};
use std::{
    path::PathBuf,
    sync::{mpsc, Arc, OnceLock},
    thread,
    time::Duration,
};
mod library;
use library::*;

#[cxx::bridge]
mod ffi {
    extern "Rust" {
        type Core;
        fn start(path: &str) -> Box<Core>;
        fn dispatch(self: &Core, action: &str, data: &str);
        fn poll(self: &Core) -> String;
        fn attach(self: &Core, handle: usize) -> bool;
        fn pump(self: &Core);
    }
}

type Events = mpsc::Sender<(String, Value)>;
pub struct Core {
    player: Arc<OnceLock<Player>>,
    commands: mpsc::Sender<(String, String)>,
    events: mpsc::Receiver<(String, Value)>,
}
fn start(path: &str) -> Box<Core> {
    let (commands, rx) = mpsc::channel();
    let (tx, events) = mpsc::channel();
    let core = Box::new(Core {
        player: Arc::default(),
        commands,
        events,
    });
    let shared = core.player.clone();
    let file = PathBuf::from(path);
    thread::spawn(move || {
        let session_file = file.with_file_name("session.json");
        let mut db = Store::open(file, tx.clone());
        let player = match Player::builder()
            .online()
            .youtube()
            .lyrics()
            .covers()
            .app_name("Nitrogen/0.1")
            .build()
        {
            Ok(p) => p,
            Err(e) => {
                db.error(format!("Could not start playback. {e}"));
                return;
            }
        };
        let _ = shared.set(player.clone());
        player.set_embed_bounds(20., 180., 360., 220.);
        let mut last_saved = Session::default();
        let mut last_save = std::time::Instant::now();
        if let Some(session) = Session::load(&session_file) {
            player.play_queue(session.queue.iter().map(Song::hit));
            player.play_at(session.index.min(session.queue.len() - 1));
            player.pause();
            player.seek(Duration::from_secs_f64(session.position.max(0.0)));
            player.set_volume(session.volume);
            last_saved = session;
        }
        db.discover(&player);
        let mut last_search = None;
        let mut last_queue = None;
        let mut last_lyrics = Value::Null;
        let mut history = String::new();
        loop {
            match rx.recv_timeout(Duration::from_millis(33)) {
                Err(mpsc::RecvTimeoutError::Disconnected) => break,
                Err(_) => (),
                Ok((action, raw)) => {
                    let Ok(v) = serde_json::from_str::<Value>(&raw) else {
                        continue;
                    };
                    let number = v.as_f64().unwrap_or_default();
                    match action.as_str() {
                        "search" => player.search(v.as_str().unwrap_or_default()),
                        "lyricsRetry" => {
                            player.set_lyrics(false);
                            player.set_lyrics(true);
                        }
                        "playNext" => {
                            if let Ok(s) = serde_json::from_value::<Song>(v) {
                                player.play_next(s.hit())
                            }
                        }
                        "play" | "enqueue" => {
                            if let Ok(s) = serde_json::from_value::<Song>(v) {
                                if action == "play" {
                                    let hits = songs(&player.state().search.hits);
                                    let items = db.queue_for(&s, &hits);
                                    player.play_queue(items.iter().map(Song::hit));
                                } else {
                                    player.enqueue(s.hit())
                                }
                            }
                        }
                        "queue" => {
                            if let Ok(s) = serde_json::from_value::<Vec<Song>>(v) {
                                if !s.is_empty() {
                                    player.play_queue(s.iter().map(Song::hit))
                                }
                            }
                        }
                        "clearQueue" => player.stop(),
                        "restoreQueue" => {
                            let songs = serde_json::from_value::<Vec<Song>>(v["songs"].clone())
                                .unwrap_or_default();
                            if !songs.is_empty() {
                                let index = v["index"].as_u64().unwrap_or(0) as usize;
                                let position = v["position"].as_f64().unwrap_or(0.0).max(0.0);
                                let playing = v["playing"].as_bool().unwrap_or(false);
                                player.play_queue(songs.iter().map(Song::hit));
                                player.play_at(index.min(songs.len() - 1));
                                if !playing {
                                    player.pause();
                                }
                                player.seek(Duration::from_secs_f64(position));
                            }
                        }
                        "at" => player.play_at(number as usize),
                        "remove" => player.remove(number as usize),
                        "toggle" => {
                            if player.state().status == Status::Failed {
                                player.resume()
                            } else {
                                player.toggle()
                            }
                        }
                        "previous" => player.previous(),
                        "next" => player.next(),
                        "shuffle" => player.shuffle(),
                        "seek" => player.seek(Duration::from_millis((number * 1000.) as u64)),
                        "volume" => player.set_volume(number.clamp(0., 1.) as f32),
                        "repeat" => player.set_repeat(match player.state().repeat {
                            Repeat::Off => Repeat::All,
                            Repeat::All => Repeat::One,
                            Repeat::One => Repeat::Off,
                        }),
                        _ => db.command(&player, &action, v),
                    }
                }
            }
            db.receive();
            let s = player.state();
            if !last_search
                .as_ref()
                .is_some_and(|prev| Arc::ptr_eq(prev, &s.search))
            {
                last_search = Some(s.search.clone());
                let _=tx.send(("results".into(),json!({"query":s.search.query,"busy":s.search.pending,"songs":songs(&s.search.hits),"failed":!s.search.errors.is_empty()})));
            }
            if !last_queue
                .as_ref()
                .is_some_and(|prev| Arc::ptr_eq(prev, &s.queue))
            {
                last_queue = Some(s.queue.clone());
                let _ = tx.send((
                    "queue".into(),
                    json!(s.queue.iter().filter_map(track).collect::<Vec<_>>()),
                ));
            }
            let queue_songs = s.queue.iter().filter_map(track).collect::<Vec<_>>();
            if queue_songs.is_empty() {
                // Clear a restored session as well, otherwise a cleared queue comes back on restart.
                if !last_saved.queue.is_empty() {
                    let session = Session {
                        queue: Vec::new(),
                        index: 0,
                        position: 0.0,
                        volume: s.volume,
                    };
                    if session.save(&session_file).is_ok() {
                        last_saved = session;
                        last_save = std::time::Instant::now();
                    }
                }
            } else {
                let current_index = s.index.unwrap_or(0);
                let changed = queue_songs.len() != last_saved.queue.len()
                    || current_index != last_saved.index
                    || (s.volume - last_saved.volume).abs() > 0.001
                    || queue_songs
                        .iter()
                        .zip(&last_saved.queue)
                        .any(|(a, b)| a.id != b.id);
                let position = s.position.as_secs_f64();
                let moved = (position - last_saved.position).abs() > 0.25;
                let paused_moved = s.status != Status::Playing && moved;
                if changed
                    || paused_moved
                    || (moved && last_save.elapsed() >= Duration::from_secs(2))
                {
                    let session = Session {
                        queue: queue_songs,
                        index: current_index,
                        position,
                        volume: s.volume,
                    };
                    if session.save(&session_file).is_ok() {
                        last_saved = session;
                        last_save = std::time::Instant::now();
                    }
                }
            }
            let mut now = s.current().and_then(track);
            if let Some(song) = &mut now {
                if let Some(url) = &s.cover_url {
                    song.cover = cover(url)
                }
                if s.status == Status::Playing && history != song.id {
                    history = song.id.clone();
                    db.played(song.clone());
                }
            }
            let (lyrics, line) = match &s.lyrics {
                LyricsState::Found(l) => {
                    let active = s
                        .lyric_line()
                        .and_then(|a| l.synced.iter().position(|b| std::ptr::eq(a, b)));
                    (
                        json!({"lines":l.synced.iter().map(|l|json!({"text":l.text,"time":l.start.as_secs_f64()})).collect::<Vec<_>>(),"plain":l.plain,"credit":l.credit,"message":if l.instrumental{"Instrumental"}else{""}}),
                        active,
                    )
                }
                state => (
                    json!({"message":if matches!(state,LyricsState::Loading){"Looking for lyrics…"}else{"Lyrics unavailable for this recording."}}),
                    None,
                ),
            };
            if lyrics != last_lyrics {
                let _ = tx.send(("lyrics".into(), lyrics.clone()));
                last_lyrics = lyrics
            }
            let _=tx.send(("state".into(),json!({"song":now,"error":s.error.as_ref().map(|e|e.to_string()),"status":format!("{:?}",s.status),"position":s.position.as_secs_f64(),"duration":s.duration.unwrap_or_default().as_secs_f64(),"volume":s.volume,"repeat":format!("{:?}",s.repeat),"spectrum":s.spectrum,"embed":s.embed.is_some(),"index":s.index,"line":line})));
        }
    });
    core
}
fn track(q: &QueueItem) -> Option<Song> {
    if let QueueItem::Track(h) = q {
        Some(Song::from(h))
    } else {
        None
    }
}
impl Core {
    fn dispatch(&self, action: &str, data: &str) {
        let _ = self.commands.send((action.into(), data.into()));
    }
    fn poll(&self) -> String {
        let mut updates = serde_json::Map::new();
        for (key, value) in self.events.try_iter().take(128) {
            updates.insert(key, value);
        }
        if updates.is_empty() {
            String::new()
        } else {
            Value::Object(updates).to_string()
        }
    }
    fn attach(&self, handle: usize) -> bool {
        let Some(p) = self.player.get() else {
            return false;
        };
        #[cfg(target_os = "windows")]
        let host = raw_window_handle::Win32WindowHandle::new(
            std::num::NonZeroIsize::new(handle as isize).unwrap(),
        )
        .into();
        #[cfg(target_os = "macos")]
        let host = raw_window_handle::AppKitWindowHandle::new(
            std::ptr::NonNull::new(handle as *mut _).unwrap(),
        )
        .into();
        #[cfg(any(target_os = "windows", target_os = "macos"))]
        if let Err(e) = p.attach_embed_host(host) {
            eprintln!("Using external player: {e}");
        }
        let _ = (p, handle);
        true
    }
    fn pump(&self) {
        #[cfg(target_os = "macos")]
        if let Some(p) = self.player.get() {
            p.pump_embed()
        }
    }
}
