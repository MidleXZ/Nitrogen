//! Reads public playlists, albums and songs from other music services, and the libraries that
//! Liner and Glyph keep on this computer. It needs no account and downloads no audio. Glyph's importers (github.com/glyphmusic/apps, MIT) mapped most formats.
use super::{json, thread, Player, Song, Value};
use base64::Engine;
use glyph_framework::{Hit, Lookup, ProviderError};
use reqwest::{RequestBuilder, Url};
use std::{
    collections::{HashMap, HashSet},
    fs,
    io::{Read, Write},
    path::Path,
    sync::atomic::{AtomicBool, Ordering::Relaxed},
    time::{Duration, Instant},
};

const PAGE_BYTES: usize = 24 * 1024 * 1024;
const MOST_SONGS: usize = 10_000;
/// The only hosts a pasted link, a redirect or a next page may lead to.
const HOSTS: [&str; 19] = [
    "open.spotify.com",
    "spotify.link",
    "spotify.app.link",
    "deezer.com",
    "www.deezer.com",
    "api.deezer.com",
    "link.deezer.com",
    "deezer.page.link",
    "dzr.page.link",
    "music.apple.com",
    "itunes.apple.com",
    "soundcloud.com",
    "www.soundcloud.com",
    "m.soundcloud.com",
    "on.soundcloud.com",
    "api-v2.soundcloud.com",
    "link.tryliner.fun",
    "music.youtube.com",
    "api.glyph.my",
];

#[derive(Clone, Copy, Debug, PartialEq, Eq, Hash)]
enum Service {
    Spotify,
    Deezer,
    Apple,
    SoundCloud,
    Liner,
    Glyph,
}
use Service::*;
impl Service {
    fn name(self) -> &'static str {
        match self {
            Spotify => "Spotify",
            Deezer => "Deezer",
            Apple => "Apple Music",
            SoundCloud => "SoundCloud",
            Liner => "Liner",
            Glyph => "Glyph",
        }
    }
}
#[derive(Clone, Copy, Debug, PartialEq, Eq, Hash)]
enum Kind {
    Track,
    Playlist,
    Album,
    Likes,
    /// A Glyph playlist code, which holds its songs itself.
    Code,
    /// A share link that redirects to the real one.
    Short,
}
use Kind::*;
#[derive(Clone, Debug, PartialEq, Eq, Hash)]
struct Link {
    service: Service,
    kind: Kind,
    id: String,
}

#[derive(Debug, Default)]
pub struct List {
    pub name: String,
    pub songs: Vec<Song>,
    pub album: bool,
    /// Liked songs of another app, which join Liked Songs.
    pub likes: bool,
    /// Catalog identity of an album, once it is known, or of a playlist that can be copied again.
    pub key: Option<String>,
    pub note: String,
}

fn plain(id: &str) -> bool {
    !id.is_empty()
        && id.len() <= 200
        && !id.starts_with('.')
        && id
            .bytes()
            .all(|b| b.is_ascii_alphanumeric() || b"-_.".contains(&b))
}

fn parse(word: &str) -> Option<Link> {
    let link = |service, kind, id: String| Some(Link { service, kind, id });
    if word.starts_with("glyph:playlist:") {
        return link(Glyph, Code, word.into());
    }
    let web = if let Some(rest) = word.strip_prefix("spotify:") {
        format!("https://open.spotify.com/{}", rest.replace(':', "/"))
    } else {
        let bare = word.strip_prefix("http://").unwrap_or(word);
        format!("https://{}", bare.trim_start_matches("https://"))
    };
    let url = Url::parse(&web).ok()?;
    let host = url.host_str()?.trim_start_matches("www.");
    let path = url
        .path_segments()?
        .filter(|s| !s.is_empty())
        .collect::<Vec<_>>();
    let query = |key: &str| {
        let found = url.query_pairs().find(|(k, _)| k == key)?.1.into_owned();
        plain(&found).then_some(found)
    };
    let after = |names: &[(&str, Kind)]| {
        names.iter().find_map(|(name, kind)| {
            let at = path.iter().position(|s| s == name)?;
            let id = path.get(at + 1).filter(|id| plain(id))?;
            Some((*kind, id.to_string()))
        })
    };
    match host {
        "open.spotify.com" => {
            let (kind, id) = after(&[("playlist", Playlist), ("album", Album), ("track", Track)])?;
            link(Spotify, kind, id)
        }
        "deezer.com" => {
            let (kind, id) = after(&[
                ("playlist", Playlist),
                ("album", Album),
                ("track", Track),
                ("profile", Likes),
            ])?;
            link(Deezer, kind, id)
        }
        "music.apple.com" | "itunes.apple.com" => {
            let country = path.first().filter(|c| c.len() == 2 && plain(c));
            let id = path.last().filter(|id| plain(id))?;
            let (kind, id) = if path.contains(&"library") {
                return None;
            } else if let Some(song) = query("i") {
                (Track, song)
            } else if path.contains(&"song") {
                (Track, id.to_string())
            } else if path.contains(&"album") {
                (Album, id.trim_start_matches("id").to_string())
            } else if path.contains(&"playlist") && id.starts_with("pl.") {
                (Playlist, id.to_string())
            } else {
                return None;
            };
            link(Apple, kind, format!("{}/{id}", country.unwrap_or(&"us")))
        }
        "soundcloud.com" | "m.soundcloud.com" if path.iter().all(|s| plain(s)) => {
            const PAGES: [&str; 12] = [
                "discover",
                "search",
                "you",
                "stream",
                "tracks",
                "albums",
                "sets",
                "reposts",
                "followers",
                "following",
                "popular-tracks",
                "comments",
            ];
            let kind = match path[..] {
                [user, ..] if PAGES.contains(&user) => return None,
                [_, "likes"] => Likes,
                [_, "sets", _, ..] => Playlist,
                [_, page] if PAGES.contains(&page) => return None,
                [_, _] | [_, _, _] => Track,
                _ => return None,
            };
            link(SoundCloud, kind, path.join("/"))
        }
        "link.tryliner.fun" => {
            let kind = match path[..] {
                ["playlist"] => Playlist,
                ["album"] => Album,
                ["track"] => Track,
                _ => return None,
            };
            link(Liner, kind, query("id")?)
        }
        "glyph.my" | "api.glyph.my" => match path[..] {
            ["p", id] if plain(id) => link(Glyph, Playlist, id.into()),
            _ => None,
        },
        "spotify.link" | "spotify.app.link" if !path.is_empty() => link(Spotify, Short, web),
        "link.deezer.com" | "deezer.page.link" | "dzr.page.link" if !path.is_empty() => {
            link(Deezer, Short, web)
        }
        "on.soundcloud.com" if !path.is_empty() => link(SoundCloud, Short, web),
        _ => None,
    }
}

