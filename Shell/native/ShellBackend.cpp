// SPDX-License-Identifier: BSD-2-Clause
#include "ShellBackend.h"
#include <QFile>
#include <QFileInfo>
#include <QJsonDocument>
#include <QJsonObject>
#include <QTimer>
#include <cstdio>

ShellBackend::ShellBackend(QString binary, QString session, bool privateMode, QObject* parent)
    : QObject(parent)
    , m_sessionPath(session)
    , m_private(privateMode)
{
    connect(&m_worker, &QProcess::readyReadStandardOutput, this, [this] {
        m_buffer += m_worker.readAllStandardOutput();
        bool stateDirty = false;
        while (true) {
            auto end = m_buffer.indexOf('\n');
            auto length = end < 0 ? m_buffer.size() : end;
            // Bound each frame, not the sum of many valid queued responses.
            if (length > 32 * 1024 * 1024) {
                fail(tr("The browser state exceeded its safety limit."));
                m_worker.kill();
                return;
            }
            if (end < 0) break;
            QJsonParseError parseError;
            auto document = QJsonDocument::fromJson(m_buffer.left(length), &parseError);
            // Consume before emitting: native effects may run a nested dialog
            // event loop, which can deliver another readyRead callback.
            m_buffer.remove(0, end + 1);
            if (parseError.error != QJsonParseError::NoError || !document.isObject()) {
                fail(tr("The browser state could not be read."));
                continue;
            }
            auto response = document.object().toVariantMap();
            bool changed = false;
            if (response.contains("presentation")) {
                auto presentation = response.value("presentation").toMap();
                changed = presentation != m_presentation;
                m_presentation = presentation;
            }
            if (response.contains("can_undo_bookmark")) {
                bool available = response.value("can_undo_bookmark").toBool();
                changed = changed || available != m_canUndoBookmark;
                m_canUndoBookmark = available;
            }
            if (response.contains("shortcut_catalog")) {
                auto catalog = response.value("shortcut_catalog").toList();
                changed = changed || catalog != m_shortcutCatalog;
                m_shortcutCatalog = catalog;
            }
            if (response.contains("state")) {
                auto state = response.value("state").toMap();
                changed = changed || m_state != state;
                m_state = state;
            }
            stateDirty = stateDirty || changed;
            auto effects = response.value("effects").toList();
            // Effects observe their matching state; pure state bursts only
            // publish their final snapshot to QML once per read batch.
            if (stateDirty && (!effects.isEmpty() || !response.value("rejected_native_tab").toString().isEmpty())) {
                emit stateChanged();
                stateDirty = false;
            }
            // Page metadata updates must not erase a query while the user types.
            if (response.value("query").toBool() && (!response.contains("query_text") || response.value("query_text").toString() == m_latestQuery)) {
                m_suggestionsQuery = response.value("query_text", m_latestQuery).toString();
                m_suggestions = response.value("suggestions").toList();
                emit suggestionsChanged();
            }
            if (!response.value("rejected_native_tab").toString().isEmpty())
                emit nativeTabRejected(response.value("rejected_native_tab").toString());
            if (!response.value("error").isNull())
                fail(response.value("error").toString());
            if (!m_ready) {
                m_ready = true;
                emit readyChanged();
            }
            for (auto const& item : effects) emit effect(item.toMap());
        }
        if (stateDirty) emit stateChanged();
    });
    connect(&m_worker, &QProcess::errorOccurred, this, [this](QProcess::ProcessError) { fail(tr("Kyo's Rust core could not start: %1").arg(m_worker.errorString())); });
    connect(&m_worker, &QProcess::readyReadStandardError, this, [this] { auto message = QString::fromUtf8(m_worker.readAllStandardError()); if (!message.trimmed().isEmpty()) fail(message.trimmed()); });
    connect(&m_worker, &QProcess::finished, this, [this](int code, QProcess::ExitStatus status) { if (code != 0 || status == QProcess::CrashExit) fail(tr("Kyo's state process stopped. Restart Kyo to continue.")); });
    m_worker.setProgram(binary);
    QStringList args { "--compact-queries" };
    if (privateMode)
        args << "--private";
    else if (!session.isEmpty())
        args << "--session" << session;
    m_worker.setArguments(args);
    // The first QML compilation can block the GUI event loop. Start this deadline
    // only once Qt has actually observed the child starting, rather than counting
    // interface compilation time against the worker's response time.
    connect(&m_worker, &QProcess::started, this, [this] {
        QTimer::singleShot(10000, this, [this] {
            if (!m_ready && m_worker.state() == QProcess::Running)
                fail(tr("The browser state process has not responded."));
        });
    });
    m_worker.start();
}
ShellBackend::~ShellBackend()
{
    auto workerPid = m_worker.processId();
    m_worker.closeWriteChannel();
    if (!m_worker.waitForFinished(500)) {
        m_worker.kill();
        m_worker.waitForFinished(500);
    }
    if (m_discardSessionOnExit && !m_sessionPath.isEmpty() && m_worker.state() == QProcess::NotRunning) {
        QFile::remove(m_sessionPath);
        QFileInfo info(m_sessionPath);
        QFile::remove(info.path() + "/" + info.completeBaseName() + ".lock");
        if (workerPid > 0)
            QFile::remove(info.path() + "/" + info.completeBaseName() + "." + QString::number(workerPid) + ".tmp");
    }
}
void ShellBackend::command(QVariantMap const& command)
{
    if (!m_ready || m_worker.state() != QProcess::Running) {
        fail(tr("The browser is still starting."));
        return;
    }
    if (command.value("type").toString() == "query") m_latestQuery = command.value("text").toString();
    auto bytes = QJsonDocument(QJsonObject::fromVariantMap(command)).toJson(QJsonDocument::Compact);
    if (bytes.size() > 1024 * 1024) {
        fail(tr("This command is too large."));
        return;
    }
    m_worker.write(bytes + '\n');
}
void ShellBackend::fail(QString const& message)
{
    fprintf(stderr, "Kyo: %s\n", qPrintable(message));
    m_error = message;
    emit errorChanged();
}
void ShellBackend::dismissError()
{
    m_error.clear();
    emit errorChanged();
}

void ShellBackend::iconUpdated(qulonglong id, bool present)
{
    auto key = QString::number(id);
    if (present) {
        m_iconRevision = (m_iconRevision % ((1ULL << 53) - 1)) + 1;
        m_icons.insert(key, QVariant::fromValue(m_iconRevision));
    } else if (!m_icons.remove(key))
        return;
    emit iconsChanged();
}

QString ShellBackend::buildInfo() const
{
    return QStringLiteral("Kyo 0.1.0 · ") + QStringLiteral(KYO_BUILD_COMMIT);
}

void ShellBackend::viewport(int x, int y, int width, int height, bool visible, int radius)
{
    width = qMax(0, width);
    height = qMax(0, height);
    visible = visible && width > 0 && height > 0;
    radius = qBound(0, radius, 24);
    QVariantList value { x, y, width, height, visible, radius };
    if (m_lastViewport == value)
        return;
    m_lastViewport = value;
    emit viewportChanged(x, y, width, height, visible, radius);
}
void ShellBackend::replayViewport()
{
    if (m_lastViewport.size() != 6)
        return;
    auto value = m_lastViewport;
    emit viewportChanged(value[0].toInt(), value[1].toInt(), value[2].toInt(), value[3].toInt(), value[4].toBool(), value[5].toInt());
}
