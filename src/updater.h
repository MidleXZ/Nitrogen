#pragma once
#include <QCoreApplication>
#include <QCryptographicHash>
#include <QDesktopServices>
#include <QDir>
#include <QFileInfo>
#include <QJsonArray>
#include <QJsonDocument>
#include <QJsonObject>
#include <QNetworkAccessManager>
#include <QNetworkReply>
#include <QProcess>
#include <QSaveFile>
#include <QSettings>
#include <QStandardPaths>
#include <QUrl>
#include <QVersionNumber>
#include <memory>

// Finds a newer release on GitHub, downloads its package and starts it once the app has closed.
class Updater final : public QObject {
    Q_OBJECT
    // "" (nothing to say), "found", "loading", "ready" or "failed".
    Q_PROPERTY(QString state READ state NOTIFY changed)
    Q_PROPERTY(QString version READ version NOTIFY changed)
    Q_PROPERTY(QString notes READ notes NOTIFY changed)
    Q_PROPERTY(bool installs READ installs NOTIFY changed)
    Q_PROPERTY(double progress READ progress NOTIFY changed)
    QNetworkAccessManager net;
    QString feed = "https://api.github.com/repos/MidleXZ/Nitrogen/releases/latest";
    QString files = "https://github.com/MidleXZ/Nitrogen/releases/download/";
    bool review = false;
    QString m_state, m_version, m_notes, target;
    double m_progress = 0;
    QUrl package;
    QByteArray digest;
    QStringList arguments;
    QNetworkReply *download = nullptr;

    void set(const QString &state) { m_state = state; emit changed(); }
    QNetworkRequest request(const QUrl &url) const {
        QNetworkRequest r(url);
        r.setHeader(QNetworkRequest::UserAgentHeader, "Nitrogen");
        r.setTransferTimeout(30000); // Without any data, so a slow download may take longer.
        return r;
    }
    // Decides where the package goes. Leaves the target empty when this copy cannot replace itself.
    QString choosePackage() {
        target.clear();
        arguments.clear();
        const auto cache = QStandardPaths::writableLocation(QStandardPaths::CacheLocation) + "/update";
        QDir(cache).removeRecursively();
#if defined(Q_OS_WIN)
        const QString name = "Nitrogen-windows-x64-setup.exe";
        const QString here = QDir(QCoreApplication::applicationDirPath()).canonicalPath();
        for (const QString root : {"HKEY_LOCAL_MACHINE", "HKEY_CURRENT_USER"}) {
            const QSettings entry(root + "\\Software\\Microsoft\\Windows\\CurrentVersion\\Uninstall\\{8D3A3B5E-2C6F-4F0C-9D5D-6A2B1A7E4C11}_is1", QSettings::NativeFormat);
            const auto folder = entry.value("InstallLocation").toString();
            if (review || (!folder.isEmpty() && QDir(folder).canonicalPath().compare(here, Qt::CaseInsensitive) == 0)) {
                target = cache + "/" + name;
                arguments = {"/SILENT", "/NORESTART", root == "HKEY_LOCAL_MACHINE" ? "/ALLUSERS" : "/CURRENTUSER", "/RELAUNCH=1"};
                break;
            }
        }
#elif defined(Q_OS_MACOS)
        const QString name = "Nitrogen-macos-universal.pkg";
        target = cache + "/" + name;
#else
        const QString name = "Nitrogen-linux-x86_64.AppImage";
        const auto image = qEnvironmentVariable("APPIMAGE");
        if (!image.isEmpty() && QFileInfo(image).isWritable() && QFileInfo(QFileInfo(image).path()).isWritable())
            target = image;
#endif
        return name;
    }
public:
    // A capture run never contacts GitHub. It can read a test feed on this computer instead.
    explicit Updater(bool capture) : review(capture) {
        if (!capture)
            return;
        feed.clear();
        for (const auto &arg : QCoreApplication::arguments())
            if (arg.startsWith("--update-feed=http://127.0.0.1:")) {
                feed = arg.mid(14);
                files = QUrl(feed).resolved(QUrl("/")).toString();
            }
    }
    QString state() const { return m_state; }
    QString version() const { return m_version; }
    QString notes() const { return m_notes; }
    bool installs() const { return !target.isEmpty() && package.isValid() && digest.size() == 32; }
    double progress() const { return m_progress; }