/// Every music link in a text, in order and once.
fn links(text: &str) -> Vec<Link> {
    let mut seen = HashSet::new();
    text.split(|c: char| c.is_whitespace() || "\"'<>,;()".contains(c))
        .filter_map(parse)
        .filter(|l| seen.insert(l.clone()))
        .collect()
}

fn text(v: &Value) -> &str {
    v.as_str().unwrap_or_default().trim()
}
fn array(v: &Value) -> &[Value] {
    v.as_array().map_or(&[], Vec::as_slice)
}
/// The first value stored under this key, however deep.
fn find<'a>(v: &'a Value, key: &str) -> Option<&'a Value> {
    match v {
        Value::Object(o) => o.get(key).or_else(|| o.values().find_map(|x| find(x, key))),
        Value::Array(a) => a.iter().find_map(|x| find(x, key)),
        _ => None,
    }
}
fn between<'a>(page: &'a str, start: &str, end: &str) -> Option<&'a str> {
    let rest = page.split_once(start)?.1;
    Some(rest.split_once(end)?.0)
}
/// The JSON inside the script tag that carries this marker.
fn script(page: &str, marker: &str) -> Option<Value> {
    let tag = &page[page.find(marker)?..];
    serde_json::from_str(between(tag, ">", "</script>")?).ok()
}
fn unescape(html: &str) -> String {
    html.trim()
        .replace("&lt;", "<")
        .replace("&gt;", ">")
        .replace("&quot;", "\"")
        .replace("&#39;", "'")
        .replace("&#x27;", "'")
        .replace("&amp;", "&")
}
fn song(title: &str, artist: &str, album: &str, cover: &str, ms: Option<u64>) -> Option<Song> {
    let own = |s: &str| (!s.trim().is_empty()).then(|| s.trim().to_owned());
    Some(Song::from(&Hit {
        title: own(title)?,
        artist: own(artist)?,
        album: own(album),
        cover_url: own(cover),
        duration_ms: ms.filter(|ms| *ms > 0),
        ..Hit::default()
    }))
}
fn youtube(mut song: Song, id: &str) -> Song {
    if id.len() == 11 && plain(id) {
        song.sources = vec![("youtube".into(), id.into())];
        if song.cover.is_empty() {
            song.cover = format!("https://i.ytimg.com/vi/{id}/hqdefault.jpg");
        }
    }
    song
}

fn spotify(page: &str) -> Option<List> {
    let data = script(page, "\"__NEXT_DATA__\"")?;
    let entity = &data["props"]["pageProps"]["state"]["data"]["entity"];
    let name = text(&entity["name"]).to_owned();
    let cover = array(&entity["visualIdentity"]["image"])
        .iter()
        .max_by_key(|i| i["maxWidth"].as_u64())
        .map_or("", |i| text(&i["url"]));
    let kind = text(&entity["type"]);
    if kind == "track" {
        let artist = text(&entity["artists"][0]["name"]);
        let one = song(&name, artist, "", cover, entity["duration"].as_u64())?;
        return Some(List {
            name,
            songs: vec![one],
            ..List::default()
        });
    }
    let album = kind == "album";
    let rows = array(&entity["trackList"]);
    let songs = rows
        .iter()
        .filter(|t| text(&t["uri"]).starts_with("spotify:track:"))
        .filter_map(|t| {
            // Names are joined with a comma and a hard space. Artists may contain plain commas.
            let artist = text(&t["subtitle"]).split(",\u{a0}").next()?;
            let (of, art) = if album { (&name[..], cover) } else { ("", "") };
            song(text(&t["title"]), artist, of, art, t["duration"].as_u64())
        })
        .collect::<Vec<_>>();
    let note = if !album && rows.len() >= 100 {
        "Spotify links only share the first 100 songs. To get the rest, copy the songs in Spotify and paste them here."
    } else {
        ""
    };
    Some(List {
        name,
        songs,
        album,
        note: note.into(),
        ..List::default()
    })
}

fn deezer(row: &Value, album: &Value) -> Option<Song> {
    let album = if row["album"].is_object() {
        &row["album"]
    } else {
        album
    };
    let mut found = song(
        text(&row["title"]),
        text(&row["artist"]["name"]),
        text(&album["title"]),
        text(&album["cover_big"]),
        row["duration"].as_u64().map(|s| s * 1000),
    )?;
    found.isrc = row["isrc"].as_str().map(str::to_owned);
    Some(found)
}

