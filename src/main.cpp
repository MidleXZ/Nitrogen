#include "core.h"
#include "covers.h"
#include "desktop.h"
#include "rest.h"
#include "updater.h"
#include <QDir>
#include <QElapsedTimer>
#include <QFontDatabase>
#include <QGuiApplication>
#include <QFile>
#include <QIcon>
#include <QJsonDocument>
#include <QJsonObject>
#include <QLockFile>
#include <QMutex>
#include <QQmlApplicationEngine>
#include <QQmlContext>
#include <QQuickStyle>
#include <QQuickWindow>
#include <QScreen>
#include <QStandardPaths>
#include <QThreadPool>
#include <QThread>
#include <QTimer>
#include <atomic>
#include <memory>

static QFile *logFile = nullptr;
static QMutex logLock;
static void logHandler(QtMsgType type, const QMessageLogContext &, const QString &msg) {
    QMutexLocker lock(&logLock);
    if (!logFile)
        return;
    const char *kind = type == QtDebugMsg ? "debug" : type == QtInfoMsg ? "info"
        : type == QtWarningMsg ? "warning" : type == QtCriticalMsg ? "critical" : "fatal";
    logFile->write(QByteArray(kind) + ": " + msg.toUtf8() + "\n");
    logFile->flush();
}

class Backend final : public QObject {
    Q_OBJECT
    rust::Box<Core> core;
    bool attached = false;
    bool verbose = false;
public:
    explicit Backend(const QString &path) : core(start(path.toStdString())) {}
    void setVerbose(bool on) { verbose = on; }
    Q_INVOKABLE void send(const QString &name, const QString &data) {
        core->dispatch(name.toStdString(), data.toStdString());
    }
    // Not every screen and driver holds frames back. Without this a window can draw each picture two or three times.
    // Runs on the thread that draws the window, where waiting is what a held back frame does as well.
    Q_INVOKABLE void pace(QObject *object) {
        auto *w = qobject_cast<QQuickWindow *>(object);
        if (!w) return;
        auto least = std::make_shared<std::atomic<qint64>>(0);
        const auto measure = [w, least] { *least = w->screen() ? qint64(0.9e9 / std::max(30., w->screen()->refreshRate())) : 0; };
        measure();
        connect(w, &QWindow::screenChanged, w, measure);
        connect(w, &QQuickWindow::frameSwapped, w, [least, last = QElapsedTimer()]() mutable {
            const auto early = last.isValid() ? *least - last.nsecsElapsed() : 0;
            if (early > 0) QThread::usleep(early / 1000);
            last.start();
        }, Qt::DirectConnection);
    }
    Q_INVOKABLE bool startMove(QObject *window) {
        if (auto *w = qobject_cast<QQuickWindow *>(window))
            return w->startSystemMove();
        return false;
    }
    Q_INVOKABLE bool startResize(QObject *window, int edges) {
        if (auto *w = qobject_cast<QQuickWindow *>(window))
            return w->startSystemResize(Qt::Edges(edges));
        return false;
    }
    Q_INVOKABLE void report(const QString &line) {
        if (!verbose)
            return;
        QFile file("captures/report.txt");
        if (file.open(QIODevice::Append | QIODevice::Text)) {
            file.write(line.toUtf8() + "\n");
        }
    }
    void tick(QQuickWindow *window) {
        if (!attached) attached = core->attach(window->winId());
        core->pump();
        auto data = core->poll();
        if (!data.empty()) {
            auto doc = QJsonDocument::fromJson(QByteArray(data.data(), data.size()));
            emit changed(doc.object().toVariantMap());
        }
    }
    Q_INVOKABLE void grab(QObject *window, const QString &name) {
        if (auto *w = qobject_cast<QQuickWindow *>(window))
            save(w->grabWindow(), name);
    }
public slots:
    void snapshot(const QString &name) {
        if (auto *window = qobject_cast<QQuickWindow *>(sender()))
            save(window->grabWindow(), name);
    }
private:
    // Encoding runs on a worker, so captured motion keeps its real timing.
    static void save(const QImage &image, const QString &name) {
        QThreadPool::globalInstance()->start([image, name] { image.save("captures/" + name + ".png"); });
    }
signals:
    void changed(const QVariantMap &patch);
};

