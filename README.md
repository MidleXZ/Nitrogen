# Nitrogen

Nitrogen is a Qt desktop music player for Windows, macOS and Linux. It uses Glyph v0.4.0 for music search and streaming.

- Search for music, choose a track and manage the playback queue.
- Follow lyrics when available and watch the 32-band spectrum.
- Save selected songs to your library. Songs are grouped when their album identity is verified.
- Manage likes and playlists independently. Browse related recommendations, genres and hidden gems from a personalised Home with a hero pick, recently played tiles and horizontal shelves.
- Choose from 15 live dither backgrounds or enable reduced motion for a static background.
- Open Now Playing from the song title or cover for a large cover, large synced lyrics and a queue tab, tinted in blue and jade.
- Press Ctrl+K or Ctrl+F for live search suggestions and recent searches; the results page shows a top result, then songs, artists and albums.
- Liked Songs stays first under Playlists. Use the Liked filter to browse individual songs. Verified albums show how many tracks you saved. Open the album to find Show all songs and Play all beneath the artist.
- Lyrics and Now Playing keep the current synced line centered in bright jade. Select a line to seek to it.
- Right-click any song for play next, add to queue, playlist, like, Alb, artist and album actions. Starting one song fills the queue with more from its album, your likes, saved albums, recents and search results so Next and Shuffle keep going; the playing row shows Pause.
- Open the Queue page to clear the queue with Undo, which restores the tracks, current position and playback state.
- The page content sits directly over the animated background under a soft shade, with search in the centred title bar and a compact player capsule that fit at 1000×700. Drag any window edge or corner to resize the frameless window.
- Shortcuts: Space plays or pauses (or activates the focused control), Left/Right seeks 5 seconds, Shift+Left/Right changes track, Up/Down adjusts volume, Ctrl+K or Ctrl+F searches (arrows pick a suggestion, Enter opens it, Esc closes it), Esc goes back. Media keys work on Windows.
- The last queue, track, paused position, volume and background are restored when you reopen the app.

## Build and run

Use Git, CMake 3.24 or newer, Ninja, stable Rust and a Qt 6.9 desktop kit with Quick, Quick Controls 2, SVG and Shader Tools. The first build downloads Corrosion and the locked Rust dependencies.

On Windows install Visual Studio 2022 Build Tools with Desktop development with C++ and the Microsoft Edge WebView2 Runtime for YouTube widgets. Run these commands in an x64 Native Tools Command Prompt, adjusting the Qt path to your installation.

```bat
set "CMAKE_PREFIX_PATH=C:\Qt\6.9.3\msvc2022_64"
set "PATH=%CMAKE_PREFIX_PATH%\bin;%PATH%"
rustup toolchain install stable-x86_64-pc-windows-msvc
```

Install the platform prerequisites in [BUILD.md](BUILD.md). On Windows, `run.bat` from the repository root sets up the MSVC and Qt environment, builds incrementally and launches the app (`run.bat --skip-build` launches the existing build). Or, from the repository root, use a fresh build directory and run from the x64 Native Tools Command Prompt with Qt’s `bin` on PATH and `CMAKE_PREFIX_PATH` pointing to the Qt kit.

```bat
rustup override set stable-x86_64-pc-windows-msvc
cmake -S . -B build -G Ninja -DCMAKE_BUILD_TYPE=Release
cmake --build build --target Nitrogen
build\Nitrogen.exe
```

On Ubuntu or Debian install the ALSA headers and pkg-config, then select the Linux Qt kit.

```sh
sudo apt-get update
sudo apt-get install -y build-essential git cmake ninja-build libasound2-dev pkg-config libgl1-mesa-dev libxkbcommon-dev
export CMAKE_PREFIX_PATH="$HOME/Qt/6.9.3/gcc_64"
```

On macOS install the Xcode Command Line Tools, CMake and Ninja, then run `export CMAKE_PREFIX_PATH="$HOME/Qt/6.9.3/macos"`. Adjust the kit path for the installed version. On either Unix platform run these commands from the repository root.

```sh
cmake -S . -B build -G Ninja -DCMAKE_BUILD_TYPE=Release
cmake --build build --target Nitrogen
```

On Linux, launch `./build/Nitrogen`. On macOS, launch `open build/Nitrogen.app`.

## Saving music

Choose **Alb** on a track to save it. Open its album to see just the tracks you selected. **Show all songs** reveals the verified release. Select Alb again to remove a track. When the last selection is removed, the card disappears. Tracks without a verified release keep their own card. The heart saves a like independently.

Your library is stored as `library.json` in Qt’s per-user application data directory. The playback session is kept beside it as `session.json`. Both are written atomically.
