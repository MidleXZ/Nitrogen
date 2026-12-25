# Nitrogen

Nitrogen is a Qt desktop music player for Windows, macOS and Linux. It uses Glyph v0.4.0 for music search and streaming.

- Search for music, choose a track and manage the playback queue.
- Follow lyrics when available and watch the 32-band spectrum.
- Save selected songs to your library. Songs are grouped when their album identity is verified.
- Manage likes and playlists independently. Browse related recommendations, genres and hidden gems from a personalised Home with a hero pick, recently played tiles and horizontal shelves.
- Choose from 15 live dither backgrounds or enable reduced motion for a static background.
- Open Now Playing from the song title or cover for a large cover, large synced lyrics and a queue tab, tinted in blue and jade.
- Press Ctrl+K or Ctrl+F for live search suggestions and recent searches; the results page shows a top result, then songs, artists and albums.
- Filter the Library by Playlists, Alb's or Liked, sort it, and switch between grid and list views. Album pages have a large header that shrinks on scroll and a Show all songs button.
- Right-click any song for play next, add to queue, playlist, like, Alb, artist and album actions. Starting one song fills the queue with more from its album, your likes, saved albums, recents and search results so Next and Shuffle keep going; the playing row shows Pause.
- Open the Queue page to clear the queue with Undo, which restores the tracks, current position and playback state.
- The page content sits directly over the animated background under a soft shade, with search in the centred title bar and a compact player capsule that fit at 1000×700. Drag any window edge or corner to resize the frameless window.
- Shortcuts: Space plays or pauses (or activates the focused control), Left/Right seeks 5 seconds, Shift+Left/Right changes track, Up/Down adjusts volume, Ctrl+K or Ctrl+F searches (arrows pick a suggestion, Enter opens it, Esc closes it), Esc goes back. Media keys work on Windows.
- The last queue, track, paused position, volume and background are restored when you reopen the app.

## Build and run

Install the platform prerequisites in [BUILD.md](BUILD.md). On Windows, `run.bat` from the repository root sets up the MSVC and Qt environment, builds incrementally and launches the app (`run.bat --skip-build` launches the existing build). Or, from the repository root, use a fresh build directory and run from the x64 Native Tools Command Prompt with Qt’s `bin` on PATH and `CMAKE_PREFIX_PATH` pointing to the Qt kit.

```bat
rustup override set stable-x86_64-pc-windows-msvc
cmake -S . -B build -G Ninja -DCMAKE_BUILD_TYPE=Release
cmake --build build --target Nitrogen
build\Nitrogen.exe
```

On macOS or Linux, set `CMAKE_PREFIX_PATH` to the directory of the Qt 6.9 kit and run the following.

```sh
cmake -S . -B build -G Ninja -DCMAKE_BUILD_TYPE=Release
cmake --build build --target Nitrogen
```

On Linux, launch `./build/Nitrogen`. On macOS, launch `open build/Nitrogen.app` if built as an app bundle, or run `./build/Nitrogen` for a standalone executable.

Your library is stored as `library.json` in Qt’s per-user application data directory. The playback session is kept beside it as `session.json`. Both are written atomically.
