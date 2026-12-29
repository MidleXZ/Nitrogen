# Build Nitrogen

Install Git, CMake, Ninja, a C++20 compiler, Rust from rustup and a Qt 6.9 desktop kit matching the compiler architecture. The Qt kit needs Quick, Quick Controls 2, SVG and Shader Tools. The initial build also needs network access for Corrosion and Cargo dependencies.

| Platform | Prerequisites |
| --- | --- |
| Windows | Visual Studio Build Tools with Desktop development with C++, the MSVC x64 Qt kit and the WebView2 Runtime. |
| Linux | A GCC or Clang toolchain, ALSA development headers and `pkg-config`. On Debian and Ubuntu, ALSA headers come from `libasound2-dev`. |
| macOS | Xcode Command Line Tools and a Qt kit for the same architecture as the build. |

Use the commands in [README.md](README.md) to configure and build the `Nitrogen` target. Set `CMAKE_PREFIX_PATH` to the Qt kit root, such as `C:\Qt\6.9.3\msvc2022_64` or `$HOME/Qt/6.9.3/gcc_64`. Add the kit’s `bin` directory to PATH before running the executable on Windows.

```sh
cargo fmt --check
cargo test --locked
cargo clippy --locked --all-targets
```

The tests that need the network are ignored by default. Run them with `cargo test --locked live -- --ignored`.

Run `cargo run --locked --example live` for online catalog and lyrics checks. Start the desktop executable with `--capture` from a writable directory to run a low-volume playback and UI walkthrough. It uses a separate preview profile, saves screenshots and logs under `captures/`, and exits after the walkthrough. The profile persists between runs. Availability of recordings and metadata varies by provider.

With the application running, exercise search, playback and queue operations. Save selected tracks to a verified album, then restart and confirm the library persists. Check that likes and playlists have independent lifecycles. Check lyrics, unavailable results, reduced motion and the 32-band spectrum during playback.

For a focused playback regression check, run the executable with `--capture --check-follow` after the full walkthrough has saved a verified album in the preview profile. This checks the current line against the track timestamps and measures its offset from the center on both lyric screens. See `captures/report.txt` for the results.

To capture chosen screens, pass scene names and window sizes, such as `--capture --profile=1 --review=Home,Album,VerifyAlb --sizes=1000x700,1920x1080`. A number after `--profile` keeps parallel runs apart. Scene names are in [Review.qml](qml/Review.qml). `VerifyAlb` checks saving, expanding and removing a real album song. `PaceHome`, `PaceNow` and `PaceVisual` report frame timing, so run them alone. `Listen`, `Styles`, `Lists`, `Tabs`, `Windows`, `Discover` and `Opening` walk through a group of features and report PASS or FAIL for each step. `Sound` plays real songs quietly to check crossfade, looping and fades, and `Tune` checks speed and pitch. `Extras`, `ArtScene`, `Minis` and `Phone` cover sounds, badges, pictures, the mini player and the phone remote. `OwnFiles` needs `--music=` with a folder of five playable files that all last a minute. `RoomHost` and `RoomGuest` run side by side and report their positions for Listen together. `Desk` turns on the tray and global shortcuts and waits at each READY line for a script to press them.

## Packages

`.github/workflows/build-check.yml` checks raw builds on pushes and pull requests. `.github/workflows/build.yml` builds installers on pushes, pull requests and manual runs, and uploads them as workflow artifacts:

| Platform | Output |
| --- | --- |
| Windows 10/11 | `Nitrogen-windows-x64-setup.exe`, built with Inno Setup after `windeployqt` stages the Qt runtime. |
| macOS | `Nitrogen-macos-universal.pkg`, containing an x86_64 + arm64 app bundle with Qt deployed by `macdeployqt`. |
| Linux | `Nitrogen-linux-x86_64.AppImage`, built with `linuxdeploy` and its Qt plugin. |

The version lives in `CMakeLists.txt`. The packages, the app and its update check read it from there.

The updater offers the GitHub release marked latest when its tag, such as `v1.0.1`, is higher than the running version. It needs the three file names above and shows the release notes up to a `## Download` heading, so start the notes with what is new. To try it without a release, run `--capture --review=Update --sizes=1000x700 --update-feed=http://127.0.0.1:PORT/latest` against a local copy of GitHub’s release JSON.

The packages are unsigned. Sign and notarize them before distributing them, and verify the packaged app on each target first.
