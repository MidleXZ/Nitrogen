@echo off
setlocal EnableExtensions
cd /d "%~dp0" || goto :fail

rem Usage: run.bat [--skip-build] [args passed to Nitrogen.exe]

set "SKIP_BUILD="
if /i "%~1"=="--skip-build" (
    set "SKIP_BUILD=1"
    shift
)
if /i "%~1"=="--help" goto :usage
if /i "%~1"=="-h" goto :usage

rem --- MSVC environment (matches .local\ms.cmd) ---
set "VCVARS="
for %%E in (BuildTools Community Professional Enterprise) do (
    if not defined VCVARS if exist "%ProgramFiles(x86)%\Microsoft Visual Studio\2022\%%E\VC\Auxiliary\Build\vcvars64.bat" set "VCVARS=%ProgramFiles(x86)%\Microsoft Visual Studio\2022\%%E\VC\Auxiliary\Build\vcvars64.bat"
)
if defined VCVARS (
    call "%VCVARS%" >nul
) else if not defined SKIP_BUILD (
    echo ERROR: Visual Studio 2022 Build Tools not found.
    echo Install "Desktop development with C++" - see BUILD.md.
    goto :fail
)

rem --- Qt 6.9 kit: CMAKE_PREFIX_PATH, then %TEMP%\nitroqt, then C:\Qt ---
set "QT_ROOT="
if defined CMAKE_PREFIX_PATH if exist "%CMAKE_PREFIX_PATH%\bin\Qt6Core.dll" set "QT_ROOT=%CMAKE_PREFIX_PATH%"
if not defined QT_ROOT if exist "%TEMP%\nitroqt\bin\Qt6Core.dll" set "QT_ROOT=%TEMP%\nitroqt"
if not defined QT_ROOT for /d %%D in ("C:\Qt\6.9*\msvc2022_64") do (
    if not defined QT_ROOT if exist "%%~D\bin\Qt6Core.dll" set "QT_ROOT=%%~D"
)
if not defined QT_ROOT (
    echo ERROR: Qt 6.9 msvc2022_64 kit not found.
    echo Set CMAKE_PREFIX_PATH to the Qt kit root - see BUILD.md.
    goto :fail
)
set "CMAKE_PREFIX_PATH=%QT_ROOT%"
set "PATH=%QT_ROOT%\bin;%PATH%"
set "RUSTUP_TOOLCHAIN=stable-x86_64-pc-windows-msvc"
set "CARGO_NET_GIT_FETCH_WITH_CLI=true"

rem --- Build (incremental; a no-op when nothing changed) ---
if not defined SKIP_BUILD (
    where cmake >nul 2>&1 || (
        echo ERROR: cmake not found on PATH. See BUILD.md.
        goto :fail
    )
    if not exist "build\CMakeCache.txt" (
        echo Configuring...
        cmake -S . -B build -G Ninja -DCMAKE_BUILD_TYPE=Release || goto :fail
    )
    echo Building Nitrogen...
    cmake --build build --target Nitrogen || goto :fail
)

if not exist "build\Nitrogen.exe" (
    echo ERROR: build\Nitrogen.exe not found. Run without --skip-build first.
    goto :fail
)

echo Starting Nitrogen...
"build\Nitrogen.exe" %*
exit /b %ERRORLEVEL%

:usage
echo Usage: run.bat [--skip-build] [args passed to Nitrogen.exe]
exit /b 0

:fail
echo.
echo Press any key to close...
pause >nul
exit /b 1