/// Songs and albums from Apple's public lookup service.
fn itunes(body: &str) -> Option<List> {
    let data = serde_json::from_str::<Value>(body).ok()?;
    let rows = array(&data["results"]);
    let songs = rows
        .iter()
        .filter(|r| r["kind"] == "song")
        .filter_map(|r| {
            let (all, main) = (text(&r["artistName"]), text(&r["collectionArtistName"]));
            let artist = if !main.is_empty() && all.starts_with(main) {
                main
            } else {
                all
            };
            song(
                text(&r["trackName"]),
                artist,
                text(&r["collectionName"]),
                text(&r["artworkUrl100"]),
                r["trackTimeMillis"].as_u64(),
            )
        })
        .collect::<Vec<_>>();
    Some(List {
        name: text(&rows.first()?["collectionName"]).into(),
        songs,
        album: true,
        ..List::default()
    })
}

fn apple(page: &str) -> Option<List> {
    fn collect(v: &Value, out: &mut Vec<Song>) {
        match v {
            Value::Object(o)
                if v["contentDescriptor"]["kind"] == "song" && o.contains_key("title") =>
            {
                let artist = match text(&v["subtitleLinks"][0]["title"]) {
                    "" => text(&v["artistName"]),
                    first => first,
                };
                out.extend(song(
                    text(&v["title"]),
                    artist,
                    text(&v["tertiaryLinks"][0]["title"]),
                    &text(&v["artwork"]["dictionary"]["url"])
                        .replace("{w}x{h}bb.{f}", "600x600bb.jpg"),
                    v["duration"].as_u64(),
                ))
            }
            Value::Object(o) => o.values().for_each(|x| collect(x, out)),
            Value::Array(a) => a.iter().for_each(|x| collect(x, out)),
            _ => {}
        }
    }
    let data = script(page, "\"serialized-server-data\"")?;
    let mut songs = vec![];
    collect(&data, &mut songs);
    let total = find(&data, "trackCount").and_then(Value::as_u64);
    let about = script(page, "application/ld+json").unwrap_or_default();
    Some(List {
        name: text(&about["name"]).into(),
        note: missing(songs.len(), total.unwrap_or_default() as usize),
        songs,
        ..List::default()
    })
}
fn missing(got: usize, total: usize) -> String {
    match total.saturating_sub(got) {
        0 => String::new(),
        1 => "1 song could not be read.".into(),
        n => format!("{n} songs could not be read."),
    }
}

/// The data a SoundCloud page starts with, and the public client ID its own requests use.
fn soundcloud(page: &str) -> Option<(Value, String)> {
    let data: Value =
        serde_json::from_str(between(page, "window.__sc_hydration = ", ";</script>")?).ok()?;
    let part = |name: &str| {
        array(&data)
            .iter()
            .find(|p| p["hydratable"] == name)
            .map(|p| &p["data"])
    };
    let client = text(&part("apiClient")?["id"]).to_owned();
    let main = part("playlist").or(part("sound")).or(part("user"))?;
    plain(&client).then(|| (main.clone(), client))
}
fn upload(row: &Value) -> Option<Song> {
    let label = &row["publisher_metadata"];
    let (mut title, mut artist) = (text(&row["title"]), text(&label["artist"]));
    if artist.is_empty() {
        // Uploads without credits usually put them in the title.
        (artist, title) = title
            .split_once(" - ")
            .unwrap_or((text(&row["user"]["username"]), title));
    }
    let mut found = song(
        title,
        artist,
        text(&label["album_title"]),
        &text(&row["artwork_url"]).replace("-large.", "-t500x500."),
        row["full_duration"].as_u64(),
    )?;
    found.isrc = label["isrc"].as_str().map(str::to_owned);
    Some(found)
}

/// Title, artist line and artwork of a Liner page.
fn liner(page: &str) -> Option<[String; 3]> {
    let field = |start, end| between(page, start, end).map(unescape);
    Some([
        field("<h1 class=\"title\">", "</h1>")?,
        field("<p class=\"sub\">", "</p>").unwrap_or_default(),
        field("class=\"art\" src=\"", "\"").unwrap_or_default(),
    ])
}
/// The songs a Liner page lists, and how many it says there are.
fn liner_rows(page: &str, by: &str, album: &str, art: &str) -> (Vec<Song>, usize) {
    let songs = page.split("href=\"liner://track?id=").skip(1);
    let songs = songs.filter_map(|row| {
        let (id, row) = row.split_once("</a>")?.0.split_once('"')?;
        let field = |start, end| between(row, start, end).map(unescape);
        // An explicit song has a badge in front of its name.
        let name = row.split_once("class=\"name\">")?.1;
        let name = name
            .strip_prefix("<span class=\"e\" title=\"Explicit\">E</span>")
            .unwrap_or(name);
        let artist = field("class=\"by\">", "<").filter(|a| !a.is_empty());
        let found = song(
            &unescape(name.split('<').next()?),
            artist.as_deref().unwrap_or(by),
            album,
            field("class=\"thumb\" src=\"", "\"")
                .as_deref()
                .unwrap_or(art),
            field("class=\"dur\">", "<").as_deref().and_then(clock),
        )?;
        Some(youtube(found, id))
    });
    let total = between(page, "<p class=\"meta\"><span>", " track");
    let total = total.and_then(|n| n.replace(',', "").parse().ok());
    (songs.collect(), total.unwrap_or_default())
}
fn clock(time: &str) -> Option<u64> {
    let seconds = time.split(':').try_fold(0u64, |sum, part| {
        sum.checked_mul(60)?.checked_add(part.trim().parse().ok()?)
    })?;
    seconds.checked_mul(1000)
}
/// Rows of a YouTube Music list, which is what Liner's IDs name, and the token of the next page.
fn music_rows(data: &Value, by: &str, album: &str, art: &str) -> (Vec<Song>, Option<String>) {
    let items = ["musicPlaylistShelfRenderer", "musicShelfRenderer"]
        .iter()
        .find_map(|shelf| Some(&find(data, shelf)?["contents"]))
        .or_else(|| find(data, "continuationItems"))
        .map_or(&[][..], array);
    let songs = items
        .iter()
        .filter_map(|item| {
            let row = &item["musicResponsiveListItemRenderer"];
            let column = |i: usize| {
                &row["flexColumns"][i]["musicResponsiveListItemFlexColumnRenderer"]["text"]["runs"]
                    [0]["text"]
            };
            let artist = match text(column(1)) {
                "" => by,
                name => name,
            };
            let time = &row["fixedColumns"][0]["musicResponsiveListItemFixedColumnRenderer"]
                ["text"]["runs"][0]["text"];
            let found = song(text(column(0)), artist, album, art, clock(text(time)))?;
            Some(youtube(found, text(&row["playlistItemData"]["videoId"])))
        })
        .collect();
    let next = items
        .iter()
        .find_map(|i| find(&i["continuationItemRenderer"], "token"));
    (songs, next.map(|t| text(t).to_owned()))
}

