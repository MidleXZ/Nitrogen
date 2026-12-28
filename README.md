# Nitrogen

Nitrogen is a Qt desktop music player for Windows, macOS and Linux. It uses Glyph v0.4.0 for music search and streaming.

- Search for music, choose a track and manage the playback queue.
- Follow lyrics when available, word by word if you like, and watch the 32-band spectrum or one of five full-window visualizers.
- Crossfade up to 20 seconds, a ten-band equalizer, a sleep timer, a looped section and bookmarks for moments in a song.
- Save selected songs to your library. Songs are grouped when their album identity is verified.
- Copy your liked songs and playlists straight from the Liner and Glyph desktop apps.
- Transfer playlists, albums and songs from Spotify, Apple Music, Deezer, SoundCloud, Liner and Glyph with a public link.
- Copy your library to Nitrogen on another computer over Wi-Fi with a one-time code.
- Drag songs to reorder the queue and playlists, select several at once, sort playlists into folders, pin favorites to Home and give a playlist its own cover. Smart playlists fill themselves.
- Start a song radio, a daily mix or a mood mix, look around the artist map and read your Nitrogen Recap.
- Control music from anywhere with the tray icon, global shortcuts, taskbar buttons and the media controls of your system.
- Manage likes and playlists independently. Browse related recommendations, genres and hidden gems from a personalised Home with a hero pick, recently played tiles and horizontal shelves.
- Choose from 15 live dither backgrounds, let the time of day or the weather choose, or make your own scene and share it as a short code. Reduced motion keeps them still.
- Open Now Playing from the song title or cover for a large cover, large synced lyrics and a queue tab, tinted in blue and jade.
- Press Ctrl+K or Ctrl+F for live search suggestions and recent searches; the results page shows a top result, then songs, artists and albums.
- Liked Songs stays first under Playlists. Use the Liked filter to browse individual songs. Verified albums show how many tracks you saved. Open the album to find Show all songs and Play all beneath the artist.
- Lyrics and Now Playing keep the current synced line centered in bright jade. Select a line to seek to it.
- Right-click any song for play next, add to queue, playlist, like, Alb, artist and album actions. Starting one song fills the queue with more from its album, your likes, saved albums, recents and search results so Next and Shuffle keep going; the playing row shows Pause.
- Open the Queue page to clear the queue with Undo, which restores the tracks, current position and playback state.
- Pages sit directly over the animated background, with search in the title bar and a full-width player below it. Everything fits at 1000×700. Drag any window edge or corner to resize the frameless window.
- Minimize Nitrogen to switch to the mini player, which stays on top of other windows. Click its cover to return. Drag its edges or corners to resize it; a taller shape shows a large cover. Nitrogen remembers the size. The button at the right of the player also opens it.
- When Nitrogen opens, it asks GitHub whether a newer version is out and offers to install it. Read what is new first, or choose not to be asked again. Settings, Playback turns this back on. On macOS the installer opens for you to finish.
- Shortcuts: Space plays or pauses (or activates the focused control), Left/Right seeks 5 seconds, Shift+Left/Right changes track, Up/Down adjusts volume, Ctrl+K or Ctrl+F searches (arrows pick a suggestion, Enter opens it, Esc closes it), Esc goes back. Media keys work on Windows.
- The last queue, track, paused position, volume and background are restored when you reopen the app.

## Sound and sleep

The **⋯** button at the end of the player holds the sleep timer, the looped section, bookmarks, song radio, the visualizer and floating lyrics. Crossfade and the equalizer are in **Settings**, **Sound**.

Some songs are only available through YouTube's own player. Nitrogen plays it out of sight, so crossfade, the equalizer and the spectrum do not reach those songs.

Lyrics carry one time per line. In word-by-word mode the time of each word is an estimate from its length.

## Desktop

**Settings**, **Desktop** holds everything that works outside the window. Only the tray icon is on at first.

| Setting | What it does |
| --- | --- |
| Global shortcuts | Ctrl+Alt with Space, Left, Right, Up, Down and L. Windows only. |
| Icon in the tray | Play, skip, like and quit from beside the clock. |
| Keep playing when closed | Closing the window leaves Nitrogen in the tray. |
| Start with Windows | Opens Nitrogen when you sign in. |
| Song pop-up | Shows each new song in the corner while another app is in front. |
| Floating lyrics | Keeps the current line above other windows. |
| Discord status | Shows the song you play. Create an application at [discord.com/developers](https://discord.com/developers/applications), name it as the status should read, and paste its application ID. |

## What leaves your computer

- Searches, artist pages, covers and lyrics are asked for by song, artist or album name.
- Weather scenes send the city you typed to [Open-Meteo](https://open-meteo.com). Nitrogen never asks for your location.
- Discord status passes the song to the Discord app on this computer.
- Nitrogen Recap counts plays in a file on this computer and sends it nowhere.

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

## Transferring music

Open **Library** and choose **Transfer music**.

**To or from another computer:** open Nitrogen 1.1.2 or newer on both, on the same Wi-Fi. Choose **Send** on the one with the music. Choose **Receive** on the other and type the code. Liked songs, albums and playlists join the library there. Nothing is removed, playlists with the same name become one, and copying again adds only what is new.

- The music goes straight between the two computers, encrypted with the code. No server is involved.
- Nitrogen streams songs, so this copies your library and not audio files.
- What you played, bookmarks, pins, hidden songs and pictures you chose as covers stay behind.
- If the other computer is not found, allow Nitrogen through the firewall (TCP and UDP port 47126). Guest and public networks often keep devices apart.

**From Liner and Glyph:** if the app is on this computer, choose **Copy** beside its name. Liked songs join Liked Songs and playlists become playlists. Copy again at any time to add what is new. Nothing is removed or duplicated. Nitrogen reads the library files these apps keep, never their logins.

- Liner lists the liked songs it has saved for offline use. Songs it has not saved yet are not copied.
- Liner keeps the songs of playlists on its server. Public playlists are copied. Make a private one public in Liner before you copy it. You can make it private again afterwards.

**From links:** paste one or more links. No account or password is needed. Playlists become new playlists or go to Liked Songs. An album joins your Alb's when its release is verified and becomes a playlist otherwise. Nitrogen reads titles, artists and artwork, never audio. It looks for each song when you play it, so a song that no source carries will not play.

| Service | Links that work |
| --- | --- |
| Spotify | Playlists (first 100 songs), albums and songs. For Liked Songs or longer playlists, select the songs in the Spotify desktop app, copy them and paste them. |
| Apple Music | Playlists, albums and songs |
| Deezer | Playlists, albums, songs and a public profile's loved tracks |
| SoundCloud | Playlists, a profile's likes and songs |
| Liner | Playlists, albums and songs from `link.tryliner.fun` |
| Glyph | `glyph.my/p/` playlist links and `glyph:playlist:` codes |

Lists must be public. SoundCloud, Spotify and YouTube Music (which holds Liner's lists) have no open interface for this, so Nitrogen reads what their public web pages use. A change on their side can break a service until Nitrogen is updated. To check every service, run `cargo test --locked live -- --ignored --nocapture`.

## Your library

Your library is stored as `library.json` in Qt’s per-user application data directory. The playback session is kept beside it as `session.json`. Both are written atomically. `plays.jsonl` lists what you played for Recap and smart playlists, and `covers` holds the pictures you chose for playlists.

**Settings**, **Library** saves a backup of likes, albums, playlists, folders and bookmarks to one file and restores it. Restoring keeps the library it replaces as `library-before-restore.json`.
