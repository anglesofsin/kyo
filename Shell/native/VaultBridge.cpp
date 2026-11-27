// SPDX-License-Identifier: BSD-2-Clause
#include "VaultBridge.h"
#include <QCryptographicHash>
#include <QDir>
#include <QFile>
#include <QFileInfo>
#include <QJsonDocument>
#include <QJsonObject>
#include <QSaveFile>
#include <QStandardPaths>
#include <QTimer>
#include <QUuid>
VaultBridge::VaultBridge(QString coreBinary, QString session, bool privateMode, QObject* parent)
    : QObject(parent)
    , m_binary(QFileInfo(coreBinary).absolutePath() + "/kyo-vault")
    , m_directory(session.isEmpty() ? QString() : QFileInfo(session).absolutePath() + "/vault")
    , m_profile(QString::fromLatin1(QCryptographicHash::hash(QFileInfo(session).absolutePath().toUtf8(), QCryptographicHash::Sha256).toHex()))
    , m_private(privateMode)
{
    if (!m_private && !m_directory.isEmpty()) {
        if (!QDir().mkpath(m_directory)) {
            error("storage_unavailable");
            m_directory.clear();
        } else {
            QFile::setPermissions(m_directory, QFileDevice::ReadOwner | QFileDevice::WriteOwner | QFileDevice::ExeOwner);
            QFile identity(m_directory + "/identity");
            if (identity.open(QIODevice::ReadOnly))
                m_profile = QString::fromLatin1(identity.read(128)).trimmed();
            else {
                m_profile = QUuid::createUuid().toString(QUuid::WithoutBraces);
                QSaveFile file(m_directory + "/identity");
                if (!file.open(QIODevice::WriteOnly)) {
                    error("storage_unavailable");
                    m_directory.clear();
                } else {
                    file.setPermissions(QFileDevice::ReadOwner | QFileDevice::WriteOwner);
                    auto bytes = m_profile.toLatin1();
                    if (file.write(bytes) != bytes.size() || !file.commit()) {
                        error("storage_unavailable");
                        m_directory.clear();
                    }
                }
            }
        }
    }
    m_deadline.setSingleShot(true);
    connect(&m_deadline, &QTimer::timeout, this, [this] { m_process.kill(); error("vault_timeout"); });
    connect(&m_process, &QProcess::readyReadStandardOutput, this, [this] {
        m_output += m_process.readAllStandardOutput();
        if (m_output.size() > 1024 * 1024) {
            m_process.kill();
            error("invalid_response");
        }
    });
    connect(&m_process, &QProcess::errorOccurred, this, [this](QProcess::ProcessError) { error("vault_unavailable"); });
    connect(&m_process, &QProcess::finished, this, [this](int code, QProcess::ExitStatus status) {
        m_deadline.stop();
        if (status != QProcess::NormalExit || code != 0) {
            error("vault_failed");
            return;
        }
        auto document = QJsonDocument::fromJson(m_output);
        m_output.fill('\0');
        m_output.clear();
        if (!document.isObject()) {
            error("invalid_response");
            return;
        }
        m_state = document.object().toVariantMap();
        if (!m_fillRequest.isEmpty() && m_state.value("ok").toBool()) {
            auto value = m_state.value("value").toMap();
            if (m_fillRequest.value("op") == "addresses.fill") {
                for (auto const& entry : m_state.value("entries").toList()) {
                    if (entry.toMap().value("id") == m_fillRequest.value("id"))
                        value = entry.toMap();
                }
                value.insert("kind", "address");
            }
            value.insert("origin", m_fillRequest.value("origin"));
            value.insert("username", m_fillRequest.value("username"));
            emit fillReady(value);
            m_state.remove("value");
        }
        m_fillRequest.clear();
        m_state.insert("busy", false);
        emit stateChanged();
    });
}
void VaultBridge::error(QString const& code)
{
    m_state = { { "ok", false }, { "busy", false }, { "error", code } };
    emit stateChanged();
}
void VaultBridge::request(QVariantMap request)
{
    if (m_private) {
        error("private_mode");
        return;
    }
    if (m_directory.isEmpty()) {
        error("session_unavailable");
        return;
    }
    if (m_process.state() != QProcess::NotRunning) {
        return;
    }
    m_fillRequest.clear();
    if (request.value("op") == "credentials.fill") {
        m_fillRequest = request;
        request["op"] = "credentials.reveal";
    }
    if (request.value("op") == "addresses.fill") {
        m_fillRequest = request;
        request["op"] = "addresses.list";
    }
    if (request.value("op").toString().startsWith("profiles.")) {
        request.insert("roots", QVariantMap { { "data", QStandardPaths::writableLocation(QStandardPaths::GenericDataLocation) }, { "config", QStandardPaths::writableLocation(QStandardPaths::GenericConfigLocation) }, { "cache", QStandardPaths::writableLocation(QStandardPaths::GenericCacheLocation) }, { "runtime", QStandardPaths::writableLocation(QStandardPaths::RuntimeLocation) } });
        QDir profileData(m_directory);
        profileData.cdUp();
        profileData.cdUp();
        request.insert("active_data", profileData.absolutePath());
    }
    request.insert("profile", m_profile);
    request.insert("private", m_private);
    auto bytes = QJsonDocument(QJsonObject::fromVariantMap(request)).toJson(QJsonDocument::Compact);
    if (bytes.size() > 65536) {
        error("request_too_large");
        return;
    }
    m_state = { { "busy", true } };
    m_output.clear();
    emit stateChanged();
    m_process.setProgram(m_binary);
    m_process.setArguments({ "--data-dir", m_directory });
    m_process.start();
    m_process.write(bytes);
    m_process.closeWriteChannel();
    bytes.fill('\0');
    m_deadline.start(30000);
}
