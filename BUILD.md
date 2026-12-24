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
```

With the application running, exercise search, playback and queue operations. Save selected tracks to a verified album, then restart and confirm the library persists. Check that likes and playlists have independent lifecycles. Check lyrics, unavailable results, reduced motion and the 32-band spectrum during playback.

## Releases

The build workflow checks pushes and pull requests. Build release packages from version tags and include the required Qt runtime and QML imports. Use `windeployqt` for Windows and `macdeployqt` for a macOS app bundle. Verify the packaged app on each target before publishing. Sign distributed packages and label unsigned packages as test builds.
