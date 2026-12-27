#include "core.h"
#include "updater.h"
#include <QAbstractNativeEventFilter>
#include <QDir>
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
#include <QQmlNetworkAccessManagerFactory>
#include <QNetworkAccessManager>
#include <QNetworkDiskCache>
#include <QNetworkRequest>
#include <QQuickStyle>
#include <QQuickWindow>
#include <QStandardPaths>
#include <QThreadPool>
#include <QTimer>
#include <functional>
#ifdef Q_OS_WIN
#include <QtCore/qt_windows.h>
#endif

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

// Artwork is requested at several sizes. Share encoded responses across views and
// avoid HTTP/2 header compression failures seen with concurrent cover requests.
class ArtworkNetwork final : public QNetworkAccessManager {
public:
    using QNetworkAccessManager::QNetworkAccessManager;
protected:
    QNetworkReply *createRequest(Operation op, const QNetworkRequest &original, QIODevice *outgoing) override {
        auto request = original;
        if (request.url().scheme() == "https") {
            request.setAttribute(QNetworkRequest::Http2AllowedAttribute, false);
            request.setAttribute(QNetworkRequest::CacheLoadControlAttribute, QNetworkRequest::PreferCache);
        }
        return QNetworkAccessManager::createRequest(op, request, outgoing);
    }
};
class ArtworkFactory final : public QQmlNetworkAccessManagerFactory {
public:
    QNetworkAccessManager *create(QObject *parent) override {
        auto *manager = new ArtworkNetwork(parent);
        auto *cache = new QNetworkDiskCache(manager);
        cache->setCacheDirectory(QStandardPaths::writableLocation(QStandardPaths::CacheLocation) + "/artwork");
        cache->setMaximumCacheSize(96 * 1024 * 1024);
        manager->setCache(cache);
        return manager;
    }
};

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
    void emitMedia(const QString &action) { emit media(action); }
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
    void media(const QString &action);
};

#ifdef Q_OS_WIN
class MediaKeys final : public QAbstractNativeEventFilter {
    std::function<void(const QString &)> callback;
public:
    explicit MediaKeys(std::function<void(const QString &)> cb) : callback(std::move(cb)) {}
    bool nativeEventFilter(const QByteArray &type, void *message, qintptr *) override {
        if (type != "windows_generic_MSG" && type != "windows_dispatcher_MSG")
            return false;
        auto *msg = static_cast<MSG *>(message);
        if (msg->message != WM_APPCOMMAND)
            return false;
        const char *name = nullptr;
        switch (GET_APPCOMMAND_LPARAM(msg->lParam)) {
        case APPCOMMAND_MEDIA_PLAY_PAUSE: name = "playpause"; break;
        case APPCOMMAND_MEDIA_NEXTTRACK: name = "next"; break;
        case APPCOMMAND_MEDIA_PREVIOUSTRACK: name = "previous"; break;
        case APPCOMMAND_MEDIA_STOP: name = "stop"; break;
        default: break;
        }
        if (!name)
            return false;
        callback(QString::fromLatin1(name));
        return true;
    }
};
#endif

int main(int argc, char **argv) {
    QGuiApplication app(argc, argv);
    app.setOrganizationName("Nitrogen");
    app.setApplicationName("Nitrogen");
    app.setApplicationVersion(NITROGEN_VERSION);
    app.setWindowIcon(QIcon(":/packaging/nitrogen.svg"));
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
    Backend backend(folder + "/library.json");
    backend.setVerbose(capture);
    Updater updater(capture);
    ArtworkFactory artwork;
    QQmlApplicationEngine engine;
    engine.setNetworkAccessManagerFactory(&artwork);
    engine.rootContext()->setContextProperty("backend", &backend);
    engine.rootContext()->setContextProperty("updater", &updater);
    engine.rootContext()->setContextProperty("capturing", capture);
    engine.load(QUrl("qrc:/qml/Main.qml"));
    if (engine.rootObjects().isEmpty())
        return 1;
    auto window = qobject_cast<QQuickWindow *>(engine.rootObjects().first());
#ifdef Q_OS_WIN
    MediaKeys keys([&backend](const QString &action) { backend.emitMedia(action); });
    app.installNativeEventFilter(&keys);
#endif
    QTimer timer;
    QObject::connect(&timer, &QTimer::timeout, window, [&] { backend.tick(window); });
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
