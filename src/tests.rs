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
            songs: vec![],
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
