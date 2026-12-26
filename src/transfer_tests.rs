use super::*;
use std::io::Write;

fn one(word: &str) -> Option<(Service, Kind, String)> {
    parse(word).map(|l| (l.service, l.kind, l.id))
}
#[test]
fn reads_links_of_every_service() {
    let good = [
        (
            "https://open.spotify.com/intl-de/playlist/37i9dQZF1DX?si=a",
            Spotify,
            Playlist,
            "37i9dQZF1DX",
        ),
        (
            "spotify:track:4cOdK2wGLETKBW3PvgPWqT",
            Spotify,
            Track,
            "4cOdK2wGLETKBW3PvgPWqT",
        ),
        ("open.spotify.com/album/4aawy", Spotify, Album, "4aawy"),
        (
            "https://www.deezer.com/en/playlist/1313621735",
            Deezer,
            Playlist,
            "1313621735",
        ),
        (
            "https://www.deezer.com/us/profile/5/loved",
            Deezer,
            Likes,
            "5",
        ),
        (
            "https://music.apple.com/gb/playlist/rap-life/pl.abe8",
            Apple,
            Playlist,
            "gb/pl.abe8",
        ),
        (
            "https://music.apple.com/us/album/get-lucky/617154241?i=617154366",
            Apple,
            Track,
            "us/617154366",
        ),
        (
            "https://music.apple.com/us/album/random/617154241",
            Apple,
            Album,
            "us/617154241",
        ),
        (
            "https://soundcloud.com/a/sets/b/s-secret?utm=1",
            SoundCloud,
            Playlist,
            "a/sets/b/s-secret",
        ),
        (
            "https://m.soundcloud.com/flume/likes",
            SoundCloud,
            Likes,
            "flume/likes",
        ),
        (
            "https://soundcloud.com/flume/say-it",
            SoundCloud,
            Track,
            "flume/say-it",
        ),
        (
            "https://link.tryliner.fun/album?id=MPREb_gTA",
            Liner,
            Album,
            "MPREb_gTA",
        ),
        ("https://glyph.my/p/AbC123xy", Glyph, Playlist, "AbC123xy"),
        (
            "http://spotify.link/abc",
            Spotify,
            Short,
            "https://spotify.link/abc",
        ),
    ];
    for (word, service, kind, id) in good {
        assert_eq!(one(word), Some((service, kind, id.into())), "{word}");
    }
    for bad in [
        "hello",
        "https://open.spotify.com.evil.example/playlist/1",
        "https://open.spotify.com/collection/tracks",
        "https://open.spotify.com/playlist/..%2f..",
        "https://music.apple.com/library/playlist/p.abc",
        "https://soundcloud.com/discover/sets/weekly",
        "https://soundcloud.com/flume/tracks",
        "https://link.tryliner.fun/playlist?id=a%26b%3Dc",
        "https://glyph.my/plugins",
        "file:///etc/passwd",
    ] {
        assert_eq!(one(bad), None, "{bad}");
    }
    let text = "Mine: https://open.spotify.com/track/a\nhttps://open.spotify.com/track/b, https://open.spotify.com/track/a";
    assert_eq!(links(text).len(), 2);
}
#[test]
fn reads_spotify_pages() {
    let page = |entity: Value| {
        let data = json!({"props":{"pageProps":{"state":{"data":{"entity":entity}}}}});
        format!("<script id=\"__NEXT_DATA__\" type=\"application/json\">{data}</script>")
    };
    let row = json!({"uri":"spotify:track:x","title":"See You Again","subtitle":"Tyler, The Creator,\u{a0}Kali Uchis","duration":180000});
    let episode = json!({"uri":"spotify:episode:x","title":"Talk","subtitle":"Host"});
    let list = spotify(&page(
        json!({"type":"playlist","name":"Mix","trackList":[row, episode]}),
    ))
    .unwrap();
    assert_eq!((list.name.as_str(), list.songs.len()), ("Mix", 1));
    assert_eq!(list.songs[0].artist, "Tyler, The Creator");
    assert!(list.note.is_empty() && !list.album);
    let long = json!({"type":"playlist","name":"Mix","trackList":vec![row.clone(); 100]});
    assert!(spotify(&page(long)).unwrap().note.contains("first 100"));
    let album = json!({"type":"album","name":"Flower Boy","trackList":[row],"visualIdentity":{"image":[{"maxWidth":64,"url":"https://i/s"},{"maxWidth":640,"url":"https://i/l"}]}});
    let album = spotify(&page(album)).unwrap();
    assert!(album.album && album.songs[0].cover == "https://i/l");
    assert_eq!(album.songs[0].album, "Flower Boy");
    assert!(spotify("<html>Page not found</html>").is_none());
}
#[test]
fn reads_apple_soundcloud_and_deezer() {
    let page = r#"<script type="application/ld+json">{"name":"Hits"}</script><script type="application/json" id="serialized-server-data">[{"trackCount":2,"items":[{"title":"Housewife","duration":208810,"contentDescriptor":{"kind":"song"},"subtitleLinks":[{"title":"Tate McRae"},{"title":"Guest"}],"tertiaryLinks":[{"title":"Single"}],"artwork":{"dictionary":{"url":"https://a/{w}x{h}bb.{f}"}}}]}]</script>"#;
    let list = apple(page).unwrap();
    assert_eq!(
        (list.name.as_str(), list.note.as_str()),
        ("Hits", "1 song could not be read.")
    );
    assert_eq!(
        (list.songs[0].artist.as_str(), list.songs[0].duration),
        ("Tate McRae", Some(208810))
    );
    let found = itunes(r#"{"results":[{"wrapperType":"collection","collectionName":"RAM"},{"kind":"song","trackName":"Get Lucky","artistName":"Daft Punk, Pharrell Williams","collectionArtistName":"Daft Punk","collectionName":"RAM","trackTimeMillis":369000}]}"#).unwrap();
    assert_eq!(
        (found.name.as_str(), found.songs[0].artist.as_str()),
        ("RAM", "Daft Punk")
    );
    let (about, client) = soundcloud(r#"<script>window.__sc_hydration = [{"hydratable":"apiClient","data":{"id":"KKz"}},{"hydratable":"user","data":{"kind":"user"}},{"hydratable":"playlist","data":{"title":"Set"}}];</script>"#).unwrap();
    assert_eq!((text(&about["title"]), client.as_str()), ("Set", "KKz"));
    let credited = upload(&json!({"title":"Cinderella - Live","publisher_metadata":{"artist":"Mac Miller"},"user":{"username":"label"}})).unwrap();
    assert_eq!(
        (credited.artist.as_str(), credited.title.as_str()),
        ("Mac Miller", "Cinderella - Live")
    );
    let loose = upload(&json!({"title":"Flume - Say It","user":{"username":"label"}})).unwrap();
    assert_eq!(
        (loose.artist.as_str(), loose.title.as_str()),
        ("Flume", "Say It")
    );
    let song = deezer(
        &json!({"title":"One","artist":{"name":"A"},"duration":320,"isrc":"X"}),
        &json!({"title":"Record"}),
    )
    .unwrap();
    assert_eq!(
        (song.duration, song.album.as_str()),
        (Some(320_000), "Record")
    );
}
#[test]
fn reads_liner_and_glyph() {
    let page = r#"<img class="art" src="https://a/b?x=1&amp;y=2"><h1 class="title">A &amp; B</h1><p class="sub">Band</p>"#;
    assert_eq!(
        liner(page).unwrap(),
        ["A & B", "Band", "https://a/b?x=1&y=2"]
    );
    let cell = |kind: &str, text: &str| json!({ kind: {"text":{"runs":[{"text":text}]}} });
    let flex = "musicResponsiveListItemFlexColumnRenderer";
    let row = json!({"musicResponsiveListItemRenderer":{
        "flexColumns":[cell(flex, "Song"), {flex:{"text":{}}}],
        "fixedColumns":[cell("musicResponsiveListItemFixedColumnRenderer", "1:02:03")],
        "playlistItemData":{"videoId":"dQw4w9WgXcQ"}}});
    let next = json!({"continuationItemRenderer":{"continuationEndpoint":{"continuationCommand":{"token":"T"}}}});
    let data = json!({"contents":{"musicShelfRenderer":{"contents":[row, next]}}});
    let (songs, token) = music_rows(&data, "Band", "Record", "");
    assert_eq!(
        (songs[0].artist.as_str(), songs[0].duration),
        ("Band", Some(3_723_000))
    );
    assert_eq!(
        songs[0].sources,
        [("youtube".to_string(), "dQw4w9WgXcQ".to_string())]
    );
    assert_eq!(token.as_deref(), Some("T"));

    let code = |raw: &str| {
        let mut z = flate2::write::DeflateEncoder::new(vec![], Default::default());
        z.write_all(raw.as_bytes()).unwrap();
        let packed = z.finish().unwrap();
        format!(
            "glyph:playlist:{}",
            base64::engine::general_purpose::URL_SAFE_NO_PAD.encode(packed)
        )
    };
    let list = glyph(&code(r#"{"v":1,"n":"Trip","t":[{"t":"Song","a":"Band","s":"audius","i":"../x","d":180000},{"t":"","a":"x","s":"audius","i":"1"}]}"#)).unwrap();
    assert_eq!((list.name.as_str(), list.songs.len()), ("Trip", 1));
    assert!(list.songs[0].sources.is_empty());
    assert!(glyph("glyph:playlist:%%%").is_none());
    assert!(glyph(&code("{")).is_none());
}
#[test]
fn liner_pages_list_their_songs() {
    let page = r#"<p class="meta"><span>1,002 tracks</span><span>1 h</span></p>
        <a class="row" href="liner://track?id=dQw4w9WgXcQ"><img class="thumb" src="https://a/b?x=1&amp;y=2"><span class="name"><span class="e" title="Explicit">E</span>A &amp; B</span><span class="by">Band</span></span><span class="dur">1:15</span></a>
        <a class="row" href="liner://track?id=sc:12"><span class="name">Other</span><span class="by"></span></a>"#;
    let (songs, total) = liner_rows(page, "Maker", "", "");
    assert_eq!((songs.len(), total), (2, 1002));
    assert_eq!(
        (songs[0].title.as_str(), songs[0].artist.as_str()),
        ("A & B", "Band")
    );
    assert_eq!(songs[0].duration, Some(75_000));
    assert_eq!(songs[0].sources[0].1, "dQw4w9WgXcQ");
    assert_eq!(songs[1].artist, "Maker");
    assert!(songs[1].sources.is_empty());
}
#[test]
fn copies_apps_on_this_computer() {
    let dir = tempfile::tempdir().unwrap();
    let liner = dir.path().join("liner");
    assert!(glyph_app(dir.path()).is_none());
    fs::create_dir_all(liner.join("saved-tracks")).unwrap();
    let saved = liner.join("saved-tracks").join("library.json");
    fs::write(&saved, r#"[{"trackId":"dQw4w9WgXcQ","title":"One","artists":"Band","durationMs":1000,"key":"x"},{"trackId":"y"}]"#).unwrap();
    let store = liner.join("Local Storage").join("leveldb");
    fs::create_dir_all(&store).unwrap();
    let lists = r#"{"list":{"playlists":[{"id":"a-1","title":"Ünder ♥","isPublic":true,"trackCount":2},{"id":"../b","title":"Bad"},{"id":"c","title":"Empty","trackCount":0}]}}"#;
    let mut value = vec![0];
    value.extend(lists.encode_utf16().flat_map(u16::to_le_bytes));
    // Liner may be running, so its database stays open and locked here.
    let mut db = rusty_leveldb::DB::open(&store, Default::default()).unwrap();
    db.put(b"_file://\0\x01liner_playlists_list_v1", &value)
        .unwrap();
    db.flush().unwrap();
    let app = liner_app(&liner).unwrap();
    assert_eq!(app.failed, [""; 0]);
    assert_eq!(app.likes.songs.len(), 1);
    assert_eq!(app.likes.songs[0].sources[0].1, "dQw4w9WgXcQ");
    assert_eq!(app.away, [("a-1".into(), "Ünder ♥".into(), true)]);
    fs::write(&saved, "[{").unwrap();
    assert_eq!(liner_app(&liner).unwrap().failed.len(), 1);

    let track = |t: &str| json!({"id":"dQw4w9WgXcQ","source":"youtube","title":t,"artist":"Band"});
    let library = json!({"liked":[track("New"), track("Old")],"playlists":[{"id":"7","name":"Car","tracks":[track("New")]},{"id":"8","name":"Copy","local_only":true,"tracks":[track("New")]},{"id":"9","name":"Empty","tracks":[]}]});
    let device = json!([{"id":"8","name":"Copy","local_only":true,"tracks":[track("Old")]}]);
    fs::write(dir.path().join("library.json"), library.to_string()).unwrap();
    fs::write(dir.path().join("local-playlists.json"), device.to_string()).unwrap();
    let app = glyph_app(dir.path()).unwrap();
    let likes = app.likes.songs.iter().map(|s| &s.title[..]);
    assert_eq!(likes.collect::<Vec<_>>(), ["Old", "New"]);
    let keys = app.lists.iter().map(|l| l.key.as_deref().unwrap());
    assert_eq!(keys.collect::<Vec<_>>(), ["glyph:7", "glyph:8"]);
}
#[test]
fn covers_need_the_same_recording() {
    let make = |title: &str, artist: &str, ms| song(title, artist, "", "", Some(ms)).unwrap();
    let a = make("Bohemian Rhapsody - Remastered 2011", "Queen", 354_000);
    assert!(same_recording(
        &a,
        &make("Bohemian Rhapsody", "QUEEN", 355_000)
    ));
    assert!(!same_recording(
        &a,
        &make("Bohemian Rhapsody (Live Aid)", "Queen", 354_000)
    ));
    assert!(!same_recording(
        &a,
        &make("Bohemian Rhapsody", "Queen", 148_000)
    ));
    assert!(!same_recording(
        &a,
        &make("Bohemian Rhapsody", "Cover Band", 354_000)
    ));
}
/// Page formats change without notice. Check them with `cargo test --locked live -- --ignored --nocapture`.
#[test]
#[ignore = "needs the network"]
fn live() {
    let player = Player::new().unwrap();
    let links = std::env::var("TRANSFER_LINKS").unwrap_or_else(|_| {
        "https://open.spotify.com/playlist/37i9dQZF1DXcBWIGoYBM5M https://open.spotify.com/album/4aawyAB9vmqN3uQ7FjRGTy
         https://www.deezer.com/playlist/1313621735 https://www.deezer.com/album/302127
         https://music.apple.com/us/playlist/a-list-pop/pl.5ee8333dbe944d9f9151e97d92d1ead9 https://music.apple.com/us/album/random-access-memories/617154241
         https://soundcloud.com/soundcloud-hustle/sets/drippin-best-rap-right-now https://soundcloud.com/flume/likes
         https://link.tryliner.fun/playlist?id=PLFgquLnL59alCl_2TQvOiD5Vgm1hCaGSI https://link.tryliner.fun/album?id=MPREb_4pL8gzRtw1p".into()
    });
    let wanted = self::links(&links).len();
    let (lists, failed) = read(&player, &links, &AtomicBool::new(false), &|_, _, _| {});
    for l in &lists {
        let covers = l
            .songs
            .iter()
            .filter(|s| s.cover.starts_with("https://"))
            .count();
        println!(
            "{} | {} songs, {covers} covers | album {} {:?} | {}",
            l.name,
            l.songs.len(),
            l.album,
            l.key,
            l.note
        );
        println!(
            "    {:?}",
            l.songs
                .first()
                .map(|s| (&s.artist, &s.title, &s.album, s.duration, &s.sources))
        );
        assert!(l.songs.len() > 1);
    }
    println!("failed {failed:?}");
    assert_eq!((lists.len(), failed.len()), (wanted, 0));
}