/// A Glyph playlist code: base64url, deflate, then JSON.
fn glyph(code: &str) -> Option<List> {
    let packed = base64::engine::general_purpose::URL_SAFE_NO_PAD
        .decode(code.strip_prefix("glyph:playlist:")?.trim_end_matches('='))
        .ok()?;
    let mut raw = vec![];
    flate2::read::DeflateDecoder::new(&packed[..])
        .take(4 * 1024 * 1024)
        .read_to_end(&mut raw)
        .ok()?;
    let data = serde_json::from_slice::<Value>(&raw).ok()?;
    let songs = array(&data["t"])
        .iter()
        .filter_map(|t| {
            let mut found = song(
                text(&t["t"]),
                text(&t["a"]),
                text(&t["al"]),
                "",
                t["d"].as_u64(),
            )?;
            found.isrc = t["isrc"].as_str().map(str::to_owned);
            Some(if text(&t["s"]).eq_ignore_ascii_case("youtube") {
                youtube(found, text(&t["i"]))
            } else {
                found
            })
        })
        .collect();
    Some(List {
        name: text(&data["n"]).chars().take(100).collect(),
        songs,
        ..List::default()
    })
}

/// What an app on this computer keeps in its own files.
#[derive(Default)]
struct App {
    likes: List,
    lists: Vec<List>,
    /// Playlists whose songs are only on the service: ID, name and whether anyone may see them.
    away: Vec<(String, String, bool)>,
    failed: Vec<String>,
}
fn file(path: &Path) -> Option<Value> {
    serde_json::from_slice(&fs::read(path).ok()?).ok()
}
/// One value a desktop web app saved in Local Storage. The app may be running and holds a lock on
/// its files, so this opens a copy of them in memory.
fn stored(folder: &Path, key: &str) -> Option<Value> {
    let copy = Path::new("nitrogen-copy");
    let mut options = rusty_leveldb::in_memory();
    options.create_if_missing = false;
    for entry in fs::read_dir(folder).ok()? {
        let entry = entry.ok()?;
        let name = entry.file_name();
        if !name.to_string_lossy().starts_with("LO") {
            let mut to = options.env.open_writable_file(&copy.join(&name)).ok()?;
            to.write_all(&fs::read(entry.path()).ok()?).ok()?;
        }
    }
    let mut store = rusty_leveldb::DB::open(copy, options).ok()?;
    let Some(value) = store.get(format!("_file://\0\u{1}{key}").as_bytes()) else {
        return Some(Value::Null);
    };
    // The first byte names the encoding: 1 for Latin-1, 0 for UTF-16.
    let (kind, value) = value.split_first()?;
    let raw: String = if *kind == 1 {
        value.iter().map(|b| *b as char).collect()
    } else {
        let units = value.as_chunks::<2>().0.iter();
        let units = units.map(|b| u16::from_le_bytes(*b));
        String::from_utf16(&units.collect::<Vec<_>>()).ok()?
    };
    serde_json::from_str(&raw).ok()
}
/// Liner saves liked songs for offline use and lists them in a file. It only stores the names of
/// playlists. Its login is in the same folder and is never read.
fn liner_app(folder: &Path) -> Option<App> {
    let mut app = App::default();
    let saved = folder.join("saved-tracks").join("library.json");
    if let Some(saved) = file(&saved) {
        let songs = array(&saved).iter().filter_map(|s| {
            let found = song(
                text(&s["title"]),
                text(&s["artists"]),
                text(&s["album"]),
                text(&s["coverUrl"]),
                s["durationMs"].as_u64(),
            )?;
            Some(youtube(found, text(&s["trackId"])))
        });
        app.likes.songs = songs.collect();
    } else if saved.exists() {
        app.failed
            .push("Liner’s liked songs could not be read. Try again in a moment.".into())
    }
    let store = folder.join("Local Storage").join("leveldb");
    if let Some(lists) = stored(&store, "liner_playlists_list_v1") {
        let lists = array(&lists["list"]["playlists"]).iter();
        app.away = lists
            .filter(|l| plain(text(&l["id"])) && l["trackCount"] != 0)
            .map(|l| {
                let name = text(&l["title"]).to_owned();
                (text(&l["id"]).to_owned(), name, l["isPublic"] == true)
            })
            .collect()
    } else if store.exists() {
        app.failed
            .push("Liner’s playlists could not be read. Close Liner and try again.".into())
    }
    Some(app)
}
fn glyph_app(folder: &Path) -> Option<App> {
    // Every Glyph account has its own library. The one in use was saved last.
    let accounts = fs::read_dir(folder.join("accounts")).into_iter().flatten();
    let library = accounts
        .filter_map(|a| Some(a.ok()?.path()))
        .chain([folder.to_owned(), folder.join("guest")])
        .map(|f| f.join("library.json"))
        .filter_map(|f| Some((fs::metadata(&f).ok()?.modified().ok()?, f)))
        .max()?
        .1;
    let Some(data) = file(&library) else {
        return Some(App {
            failed: vec!["Glyph’s library could not be read. Try again in a moment.".into()],
            ..App::default()
        });
    };
    let read = |t: &Value| {
        let mut found = song(
            text(&t["title"]),
            text(&t["artist"]),
            text(&t["album"]),
            text(&t["cover_url"]),
            t["duration_ms"].as_u64(),
        )?;
        found.isrc = t["isrc"].as_str().map(str::to_owned);
        Some(if t["source"] == "youtube" {
            youtube(found, text(&t["id"]))
        } else {
            found
        })
    };
    // Playlists that stay on this device are in a file of their own.
    let device = file(&folder.join("local-playlists.json")).unwrap_or_default();
    let lists = array(&data["playlists"]).iter();
    let lists = lists
        .filter(|l| l["local_only"] != true)
        .chain(array(&device));
    Some(App {
        likes: List {
            // Glyph puts the newest first, Nitrogen the oldest.
            songs: array(&data["liked"])
                .iter()
                .rev()
                .filter_map(read)
                .collect(),
            ..List::default()
        },
        lists: lists
            .map(|l| List {
                name: text(&l["name"]).into(),
                songs: array(&l["tracks"]).iter().filter_map(read).collect(),
                key: Some(format!("glyph:{}", text(&l["id"]))),
                ..List::default()
            })
            .filter(|l| !l.songs.is_empty())
            .collect(),
        ..App::default()
    })
}
fn app(service: Service) -> Option<App> {
    match service {
        Liner => liner_app(&dirs::config_dir()?.join("@liner").join("client")),
        Glyph => glyph_app(&dirs::data_dir()?.join("glyph")),
        _ => None,
    }
}
/// The apps on this computer that have something to copy.
pub fn apps() -> Value {
    let found = [Liner, Glyph].into_iter().filter_map(|service| {
        let app = app(service)?;
        let (likes, lists) = (app.likes.songs.len(), app.lists.len() + app.away.len());
        (likes + lists > 0).then(|| json!({"name": service.name(), "likes": likes, "lists": lists}))
    });
    found.collect()
}

