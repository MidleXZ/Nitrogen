#pragma once
// Gives memory back while nobody needs it. Nothing on screen changes.
#include "desktop.h"
#include <QQmlEngine>
#include <QQuickWindow>
#include <QTimer>
#include <algorithm>
#include <vector>
#ifdef Q_OS_WIN
#include <psapi.h>
#include <tlhelp32.h>
#endif

class Rest final {
    const Desktop &desktop;
    QTimer pause, away, parked;
    bool web = false;
    // Bytes in use once the last round has settled. 0 while that is not known.
    size_t settled = 0;
    int again = 0;

    static size_t used() {
#ifdef Q_OS_WIN
        PROCESS_MEMORY_COUNTERS now{};
        GetProcessMemoryInfo(GetCurrentProcess(), &now, sizeof now);
        return now.WorkingSetSize;
#else
        return 0;
#endif
    }
    // Starting up and opening pages needs far more memory than showing them. The system takes the rest back here.
    // What is still in use returns at once, so this waits until the listener pauses.
    void tidy() {
#ifdef Q_OS_WIN
        HEAP_OPTIMIZE_RESOURCES_INFORMATION heaps{HEAP_OPTIMIZE_RESOURCES_CURRENT_VERSION, 0};
        HeapSetInformation(nullptr, HeapOptimizeResources, &heaps, sizeof heaps);
        SetProcessWorkingSetSize(GetCurrentProcess(), SIZE_MAX, SIZE_MAX);
#endif
        settled = 0;
    }
    // The web player stays loaded between songs, with some 170 MB in processes of its own.
    static void tidyWeb() {
#ifdef Q_OS_WIN
        const HANDLE list = CreateToolhelp32Snapshot(TH32CS_SNAPPROCESS, 0);
        if (list == INVALID_HANDLE_VALUE) return;
        std::vector<PROCESSENTRY32W> all;
        PROCESSENTRY32W entry{sizeof entry};
        for (BOOL more = Process32FirstW(list, &entry); more; more = Process32NextW(list, &entry))
            if (!_wcsicmp(entry.szExeFile, L"msedgewebview2.exe")) all.push_back(entry);
        CloseHandle(list);
        // Only the player of this app: its own children and theirs.
        std::vector<DWORD> ours{GetCurrentProcessId()};
        for (size_t i = 0; i < ours.size(); i++)
            for (const auto &process : all) {
                if (process.th32ParentProcessID != ours[i] || std::count(ours.begin(), ours.end(), process.th32ProcessID)) continue;
                ours.push_back(process.th32ProcessID);
                if (const HANDLE handle = OpenProcess(PROCESS_SET_QUOTA | PROCESS_QUERY_LIMITED_INFORMATION, FALSE, process.th32ProcessID)) {
                    EmptyWorkingSet(handle);
                    CloseHandle(handle);
                }
            }
#endif
    }
public:
    // Tells whether a song plays in the web player.
    void playsWeb(bool on) {
        if (web && !on) parked.start(5000);
        if (on) parked.stop();
        web = on;
    }
    Rest(const Desktop &desktop, QQmlEngine &engine, QQuickWindow *window) : desktop(desktop) {
        QObject::connect(&pause, &QTimer::timeout, window, [this] {
            if (this->desktop.idleFor() < 3) return;
            // A second round follows the first, because covers still arrive after a page has opened.
            if (again && !--again) tidy();
            else if (!settled) settled = used();
            else if (used() > settled + 8 * 1024 * 1024) {
                tidy();
                again = 3;
            }
        });
        // The first round always runs, to clear up after the start.
        settled = 1;
        pause.start(3000);
        parked.setSingleShot(true);
        QObject::connect(&parked, &QTimer::timeout, window, [this] {
            tidyWeb();
            parked.start(60000);
        });
        // A window that stays in the tray or the taskbar gives back its textures. They take a moment to return,
        // so a short look at another app does not count.
        away.setSingleShot(true);
        away.setInterval(60000);
        QObject::connect(window, &QWindow::visibilityChanged, &away, [this](QWindow::Visibility now) {
            now == QWindow::Minimized || now == QWindow::Hidden ? away.start() : away.stop();
        });
        QObject::connect(&away, &QTimer::timeout, window, [this, &engine, window] {
            window->setPersistentSceneGraph(false);
            window->setPersistentGraphics(false);
            window->releaseResources();
            window->setPersistentSceneGraph(true);
            window->setPersistentGraphics(true);
            engine.collectGarbage();
            tidy();
        });
    }
};