int main(int argc, char **argv) {
    QGuiApplication app(argc, argv);
    app.setOrganizationName("Nitrogen");
    app.setApplicationName("Nitrogen");
    app.setApplicationVersion(NITROGEN_VERSION);
    app.setWindowIcon(QIcon(":/packaging/nitrogen.svg"));
    // Main.qml quits when the main window closes. In the tray, no other window may end the app.
    app.setQuitOnLastWindowClosed(false);
    QQuickStyle::setStyle("Basic");
    QFontDatabase::addApplicationFont(":/qml/Manrope.ttf");
    const bool capture = app.arguments().contains("--capture");
    if (capture) {
        QStandardPaths::setTestModeEnabled(true);
        // A numbered profile lets several review runs work side by side.
        QString profile = "NitrogenPreview";
        for (const auto &arg : app.arguments())
            if (arg.startsWith("--profile="))
                profile += "-" + QString::number(arg.mid(10).toInt());
        app.setApplicationName(profile);
        QDir().mkpath("captures");
        QFile::remove("captures/report.txt");
        logFile = new QFile("captures/qml.log");
        logFile->open(QIODevice::WriteOnly | QIODevice::Truncate);
        qInstallMessageHandler(logHandler);
    }
    auto folder = QStandardPaths::writableLocation(QStandardPaths::AppDataLocation);
    QDir().mkpath(folder);
    QLockFile lock(folder + "/library.lock");
    if (!lock.tryLock()) {
        qWarning("Could not lock the Nitrogen library. Check whether another copy is running.");
        return 2;
    }
#ifdef Q_OS_WIN
    // WebView2 keeps its data beside the program by default. An installed copy cannot write
    // there, so the web player failed to start and songs opened in the browser instead.
    const auto webData = QDir::toNativeSeparators(
        QStandardPaths::writableLocation(QStandardPaths::AppLocalDataLocation) + "/WebView2");
    QDir().mkpath(webData);
    SetEnvironmentVariableW(L"WEBVIEW2_USER_DATA_FOLDER", reinterpret_cast<const wchar_t *>(webData.utf16()));
    // The web player only carries sound here, so it needs no graphics process. That saves some 75 MB.
    SetEnvironmentVariableW(L"WEBVIEW2_ADDITIONAL_BROWSER_ARGUMENTS", L"--disable-gpu --disable-software-rasterizer --in-process-gpu");
#endif
    Backend backend(folder + "/library.json");
    backend.setVerbose(capture);
    Updater updater(capture);
    Desktop desktop(capture);
    QQmlApplicationEngine engine;
    engine.addImageProvider("cover", new Covers);
    engine.rootContext()->setContextProperty("backend", &backend);
    engine.rootContext()->setContextProperty("updater", &updater);
    engine.rootContext()->setContextProperty("desktop", &desktop);
    engine.rootContext()->setContextProperty("capturing", capture);
    engine.load(QUrl("qrc:/qml/Main.qml"));
    if (engine.rootObjects().isEmpty())
        return 1;
    auto window = qobject_cast<QQuickWindow *>(engine.rootObjects().first());
    Rest rest(desktop, engine, window);
    backend.pace(window);
    QObject::connect(&backend, &Backend::changed, window, [&](const QVariantMap &patch) {
        if (patch.contains("state")) rest.playsWeb(patch["state"].toMap()["embed"].toBool());
    });
    QTimer timer;
    QObject::connect(&timer, &QTimer::timeout, window, [&] {
        backend.tick(window);
        // While nobody can see a window, nothing on screen waits for news.
        const auto windows = app.topLevelWindows();
        const int pace = std::any_of(windows.begin(), windows.end(), [&](const QWindow *w) { return w->isExposed() && !(w == window && desktop.isUnseen()); }) ? 16 : 200;
        if (timer.interval() != pace) timer.setInterval(pace);
    });
    timer.start(16);
    if (capture) {
        QObject::connect(window, SIGNAL(shot(QString)), &backend, SLOT(snapshot(QString)));
    }
    const int code = app.exec();
    lock.unlock();
    updater.launch();
    return code;
}
#include "main.moc"
