use super::*;
fn song(title: &str) -> Song {
    Song::from(&Hit {
        title: title.into(),
        artist: "Artist".into(),
        album: Some("Record".into()),
        duration_ms: Some(80000),
        ..Default::default()
    })
}
#[test]
fn selected_tracks_are_independent_of_likes() {
    let (a, b) = (song("First"), song("Second"));
    let mut lib = Library::default();
    toggle(&mut lib.likes, a.clone());
    assert!(lib.alb(a.clone()));
    lib.resolve(
        &a.id,
        Collection {
            key: "catalog:1".into(),
            name: a.album.clone(),
            all: vec![a.clone(), b.clone()],
            ..Default::default()
        },
    );
    assert_eq!(lib.albums[0].songs.len(), 1);
    assert_eq!(lib.albums[0].all.len(), 2);
    lib.alb(b.clone());
    assert_eq!(lib.albums.len(), 1);
    assert_eq!(lib.albums[0].songs.len(), 2);
    lib.alb(a);
    assert_eq!(lib.albums[0].songs[0].id, b.id);
    lib.alb(b);
    assert!(lib.albums.is_empty());
    assert_eq!(lib.likes.len(), 1);
}
#[test]
fn unknown_songs_stay_apart_and_late_results_cannot_resurrect() {
    let mut db = Library::default();
    let a = song("First");
    db.alb(a.clone());
    db.alb(song("Other"));
    assert_eq!(db.albums.len(), 2);
    assert!(db.albums.iter().all(|x| x.all.is_empty()));
    db.alb(a.clone());
    db.resolve(&a.id, Collection::default());
    assert_eq!(db.albums.len(), 1);
    let mut different = a.clone();
    different.duration = Some(40000);
    assert!(!matches_song(&a, &different));
}
#[test]
fn atomic_roundtrip_and_interrupted_write() {
    let dir = tempfile::tempdir().unwrap();
    let file = dir.path().join("library.json");
    let mut db = Library::read(&file).unwrap();
    db.alb(song("One"));
    db.save(&file).unwrap();
    db.likes.push(song("Two"));
    db.save(&file).unwrap();
    fs::write(dir.path().join("partial.tmp"), b"{").unwrap();
    assert_eq!(json!(db), json!(Library::read(&file).unwrap()));
    db.version = 2;
    for invalid in ["{", &json!(db).to_string()] {
        fs::write(&file, invalid).unwrap();
        let (tx, _) = mpsc::channel();
        let mut store = Store::open(file.clone(), tx);
        store.played(song("New"));
        assert_eq!(fs::read_to_string(&file).unwrap(), invalid)
    }
}
#[test]
fn session_roundtrip_and_empty_rejection() {
    let dir = tempfile::tempdir().unwrap();
    let file = dir.path().join("session.json");
    let empty = Session::default();
    empty.save(&file).unwrap();
    assert!(Session::load(&file).is_none());
    let session = Session {
        queue: vec![song("First"), song("Second")],
        index: 1,
        position: 42.5,
        volume: 0.35,
    };
    session.save(&file).unwrap();
    let restored = Session::load(&file).unwrap();
    assert_eq!(restored.queue.len(), 2);
    assert_eq!(restored.index, 1);
    assert_eq!(restored.position, 42.5);
    assert_eq!(restored.volume, 0.35);
}
#[test]
fn empty_session_replaces_a_saved_queue() {
    let dir = tempfile::tempdir().unwrap();
    let file = dir.path().join("session.json");
    Session {
        queue: vec![song("First")],
        index: 0,
        position: 12.0,
        volume: 0.6,
    }
    .save(&file)
    .unwrap();
    assert!(Session::load(&file).is_some());
    Session {
        queue: Vec::new(),
        index: 0,
        position: 0.0,
        volume: 0.6,
    }
    .save(&file)
    .unwrap();
    assert!(Session::load(&file).is_none());
}
#[test]
fn single_song_play_fills_the_queue() {
    let mut lib = Library::default();
    let (a, b, c, d) = (song("First"), song("Second"), song("Third"), song("Fourth"));
    lib.likes.push(b.clone());
    lib.recent.push(c.clone());
    let q = lib.queue_for(&a, &[a.clone(), d.clone()]);
    assert_eq!(q[0].id, a.id);
    assert_eq!(q.iter().filter(|s| s.id == a.id).count(), 1);
    assert!(q.iter().any(|s| s.id == b.id));
    assert!(q.iter().any(|s| s.id == c.id));
    assert!(q.iter().any(|s| s.id == d.id));
}
#[test]
fn playlists_persist_order_and_deletion() {
    let dir = tempfile::tempdir().unwrap();
    let (tx, _) = mpsc::channel();
    let file = dir.path().join("library.json");
    let mut store = Store::open(file.clone(), tx);
    let p = Player::new().unwrap();
    store.command(&p, "create", json!({"name":"First","song":song("Track")}));
    store.command(&p, "create", json!({"name":"Second"}));
    store.command(&p, "move", json!({"index":1,"to":0}));
    store.command(&p, "rename", json!({"index":0,"name":"Changed"}));
    assert_eq!(Library::read(&file).unwrap().lists[0].name, "Changed");
    store.command(&p, "delete", json!({"index":0}));
    assert_eq!(
        Library::read(&file).unwrap().lists[0].songs[0].title,
        "Track"
    );
}
#[test]
fn transfers_add_without_replacing_anything() {
    let list = |name: &str, songs: Vec<Song>, key: Option<&str>| transfer::List {
        name: name.into(),
        songs,
        key: key.map(str::to_owned),
        album: key.is_some(),
        ..Default::default()
    };
    let (a, b, c) = (song("First"), song("Second"), song("Third"));
    let mut db = Library::default();
    toggle(&mut db.likes, a.clone());
    db.alb(a.clone());
    db.alb(c.clone());
    let twice = vec![a.clone(), b.clone(), a.clone()];
    let done = db.receive(
        vec![
            list("Mix", twice.clone(), None),
            list("", vec![b.clone()], None),
        ],
        false,
    );
    assert_eq!(done[0]["count"], 2);
    assert_eq!(
        db.lists.iter().map(|l| &l.name[..]).collect::<Vec<_>>(),
        ["Mix", "Transferred playlist"]
    );
    assert_ne!(db.lists[0].key, db.lists[1].key);
    assert_eq!((db.likes.len(), db.albums.len()), (1, 2));

    // A release takes in songs that were waiting alone. Transferring it again changes nothing.
    for _ in 0..2 {
        let both = vec![a.clone(), b.clone()];
        db.receive(vec![list("Record", both, Some("deezer:1"))], false);
    }
    assert_eq!(db.albums.len(), 2);
    let release = db.albums.iter().find(|x| x.key == "deezer:1").unwrap();
    assert_eq!((release.songs.len(), release.all.len()), (2, 2));

    db.receive(vec![list("Mix", twice, None)], true);
    let likes = db.likes.iter().map(|s| &s.title[..]).collect::<Vec<_>>();
    assert_eq!(likes, ["First", "Second"]);
    assert_eq!(db.lists.len(), 2);

    // Copying an app again only adds what is new, also after the listener renamed the playlist.
    let copied = |songs: Vec<Song>| {
        let mine = transfer::List {
            likes: true,
            ..list("Liked", songs.clone(), None)
        };
        let theirs = transfer::List {
            album: false,
            ..list("Car", songs, Some("glyph:7"))
        };
        vec![mine, theirs]
    };
    db.receive(copied(vec![a.clone()]), false);
    db.lists[2].name = "Road".into();
    let done = db.receive(copied(vec![a, c]), false);
    assert_eq!(
        (&done[0]["kind"], &done[1]["name"]),
        (&json!("likes"), &json!("Road"))
    );
    assert_eq!((db.likes.len(), db.lists.len()), (3, 3));
    assert_eq!(db.lists[2].songs.len(), 2);
}
#[test]
fn music_from_another_computer_joins_the_library() {
    let (a, b, c) = (song("First"), song("Second"), song("Third"));
    let named = |key: &str, name: &str, songs: &[&Song]| Collection {
        key: key.into(),
        name: name.into(),
        songs: songs.iter().map(|s| (*s).clone()).collect(),
        ..Default::default()
    };
    let mut there = Library {
        likes: vec![a.clone(), b.clone()],
        liked: [(a.id.clone(), 5), (b.id.clone(), 6)].into(),
        recent: vec![c.clone()],
        hidden: vec![c.clone()],
        lists: vec![
            named("1", "Car", &[&b]),
            named("2", "Gym", &[&c]),
            named("3", "Gym", &[&a]),
            Collection {
                rule: "most".into(),
                ..named("4", "Most played", &[])
            },
        ],
        albums: vec![
            Collection {
                all: vec![a.clone(), b.clone(), c.clone()],
                ..named("deezer:1", "Record", &[&a, &b])
            },
            named(&format!("solo:{}", c.id), "Third", &[&c]),
        ],
        ..Default::default()
    };
    there.lists[0].cover = "file:///C:/covers/x.jpg".into();
    there.lists[1].cover = "scene:4".into();
    let sent: Library = serde_json::from_value(json!(there.share())).unwrap();
    assert!(sent.version == 1 && sent.recent.is_empty() && sent.hidden.is_empty());

    let mut here = Library {
        version: 1,
        serial: 1,
        likes: vec![a.clone()],
        liked: [(a.id.clone(), 9)].into(),
        lists: vec![named("1", "Gym", &[&b])],
        ..Default::default()
    };
    here.alb(a.clone());
    for _ in 0..2 {
        // A second copy changes nothing.
        let done = here.join(sent.clone());
        assert_eq!(done.len(), 6);
        let lists = here.lists.iter();
        let lists = lists.map(|l| (&l.key[..], &l.name[..], l.songs.len(), &l.cover[..]));
        assert_eq!(
            lists.collect::<Vec<_>>(),
            [
                ("1", "Gym", 2, ""),
                ("2", "Car", 1, ""),
                ("3", "Gym", 1, ""),
                ("4", "Most played", 0, "")
            ]
        );
        assert_eq!((here.likes.len(), here.liked[&a.id]), (2, 9));
        assert_eq!(here.liked[&b.id], 6);
        // The song that waited alone here, and the one from there, both belong to the release.
        assert_eq!(here.albums.len(), 1);
        assert_eq!(
            (here.albums[0].songs.len(), here.albums[0].all.len()),
            (3, 3)
        );
    }
}
#[test]
fn a_stopped_transfer_saves_nothing() {
    let dir = tempfile::tempdir().unwrap();
    let file = dir.path().join("library.json");
    let (tx, events) = mpsc::channel();
    let mut store = Store::open(file.clone(), tx);
    let p = Player::new().unwrap();
    let list = || transfer::List {
        name: "Mix".into(),
        songs: vec![song("First")],
        ..Default::default()
    };
    let job = Arc::new(AtomicBool::new(false));
    store.transfer = Some(job.clone());
    store.command(&p, "transferStop", Value::Null);
    assert!(job.load(Relaxed) && store.transfer.is_none());
    let late = Done::Transfer(job.clone(), vec![list()], vec![], false);
    store.send.send(late).unwrap();
    store.receive(&p);
    assert!(!file.exists());

    store.transfer = Some(job.clone());
    let kept = Done::Transfer(job, vec![list()], vec![], false);
    store.send.send(kept).unwrap();
    store.receive(&p);
    assert_eq!(Library::read(&file).unwrap().lists[0].songs.len(), 1);
    let last = events.try_iter().filter(|(k, _)| k == "transfer").last();
    assert_eq!(last.unwrap().1["done"][0]["name"], "Mix");
}