    Q_INVOKABLE void check() {
        if (feed.isEmpty() || !m_state.isEmpty())
            return;
        auto *reply = net.get(request(QUrl(feed)));
        connect(reply, &QNetworkReply::finished, this, [this, reply] {
            reply->deleteLater();
            // Being offline is no reason to bother anyone.
            if (reply->error() != QNetworkReply::NoError || !m_state.isEmpty())
                return;
            const auto release = QJsonDocument::fromJson(reply->readAll()).object();
            auto tag = release["tag_name"].toString();
            if (tag.startsWith('v'))
                tag.remove(0, 1);
            const auto latest = QVersionNumber::fromString(tag).normalized();
            if (latest <= QVersionNumber::fromString(QCoreApplication::applicationVersion()).normalized())
                return;
            m_version = latest.toString();
            m_notes = release["body"].toString();
            package.clear();
            digest.clear();
            const auto name = choosePackage();
            for (const auto &item : release["assets"].toArray()) {
                const auto asset = item.toObject();
                const auto url = asset["browser_download_url"].toString();
                const auto hash = asset["digest"].toString();
                if (asset["name"].toString() != name || !url.startsWith(files) || !hash.startsWith("sha256:"))
                    continue;
                package = QUrl(url);
                digest = QByteArray::fromHex(hash.mid(7).toLatin1());
            }
            set("found");
        });
    }
    Q_INVOKABLE void dismiss() {
        if (m_state != "ready")
            set("");
        if (download)
            download->abort();
    }
    Q_INVOKABLE void openPage() {
        QDesktopServices::openUrl(QUrl("https://github.com/MidleXZ/Nitrogen/releases/latest"));
        dismiss();
    }
    Q_INVOKABLE void install() {
        if (!installs() || download)
            return;
        m_progress = 0;
        set("loading");
        QDir().mkpath(QFileInfo(target).path());
        // Nothing appears under the final name until the whole file matches its checksum.
        auto file = std::make_shared<QSaveFile>(target);
        auto hash = std::make_shared<QCryptographicHash>(QCryptographicHash::Sha256);
        auto written = std::make_shared<bool>(file->open(QIODevice::WriteOnly));
        auto *reply = download = net.get(request(package));
        connect(reply, &QNetworkReply::readyRead, this, [=] {
            const auto part = reply->readAll();
            hash->addData(part);
            *written = *written && file->write(part) == part.size();
        });
        connect(reply, &QNetworkReply::downloadProgress, this, [this](qint64 at, qint64 of) {
            m_progress = of > 0 ? double(at) / of : 0;
            emit changed();
        });
        connect(reply, &QNetworkReply::finished, this, [=, this] {
            reply->deleteLater();
            download = nullptr;
            if (m_state != "loading") // Cancelled.
                return;
            if (reply->error() != QNetworkReply::NoError || !*written || hash->result() != digest)
                return set("failed");
#if defined(Q_OS_LINUX)
            file->setPermissions(file->permissions() | QFileDevice::ExeOwner | QFileDevice::ExeUser);
#endif
            if (!file->commit())
                return set("failed");
            set("ready");
            QCoreApplication::quit();
        });
    }
    // Runs after the library is unlocked, so the new version can open it.
    void launch() {
        if (m_state != "ready")
            return;
#if defined(Q_OS_MACOS)
        const bool started = QProcess::startDetached("/usr/bin/open", {target});
#else
        const bool started = QProcess::startDetached(target, arguments);
#endif
        if (!started)
            openPage();
    }
signals:
    void changed();
};
