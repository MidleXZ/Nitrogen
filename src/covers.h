#pragma once
// Covers for the interface. Only the small encoded file stays in memory. Each window decodes its own texture from it.
#include <QBuffer>
#include <QFile>
#include <QImageReader>
#include <QNetworkAccessManager>
#include <QNetworkDiskCache>
#include <QNetworkReply>
#include <QQuickAsyncImageProvider>
#include <QQuickTextureFactory>
#include <QQuickWindow>
#include <QStandardPaths>
#include <QThread>
#include <QThreadPool>
#include <atomic>
#include <utility>

class CoverTexture final : public QQuickTextureFactory {
    const QByteArray file;
    const QSize wanted, size;
    // Decoded once to check the file. The first window takes it.
    mutable QImage first;
public:
    // Fills the wanted frame like PreserveAspectCrop and never enlarges a picture.
    static QImage decode(QByteArray file, QSize wanted) {
        QBuffer buffer(&file);
        buffer.open(QIODevice::ReadOnly);
        QImageReader reader(&buffer);
        const auto size = reader.size();
        if (size.isValid() && !wanted.isEmpty()) {
            const auto scale = std::max(double(wanted.width()) / size.width(), double(wanted.height()) / size.height());
            if (scale < 1)
                reader.setScaledSize({qRound(size.width() * scale), qRound(size.height() * scale)});
        }
        return reader.read();
    }
    CoverTexture(const QByteArray &file, QSize wanted, const QImage &image) : file(file), wanted(wanted), size(image.size()), first(image) {}
    QSGTexture *createTexture(QQuickWindow *window) const override {
        const auto image = first.isNull() ? decode(file, wanted) : std::exchange(first, {});
        return window->createTextureFromImage(image);
    }
    QSize textureSize() const override { return size; }
    int textureByteCount() const override { return size.width() * size.height() * 4; }
    QImage image() const override { return decode(file, wanted); }
};

class CoverResponse final : public QQuickImageResponse {
    const QSize wanted;
    QByteArray file;
    QImage image;
    QString error;
    std::atomic_bool dropped = false;
public:
    explicit CoverResponse(QSize wanted) : wanted(wanted) {}
    QString errorString() const override { return error; }
    QQuickTextureFactory *textureFactory() const override { return image.isNull() ? nullptr : new CoverTexture(file, wanted, image); }
    void cancel() override { dropped = true; }
    void fail(const QString &why) { error = why; emit finished(); }
    void open(const QByteArray &data) {
        if (dropped) return fail("Cancelled");
        file = data;
        image = CoverTexture::decode(file, wanted);
        if (image.isNull()) return fail("Not a picture");
        emit finished();
    }
};

// image://cover/<percent-encoded address of a picture on the web or on this computer>
class Covers final : public QQuickAsyncImageProvider {
    QThread thread;
    QThreadPool decoders;
    QNetworkAccessManager *net = new QNetworkAccessManager;
public:
    Covers() {
        decoders.setMaxThreadCount(2);
        auto *cache = new QNetworkDiskCache(net);
        cache->setCacheDirectory(QStandardPaths::writableLocation(QStandardPaths::CacheLocation) + "/artwork");
        cache->setMaximumCacheSize(96 * 1024 * 1024);
        net->setCache(cache);
        net->moveToThread(&thread);
        QObject::connect(&thread, &QThread::finished, net, &QObject::deleteLater);
        thread.start(QThread::LowPriority);
    }
    ~Covers() override {
        thread.quit();
        thread.wait();
        decoders.waitForDone();
    }
    QQuickImageResponse *requestImageResponse(const QString &id, const QSize &size) override {
        auto *response = new CoverResponse(size);
        const QUrl url(QUrl::fromPercentEncoding(id.toUtf8()));
        QMetaObject::invokeMethod(net, [this, response, url] {
            if (url.isLocalFile()) {
                decoders.start([response, path = url.toLocalFile()] {
                    QFile file(path);
                    file.open(QIODevice::ReadOnly) ? response->open(file.readAll()) : response->fail(file.errorString());
                });
                return;
            }
            QNetworkRequest request(url);
            // Avoids header compression failures seen with many covers over one HTTP/2 connection. Covers never change.
            request.setAttribute(QNetworkRequest::Http2AllowedAttribute, false);
            request.setAttribute(QNetworkRequest::CacheLoadControlAttribute, QNetworkRequest::PreferCache);
            auto *reply = net->get(request);
            QObject::connect(reply, &QNetworkReply::finished, reply, [this, response, reply] {
                reply->deleteLater();
                if (reply->error()) response->fail(reply->errorString());
                else decoders.start([response, data = reply->readAll()] { response->open(data); });
            });
        });
        return response;
    }
};
