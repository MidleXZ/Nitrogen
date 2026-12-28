# Nitrogen

Nitrogen is for desktop listeners who want to find music, start playback and organize the songs they keep.

- **Core job** — Search Glyph, select a song and control playback from the queue.
- **First version** — Search and playback, queue and lyrics, a personal library, transfers from public links on other services, recommendations by related music and genre, a live spectrum, and control from the desktop.
- **Scope** — Desktop streaming and a local library. Account sync and offline audio downloads are outside this version. Transfers read public links and the library files of Liner and Glyph on the same computer, never a login. A library can also be copied to another computer on the same network.
- **Data** — The versioned library lives in `QStandardPaths::AppDataLocation` as `library.json`. Write it atomically. Losing it would lose the listener’s saved songs, likes and playlists.

## Project map

| Path | Responsibility |
| --- | --- |
| `CMakeLists.txt` | Qt application, shader compilation and Rust linkage via Corrosion |
| `Cargo.toml`, `src/lib.rs` | Rust static library and the CXX bridge |
| `src/` | C++ application and Qt-facing backend |
| `src/deck.rs` | Fades, sleep timer, looped sections and shuffle order on top of the player |
| `src/plays.rs` | Local list of plays for Recap, smart playlists and mixes. Never send it anywhere |
| `src/controls.rs`, `src/discord.rs` | Media controls of the system and the Discord status |
| `src/desktop.h` | Global shortcuts, taskbar buttons, autostart, clipboard, chosen covers and whether the window can be seen |
| `src/covers.h` | Loads covers at the size they are shown and keeps the files on disk |
| `src/rest.h` | Hands unused memory back to the system while nobody uses the app |
| `src/transfer.rs` | Readers for public lists on other services and for the libraries of Liner and Glyph on this computer. Allow new hosts in `HOSTS` |
| `src/wifi.rs` | Encrypted copy of the library between two computers on one network. Raise the version in `ASK` and `HERE` when the messages change |
| `qml/` | Views, controls and design tokens |
| `shaders/` | Dither backgrounds and spectrum presentation |
| `icons/` | Application and control icons |

Use C++20 and Qt 6.9 Quick for the desktop interface and stable Rust for Glyph integration. Keep QML presentation separate from playback and persistence. Preserve the distinction between library entries, likes and playlists. When a listener saves selected songs, group them only by verified album identity.

Configure and build with `cmake -S . -B build -G Ninja -DCMAKE_BUILD_TYPE=Release` and `cmake --build build`. Run the platform executable listed in [BUILD.md](BUILD.md). Check Rust formatting with `cargo fmt --check` and run Rust tests with `cargo test --locked`.

See [DESIGN.md](DESIGN.md) for the interface rules and [README.md](README.md) for listener instructions.