type Reply = Result<(Url, String), String>;
struct Web<'a> {
    player: &'a Player,
    http: reqwest::Client,
    stop: &'a AtomicBool,
}
impl<'a> Web<'a> {
    fn new(player: &'a Player, stop: &'a AtomicBool) -> Result<Self, String> {
        let follow = reqwest::redirect::Policy::custom(|to| {
            let known = to.url().host_str().is_some_and(|h| HOSTS.contains(&h));
            if !known || to.previous().len() > 6 {
                to.error("unexpected redirect")
            } else {
                to.follow()
            }
        });
        let http = reqwest::Client::builder()
            .https_only(true)
            .redirect(follow)
            .timeout(Duration::from_secs(20))
            .user_agent("Mozilla/5.0 (compatible)")
            .build()
            .map_err(|_| "Could not start a secure connection.")?;
        Ok(Self { player, http, stop })
    }
    fn ask(&self, request: RequestBuilder) -> Lookup<(Url, String)> {
        self.player.lookup(|_| async move {
            let failed = |e: reqwest::Error| {
                ProviderError::Other(if e.is_redirect() {
                    "The link leads to another site.".into()
                } else {
                    "The service could not be reached. Check your connection.".into()
                })
            };
            let mut reply = request.send().await.map_err(failed)?;
            match reply.status().as_u16() {
                200..=299 => {}
                429 | 503 => {
                    let wait = reply.headers().get("retry-after");
                    let wait = wait.and_then(|w| w.to_str().ok()?.parse().ok());
                    return Err(ProviderError::RetryAfter(Duration::from_secs(
                        wait.unwrap_or(5),
                    )));
                }
                400..=499 => return Err(ProviderError::Unavailable),
                code => {
                    return Err(ProviderError::Other(format!(
                        "The service answered with error {code}."
                    )))
                }
            }
            let mut body = vec![];
            while let Some(part) = reply.chunk().await.map_err(failed)? {
                if body.len() + part.len() > PAGE_BYTES {
                    return Err(ProviderError::Other("The page is too large.".into()));
                }
                body.extend_from_slice(&part);
            }
            let body = String::from_utf8_lossy(&body).into_owned();
            // Deezer reports its request limit inside a normal answer.
            if body.starts_with("{\"error\"") && body.contains("\"code\":4}") {
                return Err(ProviderError::RetryAfter(Duration::from_secs(5)));
            }
            Ok((reply.url().clone(), body))
        })
    }
    /// Sends requests in groups, each taking at least `pace`, and waits when a service asks for it.
    fn each(
        &self,
        count: usize,
        group: usize,
        pace: Duration,
        request: impl Fn(usize) -> RequestBuilder,
        mut done: impl FnMut(usize, Reply),
    ) {
        for start in (0..count).step_by(group) {
            let began = Instant::now();
            let mut left = (start..count.min(start + group)).collect::<Vec<_>>();
            for attempt in 0.. {
                if self.stop.load(Relaxed) {
                    return;
                }
                let asked = left.drain(..).map(|i| (i, self.ask(request(i))));
                let mut pause = Duration::ZERO;
                for (i, lookup) in asked.collect::<Vec<_>>() {
                    match lookup.wait() {
                        Err(ProviderError::RetryAfter(wait)) if attempt < 4 => {
                            pause = pause.max(*wait);
                            left.push(i)
                        }
                        Err(ProviderError::RetryAfter(_)) => done(
                            i,
                            Err("The service is busy. Try again in a few minutes.".into()),
                        ),
                        Err(ProviderError::Unavailable) => {
                            done(i, Err("It is private or no longer exists.".into()))
                        }
                        reply => done(i, reply.clone().map_err(|e| e.to_string())),
                    }
                }
                if left.is_empty() {
                    break;
                }
                thread::sleep(pause.min(Duration::from_secs(60)))
            }
            if start + group < count {
                thread::sleep(pace.saturating_sub(began.elapsed()))
            }
        }
    }
    fn send(&self, request: impl Fn() -> RequestBuilder) -> Reply {
        let mut out = Err("Stopped.".into());
        self.each(1, 1, Duration::ZERO, |_| request(), |_, reply| out = reply);
        out
    }
    fn page(&self, url: &str) -> Result<String, String> {
        Ok(self.send(|| self.http.get(url))?.1)
    }
    fn json(&self, url: &str) -> Result<Value, String> {
        serde_json::from_str(&self.page(url)?).map_err(|_| UNREADABLE.into())
    }

