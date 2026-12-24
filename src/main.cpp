#include "core.h"
#include <QGuiApplication>
#include <QFontDatabase>
#include <QQmlApplicationEngine>
#include <QQmlContext>
#include <QQuickWindow>
#include <QQuickStyle>
#include <QStandardPaths>
#include <QJsonDocument>
#include <QJsonObject>
#include <QTimer>
#include <QIcon>
#include <QDir>
#include <QLockFile>

class Backend final : public QObject {
    Q_OBJECT
    rust::Box<Core> core;
    bool attached = false;
public:
    explicit Backend(const QString &path) : core(start(path.toStdString())) {}
    Q_INVOKABLE void send(const QString &name, const QString &data) {
        core->dispatch(name.toStdString(), data.toStdString());
    }
    void tick(QQuickWindow *window) {
        if (!attached) attached = core->attach(window->winId());
        core->pump();
        auto data = core->poll();
        if (!data.empty()) {
            auto doc = QJsonDocument::fromJson(QByteArray(data.data(),data.size()));
            emit changed(doc.object().toVariantMap());
        }
    }
public slots:
    void snapshot(const QString &name) {
        if (auto *window = qobject_cast<QQuickWindow*>(sender()))
            window->grabWindow().save("captures/" + name + ".png");
    }
signals:
    void changed(const QVariantMap &patch);
};

int main(int argc, char **argv) {
    QGuiApplication app(argc, argv);
    app.setOrganizationName("Nitrogen");
    app.setApplicationName("Nitrogen");
    app.setWindowIcon(QIcon(":/icons/audio-lines.svg"));
    QQuickStyle::setStyle("Basic");
    QFontDatabase::addApplicationFont(":/qml/Manrope.ttf");
    const bool capture = app.arguments().contains("--capture");
    if (capture) {
        QStandardPaths::setTestModeEnabled(true);
        app.setApplicationName("NitrogenPreview");
    }
    auto folder = QStandardPaths::writableLocation(QStandardPaths::AppDataLocation);
    QDir().mkpath(folder);
    QLockFile lock(folder + "/library.lock");
    if (!lock.tryLock()) {
        qWarning("Could not lock the Nitrogen library. Check whether another copy is running.");
        return 2;
    }
    Backend backend(folder + "/library.json");
    QQmlApplicationEngine engine;
    engine.rootContext()->setContextProperty("backend", &backend);
    engine.rootContext()->setContextProperty("capturing", capture);
    engine.load(QUrl("qrc:/qml/Main.qml"));
    if(engine.rootObjects().isEmpty()) return 1;
    auto window = qobject_cast<QQuickWindow*>(engine.rootObjects().first());
    QTimer timer;
    QObject::connect(&timer, &QTimer::timeout, window, [&] { backend.tick(window); });
    timer.start(16);
    if (capture) {
        QDir().mkpath("captures");
        QObject::connect(window, SIGNAL(shot(QString)), &backend, SLOT(snapshot(QString)));
    }
    return app.exec();
}
#include "main.moc"
