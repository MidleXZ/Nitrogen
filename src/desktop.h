#pragma once
// What Nitrogen does outside its own pages: global shortcuts, taskbar buttons, starting with Windows,
// the clipboard and copies of chosen pictures.
#include <QAbstractNativeEventFilter>
#include <QBuffer>
#include <QClipboard>
#include <QCoreApplication>
#include <QCryptographicHash>
#include <QDir>
#include <QElapsedTimer>
#include <QEvent>
#include <QGuiApplication>
#include <QImage>
#include <QImageReader>
#include <QNetworkInterface>
#include <QObject>
#include <QSaveFile>
#include <QSettings>
#include <QStandardPaths>
#include <QSysInfo>
#include <QTimer>
#include <QUrl>
#ifdef Q_OS_WIN
#include <QtCore/qt_windows.h>
#include <dwmapi.h>
#include <shobjidl.h>
#endif

class Desktop final : public QObject, public QAbstractNativeEventFilter {
    Q_OBJECT
    Q_PROPERTY(bool autostart READ autostart WRITE setAutostart NOTIFY autostartChanged)
    // Shortcuts that another app already holds.
    Q_PROPERTY(QStringList taken MEMBER m_taken NOTIFY takenChanged)
    // The system asked the app to quit, so windows must not stay open in the tray.
    Q_PROPERTY(bool leaving MEMBER leaving NOTIFY leavingChanged)
    // Other windows hide all of the main window, or the screens are off. Then nothing in it has to move.
    Q_PROPERTY(bool unseen READ isUnseen NOTIFY unseenChanged)
    const bool review;
    bool leaving = false, dark = false, covered = false;
    QTimer watch;
    QStringList m_taken;
    QElapsedTimer touched;
#ifdef Q_OS_WIN
    struct Key { UINT code; const char *action; const char *label; };
    static constexpr Key keys[] = {
        {VK_SPACE, "playpause", "Ctrl+Alt+Space"}, {VK_RIGHT, "next", "Ctrl+Alt+Right"}, {VK_LEFT, "previous", "Ctrl+Alt+Left"},
        {VK_UP, "louder", "Ctrl+Alt+Up"}, {VK_DOWN, "quieter", "Ctrl+Alt+Down"}, {'L', "like", "Ctrl+Alt+L"},
    };
    static constexpr const char *buttons[] = {"previous", "playpause", "next"};
    const UINT created = RegisterWindowMessageW(L"TaskbarButtonCreated");
    ITaskbarList3 *bar = nullptr;
    HWND window = nullptr;
    HPOWERNOTIFY power = nullptr;
    HICON icons[4] = {};
    bool song = false, playing = false, shortcuts = false;

