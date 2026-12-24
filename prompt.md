Build "Nitrogen", a desktop music app (Windows, Linux, macOS), in Rust and C++.
Deliver a working app, not a mockup.

STACK
- UI: C++20 with Qt 6 Quick (QML), custom-styled. No stock widget look.
- Core: Rust static library (playback, search, library storage, recommendations).
- Bridge: the `cxx` crate, built with CMake + Corrosion.
- Icons: Lucide outlined SVGs only, bundled, one stroke width.

MUSIC ENGINE: https://github.com/glyphmusic/framework
Read its README, examples/ and source before writing code. Do not invent APIs.
- Dependency: glyph-framework = { git = "https://github.com/glyphmusic/framework",
  tag = "v0.4.0", features = ["app", "youtube"] }
- Copy its [patch.crates-io] symphonia-codec-aac entry into the root Cargo.toml.
- Create the player with Player::builder().online().youtube().lyrics()
  .covers().app_name("Nitrogen/0.1").build().
- Use it for search, streaming, queue, seek, volume, repeat, shuffle, synced
  lyrics, artists, albums (find_albums, album_songs), cover art (image_url)
  and the 32-band spectrum.
- Read state from state() or subscribe(). Never block the UI thread.
- Handle the YouTube widget fallback (attach_embed_host on Windows/macOS,
  pump_embed on macOS). It has no spectrum or crossfade, so degrade cleanly.
- The framework does NOT provide library storage, genres or recommendations.
  Build those yourself.

LAYOUT (everything floats, with rounded corners and soft shadows)
- Top: search bar with a settings button beside it.
- Top, below search: the playing bar (cover, title, artist, previous,
  play/pause, next, seek, volume, shuffle, repeat, like, Alb, lyrics).
- Right side: a floating vertical rail with Home and Library.
- The layout must work from 1000x700 up to 4K.

HOME, in this order
1. Songs you may like: top songs from artists related to what the user
   liked, Alb'd or played, excluding songs they already have.
2. Your Alb's.
3. Liked Songs.
4. Music genres: a bundled JSON list of at least 12 genres with seed artists.
5. Hidden Gems: songs from related artists with low fan counts.
6. Recently played.
A new user gets seed content and friendly empty states, never blank rows.

LIBRARY
Three sections: Playlists (create, rename, delete, reorder), Alb's, and
Liked Songs shown as a playlist.

"ALB" (exact behavior)
- "Alb" is a button on every song. It adds that song's album to the library.
- Opening that album shows ONLY the songs the user Alb'd.
- A "Show all songs" button reveals the full tracklist, with Alb'd songs
  marked and the others able to be Alb'd.
- Alb'ing more songs from one album never duplicates the album.
- Un-Alb'ing its last song removes the album.
- Liking a song is separate from Alb'ing it.
- If the album cannot be identified, keep the song under its own card and
  say why "Show all songs" is unavailable. Never guess a wrong album.

Save the library locally with atomic writes so a crash cannot corrupt it.

VISUAL STYLE
- Very modern, blue and jade. Start from #0B1B3A (deep blue), #3B82F6 (blue),
  #00A86B (jade), #5EEAD4 (light jade), #EAF4FF (text).
- Signature texture: ordered (Bayer) dithering, dot grids and halftone,
  used in backgrounds, placeholders and accents. Keep text areas clean and
  readable (WCAG AA contrast).
- Translucent floating panels, generous spacing, consistent corner radius.

BACKGROUNDS (15, animated GPU shaders, dithered or dotted)
Sunrise, Horizon, Beam, Band, Sun, Aurora, Tide, Dunes, Orbit, Ripple,
Constellation, Rain, Ridgeline, Nebula, Bloom.
- Each must be clearly different in shape and motion, not a recolor.
- Settings has live thumbnails, a background color picker plus presets, and
  sliders for dot size, dither strength and animation speed.
- All 15 follow the chosen color. Text stays readable on light or dark picks.
- React gently to the spectrum while music plays.
- Use ShaderEffect, compiled with qt_add_shaders.

MOTION
- Page changes: 250-350 ms ease-out slide and fade.
- Album cover expands from its card into the album page.
- Springy press and hover states, sliding rail indicator, play/pause morph.
- Cover and accent colors crossfade on track change.
- Lyrics scroll smoothly and highlight the current line.
- "Show all songs" staggers the new rows in.
- Target 60 fps, pause animation when minimized, add a Reduce Motion setting.
- Check motion across consecutive frames, not single screenshots.

HOW TO WORK
- Start with a short plan, then build in this order: playback and search,
  library and Alb, screens, backgrounds, motion.
- Keep going without asking unless truly blocked. If one part is blocked,
  finish the rest and say what failed and why.
- Give a brief update at each milestone.
- No TODOs, stubs or fake data standing in for real features.

DONE MEANS
- A clean build from a fresh clone, with exact commands in a README
  (including ALSA headers and pkg-config on Linux, WebView2 on Windows).
- Real search, playback, lyrics and cover art tested.
- Automated tests for Alb behavior and library persistence.
- Screenshots of every screen and all 15 backgrounds, reviewed and fixed.
- A final list of what you could not verify, including untested platforms.