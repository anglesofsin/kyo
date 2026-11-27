// SPDX-License-Identifier: BSD-2-Clause
#pragma once
#include <QObject>
#include <QProcess>
#include <QTimer>
#include <QVariantMap>
class VaultBridge final : public QObject {
    Q_OBJECT
    Q_PROPERTY(QVariantMap state READ state NOTIFY stateChanged)
public:
    VaultBridge(QString coreBinary, QString session, bool privateMode, QObject* parent = nullptr);
    QVariantMap state() const { return m_state; }
    Q_INVOKABLE void request(QVariantMap request);
signals:
    void stateChanged();
    void fillReady(QVariantMap const& value);

private:
    void error(QString const& code);
    QProcess m_process;
    QTimer m_deadline;
    QVariantMap m_state;
    QVariantMap m_fillRequest;
    QByteArray m_output;
    QString m_binary;
    QString m_directory;
    QString m_profile;
    bool m_private;
};