    // Counts a window above only when it is certainly opaque, so in doubt the main window keeps moving.
    bool hidden() const {
        if (!window || !IsWindowVisible(window) || IsIconic(window)) return false;
        DWORD cloaked = 0;
        // Cloaked windows are on another virtual desktop.
        if (SUCCEEDED(DwmGetWindowAttribute(window, DWMWA_CLOAKED, &cloaked, sizeof cloaked)) && cloaked) return true;
        RECT box;
        if (FAILED(DwmGetWindowAttribute(window, DWMWA_EXTENDED_FRAME_BOUNDS, &box, sizeof box))) return false;
        const HRGN open = CreateRectRgnIndirect(&box);
        bool none = false;
        int left = 1000;
        for (HWND above = GetWindow(window, GW_HWNDPREV); above && !none && left--; above = GetWindow(above, GW_HWNDPREV)) {
            if (!IsWindowVisible(above) || IsIconic(above)) continue;
            if (GetWindowLongPtrW(above, GWL_EXSTYLE) & (WS_EX_LAYERED | WS_EX_TRANSPARENT | WS_EX_NOREDIRECTIONBITMAP)) continue;
            if (FAILED(DwmGetWindowAttribute(above, DWMWA_CLOAKED, &cloaked, sizeof cloaked)) || cloaked) continue;
            if (FAILED(DwmGetWindowAttribute(above, DWMWA_EXTENDED_FRAME_BOUNDS, &box, sizeof box))) continue;
            const HRGN cover = CreateRectRgnIndirect(&box), own = CreateRectRgn(0, 0, 0, 0);
            // A window with a shape of its own leaves gaps.
            if (GetWindowRgn(above, own) == ERROR) none = CombineRgn(open, open, cover, RGN_DIFF) == NULLREGION;
            DeleteObject(own);
            DeleteObject(cover);
        }
        DeleteObject(open);
        return none;
    }
    void look() {
        const bool was = isUnseen();
        covered = hidden();
        // Looks more often while hidden, so the page moves again as soon as it shows.
        watch.start(isUnseen() ? 100 : 1000);
        if (was != isUnseen()) emit unseenChanged();
    }
    static HICON icon(const char *name) {
        QImageReader reader(QString(":/icons/%1.svg").arg(name));
        const int side = GetSystemMetrics(SM_CXSMICON);
        reader.setScaledSize({side, side});
        return reader.read().toHICON();
    }
    // The first call adds the buttons. Later calls change them.
    void showButtons(bool add) {
        if (!bar || !window) return;
        THUMBBUTTON row[3] = {};
        const wchar_t *tips[] = {L"Previous", playing ? L"Pause" : L"Play", L"Next"};
        for (UINT i = 0; i < 3; i++) {
            row[i].dwMask = THB_ICON | THB_TOOLTIP | THB_FLAGS;
            row[i].iId = i;
            row[i].hIcon = icons[i == 1 && playing ? 3 : i];
            row[i].dwFlags = song ? THBF_ENABLED : THBF_DISABLED;
            wcscpy_s(row[i].szTip, tips[i]);
        }
        add ? bar->ThumbBarAddButtons(window, 3, row) : bar->ThumbBarUpdateButtons(window, 3, row);
    }
    static QSettings startup() {
        return QSettings("HKEY_CURRENT_USER\\Software\\Microsoft\\Windows\\CurrentVersion\\Run", QSettings::NativeFormat);
    }
#endif
public:
    explicit Desktop(bool review) : review(review) {
        touched.start();
        qApp->installNativeEventFilter(this);
        qApp->installEventFilter(this);
        connect(qGuiApp, &QGuiApplication::commitDataRequest, this, [this] { leave(); });
    }
    void leave() { leaving = true; emit leavingChanged(); }
    bool eventFilter(QObject *, QEvent *event) override {
        switch (event->type()) {
        case QEvent::KeyPress: case QEvent::MouseMove: case QEvent::MouseButtonPress: case QEvent::Wheel: case QEvent::TouchBegin:
            touched.restart();
            break;
        case QEvent::Quit: leave(); break;
        default: break;
        }
        return false;
    }
    bool isUnseen() const { return dark || covered; }
    // Seconds since the last key, click, scroll or movement in a window of the app.
    Q_INVOKABLE qreal idleFor() const { return touched.elapsed() / 1000.0; }
    ~Desktop() override {
        qApp->removeNativeEventFilter(this);
#ifdef Q_OS_WIN
        setShortcuts(false);
        if (bar) bar->Release();
        if (power) UnregisterPowerSettingNotification(power);
        for (auto i : icons) if (i) DestroyIcon(i);
#endif
    }
    bool autostart() const {
#ifdef Q_OS_WIN
        return !review && startup().contains("Nitrogen");
#else
        return false;
#endif
    }
    void setAutostart(bool on) {
#ifdef Q_OS_WIN
        if (review) return;
        auto run = startup();
        if (on) run.setValue("Nitrogen", '"' + QDir::toNativeSeparators(QCoreApplication::applicationFilePath()) + '"');
        else run.remove("Nitrogen");
#else
        Q_UNUSED(on)
#endif
        emit autostartChanged();
    }
    Q_INVOKABLE void setShortcuts(bool on) {
#ifdef Q_OS_WIN
        if (on == shortcuts) return;
        shortcuts = on;
        QStringList lost;
        for (int i = 0; i < int(std::size(keys)); i++) {
            if (!on) UnregisterHotKey(nullptr, i + 1);
            else if (!RegisterHotKey(nullptr, i + 1, MOD_CONTROL | MOD_ALT | (keys[i].code == VK_UP || keys[i].code == VK_DOWN ? 0 : MOD_NOREPEAT), keys[i].code))
                lost << keys[i].label;
        }
        m_taken = lost;
        emit takenChanged();
#else
        Q_UNUSED(on)
#endif
    }
    // Keeps the taskbar buttons in step with playback.
    Q_INVOKABLE void follow(bool hasSong, bool isPlaying) {
#ifdef Q_OS_WIN
        if (song == hasSong && playing == isPlaying) return;
        song = hasSong;
        playing = isPlaying;
        showButtons(false);
#else
        Q_UNUSED(hasSong) Q_UNUSED(isPlaying)
#endif
    }
    Q_INVOKABLE QString path(const QUrl &file) const { return file.toLocalFile(); }
    // This computer's name and where to ask every computer on its networks. Review runs stay on this one.
    Q_INVOKABLE QVariantMap network() const {
        QStringList reach, own;
        if (review) reach << "127.0.0.1", own << "127.0.0.1";
        else for (const auto &card : QNetworkInterface::allInterfaces()) {
            if (!card.flags().testFlags(QNetworkInterface::IsUp | QNetworkInterface::IsRunning | QNetworkInterface::CanBroadcast)) continue;
            for (const auto &entry : card.addressEntries())
                if (!entry.broadcast().isNull()) reach << entry.broadcast().toString(), own << entry.ip().toString();
        }
        return {{"name", QSysInfo::machineHostName()}, {"reach", reach}, {"own", own}};
    }
    Q_INVOKABLE void copy(const QString &text) const { QGuiApplication::clipboard()->setText(text); }
    Q_INVOKABLE void copyPicture(const QImage &picture) const { if (!review) QGuiApplication::clipboard()->setImage(picture); }
    Q_INVOKABLE QString pasted() const { return QGuiApplication::clipboard()->text().left(200); }
    // A small square copy in the data folder, so a cover survives a moved or deleted file.
    // ponytail: replaced covers stay in the folder (about 60 KB each). Sweep them if listeners change covers often.
    Q_INVOKABLE QString keepPicture(const QUrl &from) const {
        QImageReader reader(from.toLocalFile());
        reader.setAutoTransform(true);
        const auto size = reader.size();
        if (size.isValid() && qMin(size.width(), size.height()) > 640)
            reader.setScaledSize(size.scaled(640, 640, Qt::KeepAspectRatioByExpanding));
        auto image = reader.read();
        if (image.isNull()) return {};
        const int side = qMin(image.width(), image.height());
        image = image.copy((image.width() - side) / 2, (image.height() - side) / 2, side, side);
        if (side > 640) image = image.scaled(640, 640, Qt::KeepAspectRatio, Qt::SmoothTransformation);
        QByteArray data;
        QBuffer buffer(&data);
        const char *kind = image.hasAlphaChannel() ? "png" : "jpg";
        image.save(&buffer, kind, 88);
        const auto folder = QStandardPaths::writableLocation(QStandardPaths::AppDataLocation) + "/covers";
        QDir().mkpath(folder);
        QSaveFile file(folder + '/' + QCryptographicHash::hash(data, QCryptographicHash::Sha1).toHex().left(16) + '.' + kind);
        if (!file.open(QIODevice::WriteOnly) || file.write(data) != data.size() || !file.commit()) return {};
        return QUrl::fromLocalFile(file.fileName()).toString();
    }
    bool nativeEventFilter(const QByteArray &, void *message, qintptr *) override {
#ifdef Q_OS_WIN
        auto *msg = static_cast<MSG *>(message);
        if (msg->message == WM_HOTKEY && !msg->hwnd && msg->wParam >= 1 && msg->wParam <= std::size(keys)) {
            emit pressed(keys[msg->wParam - 1].action);
            return true;
        }
        // The main window is created first, so the first taskbar button is its own.
        if (msg->message == created && (!window || window == msg->hwnd)) {
            window = msg->hwnd;
            // The review runs also work while the screens are off.
            if (!power && !review) {
                power = RegisterPowerSettingNotification(window, &GUID_CONSOLE_DISPLAY_STATE, DEVICE_NOTIFY_WINDOW_HANDLE);
                connect(&watch, &QTimer::timeout, this, [this] { look(); });
                look();
            }
            if (!bar && SUCCEEDED(CoCreateInstance(CLSID_TaskbarList, nullptr, CLSCTX_INPROC_SERVER, IID_PPV_ARGS(&bar)))) {
                bar->HrInit();
                const char *names[] = {"skip-back-on", "play-on", "skip-forward-on", "pause-on"};
                for (int i = 0; i < 4; i++) icons[i] = icon(names[i]);
            }
            showButtons(true);
        } else if (msg->message == WM_COMMAND && HIWORD(msg->wParam) == THBN_CLICKED && msg->hwnd == window) {
            emit pressed(buttons[qMin<int>(LOWORD(msg->wParam), 2)]);
        } else if (msg->message == WM_POWERBROADCAST && msg->wParam == PBT_POWERSETTINGCHANGE && power) {
            const auto *change = reinterpret_cast<const POWERBROADCAST_SETTING *>(msg->lParam);
            if (change->PowerSetting != GUID_CONSOLE_DISPLAY_STATE) return false;
            const bool was = isUnseen();
            dark = !change->Data[0];
            if (was != isUnseen()) emit unseenChanged();
        }
#else
        Q_UNUSED(message)
#endif
        return false;
    }
signals:
    void pressed(const QString &action);
    void autostartChanged();
    void takenChanged();
    void leavingChanged();
    void unseenChanged();
};
