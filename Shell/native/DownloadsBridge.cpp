// SPDX-License-Identifier: BSD-2-Clause
#include "EngineSettingsBridge.h"
#include "ShellBackend.h"
#include <QTimer>
#include <UI/Qt/BrowserWindow.h>
#include <UI/Qt/DownloadPresentation.h>
#include <UI/Qt/RemoteDownloads.h>
#include <algorithm>

namespace Ladybird {

class DownloadsBridge final : public QObject, public RemoteDownloadsObserver {
public:
    DownloadsBridge(ShellBackend& backend, BrowserWindow& window)
        : QObject(&backend), m_backend(backend), m_private(window.is_private())
    {
        m_timer.setSingleShot(true);
        m_timer.setInterval(100);
        connect(&m_timer, &QTimer::timeout, this, [this] { publish(); });
        connect(&backend, &ShellBackend::downloadRequested, this, [this](QString const& action, QString const& id) { request(action, id); });
        publish();
    }

private:
    void download_added(RemoteDownloads::Download const&) override { schedule(); }
    void download_updated(RemoteDownloads::Download const&) override { schedule(); }
    void download_removed(u64, WebView::IsPrivate) override { schedule(); }
    void schedule() { if (!m_timer.isActive()) m_timer.start(); }
    static QString text(StringView value) { return QString::fromUtf8(value.characters_without_null_termination(), static_cast<qsizetype>(value.length())); }
    void publish()
    {
        QVariantList records;
        using Status = WebView::FileDownloader::DownloadStatus;
        for (auto const& download : RemoteDownloads::the().downloads_of_session(m_private)) {
            QString status;
            switch (download.status) {
            case Status::InProgress: status = "downloading"; break;
            case Status::Paused: status = "paused"; break;
            case Status::Completed: status = "completed"; break;
            case Status::Canceled: status = "canceled"; break;
            case Status::Failed: status = "failed"; break;
            }
            auto label = download_status_text(download);
            records.append(QVariantMap {
                { "id", QString::number(static_cast<qulonglong>(download.id)) },
                { "name", text(download.destination.basename()) },
                { "status", status },
                { "description", text(label.bytes_as_string_view()) },
                { "progress", download.progress().value_or(0.0) },
                { "knownSize", download.total_size.has_value() },
                { "canResume", download.can_resume },
                { "downloaded", static_cast<double>(download.downloaded_size) },
                { "total", download.total_size.has_value() ? static_cast<double>(*download.total_size) : 0.0 },
            });
        }
        std::reverse(records.begin(), records.end());
        m_backend.setDownloads(records);
    }
    void request(QString const& action, QString const& rawId)
    {
        auto& downloads = RemoteDownloads::the();
        if (action == "refresh") { publish(); return; }
        if (action == "clear") { downloads.prune_inactive_downloads(m_private); publish(); return; }
        bool valid = false;
        auto id = rawId.toULongLong(&valid);
        auto download = valid ? downloads.download(id) : Optional<RemoteDownloads::Download const&> {};
        if (!download.has_value() || download->is_private != m_private) {
            m_backend.fail(tr("This download is no longer available."));
            return;
        }
        using Status = WebView::FileDownloader::DownloadStatus;
        auto status = download->status;
        if (action == "pause" && download->can_resume && status == Status::InProgress)
            downloads.pause_download(id);
        else if (action == "resume" && download->can_resume && (status == Status::Paused || status == Status::Failed))
            downloads.resume_download(id);
        else if (action == "cancel" && (status == Status::InProgress || status == Status::Paused))
            downloads.cancel_download(id);
        else if (action == "open" && status == Status::Completed)
            downloads.open(id);
        else if (action == "reveal")
            downloads.show_in_folder(id);
        else
            m_backend.fail(tr("This action is unavailable for the download's current state."));
    }
    ShellBackend& m_backend;
    WebView::IsPrivate m_private;
    QTimer m_timer;
};

void connectDownloads(ShellBackend& backend, BrowserWindow& window)
{
    new DownloadsBridge(backend, window);
}

}
