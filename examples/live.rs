use glyph_framework::{Hit, Lookup, Player, ProviderError, Status};
use std::error::Error;
use std::thread;
use std::time::{Duration, Instant};

const TIMEOUT: Duration = Duration::from_secs(30);

fn until<T>(mut check: impl FnMut() -> Option<T>) -> Option<T> {
    let deadline = Instant::now() + TIMEOUT;
    loop {
        if let Some(value) = check() {
            return Some(value);
        }
        if Instant::now() >= deadline {
            return None;
        }
        thread::sleep(Duration::from_millis(50));
    }
}

fn lookup<T>(request: &Lookup<T>) -> Result<&T, ProviderError> {
    until(|| request.get())
        .ok_or(ProviderError::Timeout)?
        .as_ref()
        .map_err(Clone::clone)
}

fn main() -> Result<(), Box<dyn Error>> {
    let player = Player::builder()
        .online()
        .youtube()
        .volume(0.05)
        .app_name("Nitrogen/0.1")
        .build()?;
    let artist_name = "The Beatles";
    let title = "Let It Be";
    let query = format!("{artist_name} {title}");
    player.search(&query);
    let search = until(|| {
        let state = player.state();
        (state.search.query == query && !state.search.pending).then(|| state.search.clone())
    })
    .ok_or("search timed out")?;
    println!("Search returned {} songs", search.hits.len());
    for (provider, error) in &search.errors {
        eprintln!("{provider} search: {error}");
    }

    let artist = player.artist(artist_name);
    let albums = player.find_albums(title);
    let mut failures = 0;
    let mut report = |label, result: Result<String, Box<dyn Error>>| match result {
        Ok(value) => println!("{label}: {value}"),
        Err(error) => {
            eprintln!("{label}: {error}");
            failures += 1;
        }
    };

    let hit = search.hits.iter().find(|hit| {
        hit.title.eq_ignore_ascii_case(title) && hit.artist.eq_ignore_ascii_case(artist_name)
    });
    report(
        "Matching search result",
        hit.map(|hit| format!("{} – {}", hit.artist, hit.title))
            .ok_or_else(|| "no exact match".into()),
    );
    let fallback = Hit::song(artist_name, title);
    let hit = hit.unwrap_or(&fallback);
    let lyrics = player.find_lyrics(hit);
    let covers = player.find_covers(hit);
    report(
        "Lyrics",
        (|| {
            let lyrics = lookup(&lyrics)?.as_ref().ok_or("no lyrics returned")?;
            Ok(format!("{} synced lines", lyrics.synced.len()))
        })(),
    );
    report(
        "Covers",
        (|| {
            let covers = lookup(&covers)?;
            if covers.is_empty() {
                return Err("no covers returned".into());
            }
            Ok(format!("{} matches", covers.len()))
        })(),
    );

    report(
        "Artist and related artists",
        (|| {
            let page = lookup(&artist)?.as_ref().ok_or("no artist page returned")?;
            let related = page.related.first().ok_or("no related artists returned")?;
            let related_page = player.artist_page(related);
            lookup(&related_page)?;
            Ok(format!(
                "{} related artists and opened one related page",
                page.related.len()
            ))
        })(),
    );
    report(
        "Album and tracks",
        (|| {
            let exact = |album: &&glyph_framework::Album| {
                album.title.eq_ignore_ascii_case(title)
                    && album.artist.eq_ignore_ascii_case(artist_name)
            };
            let albums = lookup(&albums)?;
            let artist_albums = lookup(&artist)?
                .as_ref()
                .map_or(&[][..], |page| page.albums.as_slice());
            let album = albums
                .iter()
                .chain(artist_albums)
                .find(exact)
                .or_else(|| artist_albums.first())
                .ok_or_else(|| {
                    format!(
                        "no matching album returned from {} search results and {} artist albums",
                        albums.len(),
                        artist_albums.len()
                    )
                })?;
            let tracks = player.album_songs(album);
            let tracks = lookup(&tracks)?;
            if tracks.is_empty() {
                return Err("no album tracks returned".into());
            }
            Ok(format!(
                "{} by {} returned {} tracks",
                album.title,
                album.artist,
                tracks.len()
            ))
        })(),
    );

    if let Some(path) = std::env::args_os().nth(1) {
        player.play_file(path);
        let position = until(|| {
            let state = player.state();
            match state.status {
                Status::Playing if state.position >= Duration::from_millis(500) => {
                    Some(Ok(state.position))
                }
                Status::Failed => Some(Err("playback failed")),
                _ => None,
            }
        });
        player.stop();
        report(
            "Local playback",
            (|| {
                let position = position.ok_or("playback position did not advance")??;
                Ok(format!("advanced to {:.2}s", position.as_secs_f64()))
            })(),
        );
    } else {
        println!("Pass an authorized local audio file to check playback progress.");
    }

    if failures > 0 {
        return Err(format!("{failures} live checks failed").into());
    }
    Ok(())
}