#[test]
fn library_tools_keep_order_and_rules() {
    let dir = tempfile::tempdir().unwrap();
    let (tx, rx) = mpsc::channel();
    let file = dir.path().join("library.json");
    // A library written by an earlier version has none of the new fields.
    fs::write(
        &file,
        json!({"version":1,"likes":[song("Old")],"albums":[],"recent":[],"lists":[],"serial":0})
            .to_string(),
    )
    .unwrap();
    let mut store = Store::open(file.clone(), tx);
    let p = Player::new().unwrap();
    let (a, b, c) = (song("A"), song("B"), song("C"));
    store.command(&p, "create", json!({"name":"One","songs":[a, b, c, a]}));
    store.command(&p, "moveSong", json!({"index":0,"from":0,"to":2}));
    let titles = |s: &Store, i: usize| {
        s.db.lists[i]
            .songs
            .iter()
            .map(|s| s.title.clone())
            .collect::<String>()
    };
    assert_eq!(titles(&store, 0), "BCA");
    store.command(&p, "removeAll", json!({"index":0,"songs":[c]}));
    store.command(&p, "addAll", json!({"index":0,"songs":[a, c]}));
    assert_eq!(titles(&store, 0), "BAC");
    // Liking now has a date. The old like has none, so only the new one is from this month.
    store.command(&p, "likeAll", json!({"songs":[a, b, a]}));
    store.command(&p, "create", json!({"name":"Month","rule":"month"}));
    store.command(&p, "create", json!({"name":"Forgotten","rule":"forgotten"}));
    store.command(&p, "add", json!({"index":1,"song":c}));
    let shown = || {
        let mut last = Value::Null;
        for (k, v) in rx.try_iter() {
            if k == "library" {
                last = v
            }
        }
        last
    };
    let view = shown();
    let count = |v: &Value, i: usize| v["lists"][i]["songs"].as_array().unwrap().len();
    assert_eq!((count(&view, 1), count(&view, 2)), (2, 3));
    assert!(store.db.lists[1].songs.is_empty());
    store.command(&p, "unlikeAll", json!({"songs":[a]}));
    assert_eq!(count(&shown(), 1), 1);
    for key in ["list:1", "list:2", "list:1"] {
        store.command(&p, "pin", json!(key));
    }
    assert_eq!(store.db.pins, ["list:2"]);
    store.command(&p, "delete", json!({"index":1}));
    assert!(store.db.pins.is_empty());
    store.command(&p, "mark", json!({"song":b,"at":61.0}));
    store.command(&p, "mark", json!({"song":b,"at":90.0}));
    store.command(&p, "mark", json!({"song":b,"at":61.4}));
    assert_eq!(store.db.marks.len(), 1);
    // A backup brings everything back, and a wrong file changes nothing.
    let spare = dir.path().join("backup.json");
    store.command(&p, "backup", json!(spare.to_str()));
    store.command(&p, "delete", json!({"index":0}));
    let less = json!(store.db);
    fs::write(dir.path().join("wrong.json"), "[1]").unwrap();
    for wrong in ["wrong.json", "missing.json"] {
        store.command(&p, "restore", json!(dir.path().join(wrong).to_str()));
    }
    assert_eq!(json!(store.db), less);
    store.command(&p, "restore", json!(spare.to_str()));
    assert_eq!(titles(&store, 0), "BAC");
    assert_eq!(json!(Library::read(&file).unwrap()), json!(store.db));
    assert_eq!(
        json!(Library::read(&dir.path().join("library-before-restore.json")).unwrap()),
        less
    );
}
#[test]
fn duplicates_leave_other_versions_alone() {
    let titles = [
        "Get Lucky",
        "Get Lucky (feat. Pharrell Williams)",
        "Get Lucky - Remastered 2011",
        "Get Lucky [Official Audio]",
        "Get Lucky (Live)",
        "Get Lucky (Remix)",
        "Get Lucky - Radio Edit",
    ];
    let mut list = titles.map(song).to_vec();
    let mut other = song("Get Lucky (feat. Someone)");
    other.duration = Some(300_000);
    list.push(other);
    let found = twins(&list);
    assert_eq!(found.len(), 1);
    assert_eq!(found[0].0.title, "Get Lucky");
    assert_eq!(found[0].1.len(), 3);
}
#[test]
#[ignore = "uses the network"]
fn live_mix() {
    let p = Player::builder().online().build().unwrap();
    let seeds = ["Daft Punk".to_owned(), "SZA".to_owned()];
    let mix = |seed| gather(&p, &seeds, 30, &HashSet::new(), &mut Rng::new(seed));
    let found = mix(7);
    for s in &found {
        println!("{} - {}", s.artist, s.title)
    }
    assert_eq!(found.len(), 30);
    assert!(found
        .windows(2)
        .all(|w| lead(&w[0].artist) != lead(&w[1].artist)));
    assert_eq!(
        json!(found),
        json!(mix(7)),
        "the same day gives the same mix"
    );
}
