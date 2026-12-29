use glyph_framework::{
    engine::{
        embed::{set_page_opener, PageRequest},
        eq,
    },
    LyricsState, Player, PlayerError, QueueItem, Repeat, Status,
};
use serde_json::{json, Value};
use std::{
    collections::{HashMap, VecDeque},
    path::PathBuf,
    sync::{
        atomic::{AtomicUsize, Ordering::Relaxed},
        mpsc, Arc, OnceLock,
    },
    thread,
    time::Duration,
};
mod controls;
mod deck;
mod discord;
mod library;
mod plays;
mod remote;
#[cfg(test)]
mod sound_tests;
mod sources;
mod together;
mod transfer;
mod wifi;
use controls::{Controls, Press};
use deck::Deck;
use discord::Discord;
use library::*;
use remote::Remote;
use rodio::Tune;
use together::{Beat, Do, News, Together};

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
    commands: Option<mpsc::Sender<(String, String)>>,
    events: mpsc::Receiver<(String, Value)>,
    window: Arc<AtomicUsize>,
    worker: Option<thread::JoinHandle<()>>,
}
/// Closing the app waits for the last listen to be written.
impl Drop for Core {
    fn drop(&mut self) {
        self.commands = None;
        if let Some(worker) = self.worker.take() {
            let _ = worker.join();
        }
    }
}
fn start(path: &str) -> Box<Core> {
    let (commands, rx) = mpsc::channel();
    let (tx, events) = mpsc::channel();
    let mut core = Box::new(Core {
        player: Arc::default(),
        commands: Some(commands),
        events,
        window: Arc::default(),
        worker: None,
    });
    let shared = core.player.clone();
    let window = core.window.clone();
    let file = PathBuf::from(path);
    core.worker = Some(thread::spawn(move || {
        let session_file = file.with_file_name("session.json");
        let mut db = Store::open(file, tx.clone());
        let built = sources::own().and_then(|sdk| {
            Player::builder()
                .framework(sdk)
                .online()
                .lyrics()
                .covers()
                .app_name("Nitrogen/0.1")
                .build()
        });
        let player = match built {
            Ok(p) => p,
            Err(e) => {
                db.error(format!("Could not start playback. {e}"));
                return;
            }
        };
        let _ = shared.set(player.clone());
        // A song that only plays on its web page used to open the browser on its own. Now the listener is asked.
        let ask = tx.clone();
        set_page_opener(Arc::new(move |page| {
            if let PageRequest::Open(url) = page {
                let _ = ask.send(("page".into(), json!(url)));
            }
        }));
        let mut deck = Deck::new(1.0);
        let (mut spread, mut endless) = (true, false);
        let (mut keep, mut tuned) = (true, String::new());
        // The sound the listener chose for everything, the one this song has of its own, and what plays now.
        let (mut usual, mut own, mut sounds) = (Tune::PLAIN, None::<Tuned>, Tune::PLAIN);
        let mut remote = None::<Remote>;
        let mut together = None::<Together>;
        // Presses on a phone, which wait their turn between the ones from here.
        let mut waiting = VecDeque::<(String, String)>::new();
        let mut on_now = None::<Song>;
        let mut offset = 0;
        let mut extended = String::new();
        let mut controls = None::<Controls>;
        let mut discord = None::<(String, Discord)>;
        let mut last_saved = Session::default();
        let mut last_save = std::time::Instant::now();
        if let Some(session) = Session::load(&session_file) {
            player.play_queue(session.queue.iter().map(Song::hit));
            player.play_at(session.index.min(session.queue.len() - 1));
            player.pause();
            player.seek(Duration::from_secs_f64(session.position.max(0.0)));
            deck.volume = session.volume;
            last_saved = session;
        }
        db.discover(&player);
        let mut last_search = None;
        let mut last_queue = None;
        let mut last_lyrics = Value::Null;
        let mut last_sent = HashMap::new();
        let mut history = String::new();
        // The song a listener chose by hand stays when it cannot play, so they can retry it. Others are skipped.
        let mut picked = None;
        let mut skipped = vec![];
        loop {
            let next = match waiting.pop_front() {
                Some(press) => Ok(press),
                None => rx.recv_timeout(Duration::from_millis(33)),
            };
            match next {
                Ok((action, _)) if together.as_ref().is_some_and(|t| t.guest) && LEADS.contains(&action.as_str()) => {
                    db.error("The other computer chooses the music. Leave Listen together to choose it here.")
                }
                Err(mpsc::RecvTimeoutError::Disconnected) => break,
                Err(_) => (),
                Ok((action, raw)) => {
                    let Ok(v) = serde_json::from_str::<Value>(&raw) else {
                        continue;
                    };
                    let number = v.as_f64().unwrap_or_default();
                    if ["play", "queue", "restoreQueue", "at", "previous", "next"]
                        .contains(&action.as_str())
                    {
                        deck.wake()
                    }
                    let at = |i: usize| player.state().queue.get(i).and_then(track).map(|s| s.id);
                    match action.as_str() {
                        "play" => picked = v["id"].as_str().map(str::to_owned),
                        "at" => picked = at(number as usize),
                        "previous" => {
                            picked = player.state().index.and_then(|i| at(i.saturating_sub(1)))
                        }
                        _ => {}
                    }
                    match action.as_str() {
                        // Every playback preference arrives together, at the start and after each change.
                        "setup" => {
                            let on = |k: &str| v[k] == true;
                            (spread, endless, deck.soft) =
                                (on("spread"), on("endless"), on("soft"));
                            let fade = v["crossfade"].as_f64().unwrap_or(0.).clamp(0., 20.);
                            // Two songs need this long to find one beat.
                            let least = if on("dj") { 14. } else { 0. };
                            player.set_crossfade(Duration::from_secs_f64(fade.max(least)));
                            let mut gains = [0f32; 10];
                            for (g, want) in gains
                                .iter_mut()
                                .zip(v["gains"].as_array().into_iter().flatten())
                            {
                                *g = want.as_f64().unwrap_or(0.) as f32
                            }
                            eq::set(on("eq"), gains);
                            keep = on("keep");
                            let tune = serde_json::from_value::<Tuned>(v["tune"].clone());
                            usual = tune.map_or(Tune::PLAIN, |t| t.over(Tune::PLAIN));
                            usual.even = on("even");
                            usual.karaoke = on("karaoke");
                            usual.dj = on("dj");
                            own = serde_json::from_value(v["own"].clone()).ok();
                            offset = v["offset"].as_i64().unwrap_or(0);
                            let id = v["discord"].as_str().filter(|id| {
                                (15..=21).contains(&id.len())
                                    && id.bytes().all(|b| b.is_ascii_digit())
                            });
                            if id != discord.as_ref().map(|d| d.0.as_str()) {
                                discord = id.map(|id| {
                                    (id.to_owned(), Discord::new(id.to_owned(), tx.clone()))
                                })
                            }
                        }
                        "remote" => {
                            // The old one has to give its door free first.
                            remote = None;
                            let shown = match v["net"].is_object().then(|| Remote::open(&(&v["net"]).into())) {
                                None => Value::Null,
                                Some(Err(why)) => json!({"error": why}),
                                Some(Ok(open)) => {
                                    let shown = json!({"url": open.url, "rows": open.code()});
                                    remote = Some(open);
                                    last_sent.remove("phone");
                                    shown
                                }
                            };
                            let _ = tx.send(("remote".into(), shown));
                        }
                        "together" => {
                            together = None;
                            if v["net"].is_object() {
                                let code = v["code"].as_str().map(str::to_owned);
                                together = Some(Together::start((&v["net"]).into(), code))
                            }
                            let busy = json!({"role": if v["code"].is_string() {"guest"} else {"host"}, "busy": true});
                            let shown = if together.is_some() { busy } else { Value::Null };
                            let _ = tx.send(("together".into(), shown));
                        }
                        "sleep" => deck.set_sleep(&v, &history),
                        "section" => deck.set_section(&v, &history),
                        "moveQueue" => player.move_item(
                            v["from"].as_u64().unwrap_or(u64::MAX) as usize,
                            v["to"].as_u64().unwrap_or(u64::MAX) as usize,
                        ),
                        "enqueueAll" => {
                            for s in serde_json::from_value::<Vec<Song>>(v).unwrap_or_default() {
                                player.enqueue(s.hit())
                            }
                        }
                        "removeAll" if v["queue"].is_array() => {
                            // From the end, so the earlier positions stay valid.
                            let mut at = v["queue"]
                                .as_array()
                                .unwrap()
                                .iter()
                                .filter_map(Value::as_u64)
                                .collect::<Vec<_>>();
                            at.sort();
                            at.dedup();
                            at.into_iter().rev().for_each(|i| player.remove(i as usize))
                        }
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
                        "toggle" => deck.toggle(&player, &player.state()),
                        "previous" => player.previous(),
                        "next" => player.next(),
                        "shuffle" if spread => {
                            let s = player.state();
                            let start = s.index.map_or(0, |i| i + 1);
                            let artist = |q: &QueueItem| plays::lead(q.artist()).to_lowercase();
                            let tail = s.queue.iter().skip(start).map(artist).collect::<Vec<_>>();
                            let before = s.current().map(artist);
                            let order =
                                deck::spread(&tail, before.as_deref(), &mut deck::Rng::random());
                            for (from, to) in deck::moves(&order) {
                                player.move_item(start + from, start + to)
                            }
                        }
                        "shuffle" => player.shuffle(),
                        "seek" => player.seek(Duration::from_millis((number * 1000.) as u64)),
                        "volume" => deck.volume = number.clamp(0., 1.) as f32,
                        "repeat" => player.set_repeat(match player.state().repeat {
                            Repeat::Off => Repeat::All,
                            Repeat::All => Repeat::One,
                            Repeat::One => Repeat::Off,
                        }),
                        _ => db.command(&player, &action, v),
                    }
                }
            }
            db.receive(&player);
            let s = player.state();
            deck.tick(&player, &s, &history);
            if controls.is_none() && window.load(Relaxed) != 0 {
                controls = Some(Controls::new(window.load(Relaxed)))
            }
            for (action, value) in remote.iter().flat_map(|r| r.presses.try_iter()) {
                match (action.as_str(), &on_now) {
                    ("like", Some(song)) => waiting.push_back((action, json!(song).to_string())),
                    ("like", None) => {}
                    _ => waiting.push_back((action, value.to_string())),
                }
            }
            for press in controls.iter().flat_map(|c| c.presses.try_iter()) {
                if together.as_ref().is_some_and(|t| t.guest) {
                    continue;
                }
                let at = s.position.as_secs_f64();
                let seek = |to: f64| player.seek(Duration::from_secs_f64(to.max(0.)));
                match press {
                    Press::Toggle => deck.toggle(&player, &s),
                    Press::Play => deck.pause(&player, &s, false),
                    Press::Pause => deck.pause(&player, &s, true),
                    Press::Next => {
                        deck.wake();
                        player.next()
                    }
                    Press::Previous => {
                        deck.wake();
                        player.previous()
                    }
                    Press::By(by) => seek(at + by),
                    Press::To(to) => seek(to),
                }
            }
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
                        volume: deck.volume,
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
                    || (deck.volume - last_saved.volume).abs() > 0.001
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
                        volume: deck.volume,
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
            if let Some(song) = now.as_ref().filter(|song| song.id != tuned) {
                // Here and not in the interface, so the next song starts at its own speed at once.
                if !keep && !tuned.is_empty() {
                    usual = Tune {
                        even: usual.even,
                        karaoke: usual.karaoke,
                        dj: usual.dj,
                        ..Tune::PLAIN
                    };
                    let _ = tx.send(("untune".into(), Value::Null));
                }
                tuned = song.id.clone();
                own = db.tune(&song.id);
                let _ = tx.send(("tune".into(), json!(own)));
            }
            let mut tune = own.map_or(usual, |own| own.over(usual));
            let mut over = None;
            if let Some(t) = &mut together {
                for news in t.news.try_iter() {
                    match news {
                        News::Say(shown) => {
                            let _ = tx.send(("together".into(), shown));
                        }
                        News::Beat(beat, at) => {
                            let next = beat.next.as_ref().map(|s| &s.id);
                            let old = t.follow.beat.as_ref().and_then(|b| b.0.next.as_ref());
                            if next != old.map(|s| &s.id) {
                                if let Some(next) = &beat.next {
                                    player.prepare(next.hit())
                                }
                            }
                            t.follow.beat = Some((*beat, at))
                        }
                        News::Over(why) => over = Some(why),
                    }
                }
                let position = s.position.as_secs_f64();
                if t.guest {
                    let id = now.as_ref().map(|n| n.id.as_str());
                    match t
                        .follow
                        .step(std::time::Instant::now(), id, s.status, position)
                    {
                        Do::Nothing => {}
                        Do::Play => {
                            if let Some(song) =
                                t.follow.beat.as_ref().and_then(|b| b.0.song.as_ref())
                            {
                                deck.wake();
                                picked = Some(song.id.clone());
                                player.play_queue([song.hit()])
                            }
                        }
                        Do::Pause => player.pause(),
                        Do::Resume => player.resume(),
                        Do::Seek(to) => player.seek(Duration::from_secs_f64(to.max(0.))),
                    }
                    if let Some((beat, _)) = &t.follow.beat {
                        tune.speed = (beat.speed * t.follow.pace) as f32;
                        tune.semitones = beat.semitones as f32
                    }
                } else {
                    let ahead = |song: Option<Song>| {
                        song.map(|mut song| {
                            // The recording that plays here is the first choice there.
                            if let Some(from) = &s.source {
                                song.sources.sort_by_key(|(p, id)| {
                                    (p, id) != (&from.provider, &from.track_id)
                                })
                            }
                            song.travel();
                            song
                        })
                    };
                    let next = s.index.and_then(|i| s.queue.get(i + 1)).and_then(track);
                    t.tell(Beat {
                        song: ahead(now.clone()),
                        next: ahead(next),
                        position,
                        playing: s.status == Status::Playing && !deck.stopping(),
                        speed: f64::from(tune.speed) * deck.pace(),
                        semitones: f64::from(tune.semitones),
                        ..Default::default()
                    })
                }
            }
            if let Some(why) = over {
                together = None;
                let shown = if why.is_empty() {
                    Value::Null
                } else {
                    json!({"error": why})
                };
                let _ = tx.send(("together".into(), shown));
            }
            if !together.as_ref().is_some_and(|t| t.guest) {
                tune.speed *= deck.pace() as f32
            }
            deck.speed = f64::from(tune.speed);
            if tune != sounds {
                rodio::tune(tune);
                sounds = tune
            }
            if s.status == Status::Playing {
                skipped.clear()
            }
            if let (Some(PlayerError::Startup(_)), Some(song), Some(i)) =
                (s.error.as_deref(), &now, s.index)
            {
                // Three in a row point to a lost connection rather than to missing songs.
                if s.status == Status::Failed
                    && picked.as_ref() != Some(&song.id)
                    && i + 1 < s.queue.len()
                    && skipped.len() < 3
                    && !skipped.contains(&i)
                {
                    skipped.push(i);
                    db.error(format!("Skipped “{}”. No source has it.", song.title));
                    player.next()
                }
            }
            let playing = s.status == Status::Playing && !deck.stopping();
            let position = s.position.as_secs_f64();
            if db.plays.follow(now.as_ref(), playing, position) {
                db.publish();
                if let Some(name) = db.plays.earned(offset) {
                    let _ = tx.send(("badge".into(), json!(name)));
                }
            }
            if let Some(c) = &mut controls {
                c.follow(now.as_ref(), playing, position)
            }
            if let Some((_, d)) = &mut discord {
                // YouTube's own player keeps its speed.
                let speed = if s.embed.is_some() { 1. } else { deck.speed };
                d.follow(now.as_ref(), playing, position, speed)
            }
            if endless
                && playing
                && s.repeat == Repeat::Off
                && extended != history
                && s.index.is_some_and(|i| i + 1 == s.queue.len())
            {
                extended = history.clone();
                let known = s.queue.iter().filter_map(track).collect::<Vec<_>>();
                db.extend(&player, &known)
            }
            let (lyrics, line) = match &s.lyrics {
                LyricsState::Found(l) => {
                    let active = l.line_at(s.position);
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
            // Only what changed is sent. Every update makes the interface work out again what depends on it.
            // The position and the spectrum move all the time, so they travel apart from the rest.
            let state = json!({"error":s.error.as_ref().map(|e|e.to_string()),"status":if deck.stopping(){"Paused".into()}else{format!("{:?}",s.status)},"duration":s.duration.unwrap_or_default().as_secs_f64(),"volume":deck.volume,"sleep":deck.sleep_state(),"section":deck.section.as_ref().map(|s|json!({"from":s.from,"to":s.to,"pace":s.pace})),"repeat":format!("{:?}",s.repeat),"embed":s.embed.is_some(),"index":s.index,"line":line});
            for (key, value) in [
                ("now", json!(now)),
                ("position", json!(position)),
                ("spectrum", json!(s.spectrum)),
                ("state", state),
            ] {
                if last_sent.get(key) != Some(&value) {
                    let _ = tx.send((key.into(), value.clone()));
                    last_sent.insert(key, value);
                }
            }
            if let Some(r) = &remote {
                // The queue is long and rarely changes, so a phone only gets the part around this song.
                let first = s.index.unwrap_or(0).saturating_sub(2);
                let queue = s.queue.iter().enumerate().skip(first).take(40);
                let queue = queue.filter_map(|(i, q)| {
                    Some(json!({"at": i, "title": track(q)?.title, "artist": q.artist()}))
                });
                let song = now.as_ref();
                let shown = json!({
                    "title": song.map(|s| &s.title), "artist": song.map(|s| &s.artist), "cover": song.map(|s| &s.cover),
                    "liked": song.is_some_and(|s| db.liked(&s.id)), "playing": playing, "status": format!("{:?}", s.status),
                    "position": position, "duration": s.duration.unwrap_or_default().as_secs_f64(), "speed": deck.speed,
                    "volume": deck.volume, "repeat": format!("{:?}", s.repeat), "index": s.index,
                    "queue": queue.collect::<Vec<_>>(),
                });
                r.show(shown)
            }
            on_now = now;
        }
        db.plays.finish();
    }));
    core
}
/// What a guest of Listen together leaves to the other computer.
const LEADS: [&str; 10] = [
    "play",
    "queue",
    "at",
    "next",
    "previous",
    "toggle",
    "seek",
    "restoreQueue",
    "clearQueue",
    "section",
];
fn track(q: &QueueItem) -> Option<Song> {
    if let QueueItem::Track(h) = q {
        Some(Song::from(h))
    } else {
        None
    }
}
impl Core {
    fn dispatch(&self, action: &str, data: &str) {
        if let Some(commands) = &self.commands {
            let _ = commands.send((action.into(), data.into()));
        }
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
        self.window.store(handle, Relaxed);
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
        // The widget only carries sound here, so it stays outside the window.
        p.set_embed_bounds(-4000., 0., 320., 200.);
        let _ = handle;
        true
    }
    fn pump(&self) {
        #[cfg(target_os = "macos")]
        if let Some(p) = self.player.get() {
            p.pump_embed()
        }
    }
}