    fn list(&self, link: &Link) -> Result<List, String> {
        let id = &link.id;
        let read = |list: Option<List>| list.ok_or_else(|| UNREADABLE.to_owned());
        match (link.service, link.kind) {
            (Spotify, kind) => {
                let kind = if kind == Album { "album" } else { "playlist" };
                read(spotify(&self.page(&format!(
                    "https://open.spotify.com/embed/{kind}/{id}"
                ))?))
            }
            (Deezer, kind) => self.deezer(kind, id),
            (Apple, Album) => read(itunes(&self.page(&lookup(id))?)),
            (Apple, _) => {
                let (country, id) = id.split_once('/').unwrap_or(("us", id));
                let page = format!("https://music.apple.com/{country}/playlist/{id}");
                read(apple(&self.page(&page)?))
            }
            (SoundCloud, _) => self.soundcloud(id),
            (Liner, kind) => self.liner(kind, id),
            (Glyph, Code) => read(glyph(id)),
            (Glyph, _) => {
                let shared = self.json(&format!("https://api.glyph.my/v1/share/{id}"))?;
                read(glyph(text(&shared["code"])))
            }
        }
    }
    fn deezer(&self, kind: Kind, id: &str) -> Result<List, String> {
        let base = match kind {
            Album => "album",
            Likes => "user",
            _ => "playlist",
        };
        let base = format!("https://api.deezer.com/{base}/{id}");
        let about = self.json(&base)?;
        if about["error"].is_object() {
            return Err("It is private or no longer exists.".into());
        }
        let mut songs = vec![];
        let mut index = 0;
        loop {
            let page = self.json(&format!("{base}/tracks?limit=2000&index={index}"))?;
            let rows = array(&page["data"]);
            songs.extend(rows.iter().filter_map(|row| deezer(row, &about)));
            index += rows.len();
            if rows.is_empty() || page["next"].is_null() || index >= MOST_SONGS {
                break;
            }
        }
        Ok(List {
            name: if kind == Likes {
                format!("{}’s loved tracks", text(&about["name"]))
            } else {
                text(&about["title"]).into()
            },
            songs,
            album: kind == Album,
            key: (kind == Album).then(|| format!("deezer:{id}")),
            ..List::default()
        })
    }
    fn soundcloud(&self, path: &str) -> Result<List, String> {
        const API: &str = "https://api-v2.soundcloud.com/";
        let page = self.page(&format!("https://soundcloud.com/{path}"))?;
        let (about, client) = soundcloud(&page).ok_or(UNREADABLE)?;
        if about["kind"] == "user" {
            let mut next = format!("{API}users/{}/track_likes?limit=200", about["id"]);
            let mut songs = vec![];
            while next.starts_with(API) && songs.len() < MOST_SONGS {
                let page = self.json(&format!("{next}&client_id={client}"))?;
                let rows = array(&page["collection"]);
                songs.extend(rows.iter().filter_map(|row| upload(&row["track"])));
                next = text(&page["next_href"]).into();
                if rows.is_empty() {
                    break;
                }
            }
            return Ok(List {
                name: format!("{}’s likes", text(&about["username"])),
                songs,
                ..List::default()
            });
        }
        // The page describes the first songs and only numbers the others.
        let rows = array(&about["tracks"]);
        let ids = rows
            .iter()
            .filter(|t| !t["title"].is_string())
            .filter_map(|t| Some(t["id"].as_u64()?.to_string()))
            .collect::<Vec<_>>();
        let mut known = HashMap::new();
        for part in ids.chunks(50) {
            let url = format!("{API}tracks?ids={}&client_id={client}", part.join(","));
            for row in array(&self.json(&url)?) {
                known.insert(row["id"].as_u64(), row.clone());
            }
        }
        let songs = rows
            .iter()
            .filter_map(|t| upload(known.get(&t["id"].as_u64()).unwrap_or(t)))
            .collect::<Vec<_>>();
        Ok(List {
            name: text(&about["title"]).into(),
            note: missing(songs.len(), rows.len()),
            songs,
            album: about["is_album"] == true,
            ..List::default()
        })
    }
    fn liner(&self, kind: Kind, id: &str) -> Result<List, String> {
        let album = kind == Album;
        let path = if album { "album" } else { "playlist" };
        let page = self.page(&format!("https://link.tryliner.fun/{path}?id={id}"))?;
        let [name, by, art] = liner(&page).ok_or(UNREADABLE)?;
        let of = if album { &name[..] } else { "" };
        let (mut songs, total) = liner_rows(&page, &by, of, if album { &art } else { "" });
        if songs.is_empty() || songs.len() < total {
            // The page leaves out songs of lists that come from YouTube Music, so ask there.
            match self.catalog(id, album, &by, of, &art) {
                Ok(all) if all.len() > songs.len() => songs = all,
                Err(why) if songs.is_empty() => return Err(why),
                _ => {}
            }
        }
        Ok(List {
            note: missing(songs.len(), total),
            name,
            songs,
            album,
            ..List::default()
        })
    }
    fn catalog(
        &self,
        id: &str,
        album: bool,
        by: &str,
        name: &str,
        art: &str,
    ) -> Result<Vec<Song>, String> {
        let start = if album || id.starts_with("VL") {
            id.to_owned()
        } else {
            format!("VL{id}")
        };
        let mut from = json!({ "browseId": start });
        let mut songs = vec![];
        while songs.len() < MOST_SONGS {
            from["context"] = json!({"client": {"clientName": "WEB_REMIX", "clientVersion": "1.20260101.01.00", "hl": "en"}});
            let body = from.to_string();
            let reply = self.send(|| {
                self.http
                    .post("https://music.youtube.com/youtubei/v1/browse?prettyPrint=false")
                    .header("content-type", "application/json")
                    .body(body.clone())
            })?;
            let data = serde_json::from_str(&reply.1).map_err(|_| UNREADABLE)?;
            let (found, next) = if album {
                music_rows(&data, by, name, art)
            } else {
                music_rows(&data, "", "", "")
            };
            let more = !found.is_empty();
            songs.extend(found);
            match next {
                Some(token) if more => from = json!({ "continuation": token }),
                _ => break,
            }
        }
        Ok(songs)
    }

    /// Reads single songs, one request each.
    fn singles(&self, links: &[&Link], say: &Say) -> List {
        let url = |link: &Link| {
            let id = &link.id;
            match link.service {
                Spotify => format!("https://open.spotify.com/embed/track/{id}"),
                Deezer => format!("https://api.deezer.com/track/{id}"),
                Apple => lookup(id),
                SoundCloud => format!("https://soundcloud.com/{id}"),
                _ => format!("https://link.tryliner.fun/track?id={id}"),
            }
        };
        let read = |link: &Link, page: &str| match link.service {
            Spotify => spotify(page)?.songs.pop(),
            Deezer => deezer(&serde_json::from_str(page).ok()?, &Value::Null),
            Apple => itunes(page)?.songs.pop(),
            SoundCloud => upload(&soundcloud(page)?.0),
            _ => {
                let [title, artist, _] = liner(page)?;
                let time = between(page, "<p class=\"meta\"><span>", "</span>").and_then(clock);
                Some(youtube(song(&title, &artist, "", "", time)?, &link.id))
            }
        };
        let mut songs = vec![None; links.len()];
        // Spotify allows about 180 pages a minute.
        let pace = Duration::from_secs(if links.len() > 60 { 2 } else { 0 });
        self.each(
            links.len(),
            6,
            pace,
            |i| self.http.get(url(links[i])),
            |i, reply| {
                songs[i] = reply.ok().and_then(|(_, page)| read(links[i], &page));
                say("Reading songs", i + 1, links.len())
            },
        );
        let songs = songs.into_iter().flatten().collect::<Vec<_>>();
        let first = links[0].service;
        let name = if songs.len() == 1 {
            songs[0].title.clone()
        } else if links.iter().all(|l| l.service == first) {
            format!("Songs from {}", first.name())
        } else {
            "Transferred songs".into()
        };
        List {
            name,
            note: missing(songs.len(), links.len()),
            songs,
            ..List::default()
        }
    }

    /// Spotify lists, Liner and Glyph leave out artwork. Take it from the same recording on Deezer.
    fn covers(&self, lists: &mut [List], say: &Say) {
        let mut bare = lists
            .iter_mut()
            .flat_map(|l| &mut l.songs)
            .filter(|s| s.cover.is_empty() || s.cover.contains("i.ytimg.com"))
            .collect::<Vec<_>>();
        let asks = bare
            .iter()
            .map(|s| format!("{} {}", s.artist, stem(&s.title)))
            .collect::<Vec<_>>();
        // Deezer allows 50 requests in 5 seconds.
        self.each(
            asks.len(),
            9,
            Duration::from_secs(1),
            |i| {
                self.http
                    .get("https://api.deezer.com/search/track?limit=8")
                    .query(&[("q", &asks[i])])
            },
            |i, reply| {
                say("Finding covers", i + 1, asks.len());
                let Some(data) = reply
                    .ok()
                    .and_then(|r| serde_json::from_str::<Value>(&r.1).ok())
                else {
                    return;
                };
                let rows = array(&data["data"]).iter();
                let same = rows
                    .filter_map(|row| deezer(row, &Value::Null))
                    .find(|found| same_recording(bare[i], found) && !found.cover.is_empty());
                if let Some(found) = same {
                    bare[i].cover = found.cover;
                    if bare[i].album.is_empty() {
                        bare[i].album = found.album;
                    }
                }
            },
        )
    }
}
const UNREADABLE: &str = "No public songs were found there.";
type Say<'a> = dyn Fn(&str, usize, usize) + 'a;

fn lookup(id: &str) -> String {
    let (country, id) = id.split_once('/').unwrap_or(("us", id));
    format!("https://itunes.apple.com/lookup?id={id}&entity=song&limit=200&country={country}")
}
/// A title without its credits and labels.
fn stem(title: &str) -> &str {
    let end = [" (", " [", " - "].iter().filter_map(|m| title.find(m));
    &title[..end.min().unwrap_or(title.len())]
}
fn same_recording(a: &Song, b: &Song) -> bool {
    let key = |s: &str| {
        let letters = s.chars().filter(|c| c.is_alphanumeric());
        letters.flat_map(char::to_lowercase).collect::<String>()
    };
    let (x, y) = (a.title.to_lowercase(), b.title.to_lowercase());
    let title = key(stem(&a.title));
    !title.is_empty()
        && title == key(stem(&b.title))
        && key(&a.artist) == key(&b.artist)
        && matches!((a.duration, b.duration), (Some(p), Some(q)) if p.abs_diff(q) <= 3000)
        && ["live", "remix", "acoustic", "instrumental", "demo"]
            .iter()
            .all(|w| x.contains(w) == y.contains(w))
}

/// Reads everything the pasted text links to. Returns the lists and one message per failed link.
pub fn read(
    player: &Player,
    pasted: &str,
    stop: &AtomicBool,
    say: &Say,
) -> (Vec<List>, Vec<String>) {
    let mut links = links(pasted);
    if links.is_empty() {
        return (
            vec![],
            vec!["No playlist, album or song links from these services were found.".into()],
        );
    }
    let web = match Web::new(player, stop) {
        Ok(web) => web,
        Err(why) => return (vec![], vec![why]),
    };
    let mut lists = vec![];
    let mut failed = vec![];
    let mut fail = |link: &Link, why: String| {
        let what = match link.kind {
            Track => "song",
            Playlist | Code => "playlist",
            Album => "album",
            Likes => "likes",
            Short => "link",
        };
        failed.push(format!("{} {what}: {why}", link.service.name()))
    };
    for link in &mut links {
        if link.kind != Short {
            continue;
        }
        say("Opening links", 0, 0);
        let found = web.send(|| web.http.get(&link.id)).and_then(|(url, page)| {
            let next = parse(url.as_str()).filter(|l| l.kind != Short);
            next.or_else(|| self::links(&page).into_iter().find(|l| l.kind != Short))
                .ok_or_else(|| "It does not lead to a playlist, album or song.".into())
        });
        match found {
            Ok(real) => *link = real,
            Err(why) => fail(link, why),
        }
    }
    let (songs, others): (Vec<_>, Vec<_>) = links
        .iter()
        .filter(|l| l.kind != Short)
        .partition(|l| l.kind == Track);
    for (i, link) in others.iter().enumerate() {
        if stop.load(Relaxed) {
            break;
        }
        say(&format!("Reading {}", link.service.name()), i, others.len());
        match web.list(link) {
            Ok(list) if !list.songs.is_empty() => lists.push(list),
            Ok(_) => fail(link, UNREADABLE.into()),
            Err(why) => fail(link, why),
        }
    }
    if !songs.is_empty() {
        let list = web.singles(&songs, say);
        if list.songs.is_empty() {
            fail(songs[0], list.note)
        } else {
            lists.push(list)
        }
    }
    web.covers(&mut lists, say);
    (lists, failed)
}

/// Copies the liked songs and playlists of an app on this computer.
pub fn copy(player: &Player, name: &str, stop: &AtomicBool, say: &Say) -> (Vec<List>, Vec<String>) {
    let service = [Liner, Glyph].into_iter().find(|s| s.name() == name);
    let Some((service, mut found)) = service.and_then(|s| Some((s, app(s)?))) else {
        return (
            vec![],
            vec![format!("{name} was not found on this computer.")],
        );
    };
    let web = match Web::new(player, stop) {
        Ok(web) => web,
        Err(why) => return (vec![], vec![why]),
    };
    let step = format!("Reading {name}");
    say(&step, 0, 0);
    found.likes.likes = true;
    found.likes.name = format!("Liked in {name}");
    let mut lists = vec![found.likes];
    lists.append(&mut found.lists);
    let (open, private): (Vec<_>, Vec<_>) = found.away.into_iter().partition(|a| a.2);
    for (i, (id, title, _)) in open.iter().enumerate() {
        if stop.load(Relaxed) {
            break;
        }
        say(&step, i, open.len());
        let link = Link {
            service,
            kind: Playlist,
            id: id.clone(),
        };
        match web.list(&link) {
            Ok(mut list) => {
                list.key = Some(format!("liner:{id}"));
                lists.push(list)
            }
            Err(why) => found.failed.push(format!("{title}: {why}")),
        }
    }
    if !private.is_empty() {
        let names = private.into_iter().map(|a| a.1).collect::<Vec<_>>();
        found.failed.push(format!(
            "Not copied because they are private in {name}: {}. Make them public there and copy again. You can make them private afterwards.",
            names.join(", ")
        ))
    }
    lists.retain(|l| !l.songs.is_empty());
    web.covers(&mut lists, say);
    (lists, found.failed)
}

#[cfg(test)]
#[path = "transfer_tests.rs"]
mod tests;
