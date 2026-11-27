// SPDX-License-Identifier: BSD-2-Clause
#pragma once
#include <QObject>
#include <QProcess>
#include <QVariantMap>

// The only command bridge belongs to the browser chrome's QML engine. Web pages
// are rendered by Ladybird in a different process and never receive this object.
class ShellBackend final : public QObject {
    Q_OBJECT
    Q_PROPERTY(QVariantMap state READ state NOTIFY stateChanged)
    Q_PROPERTY(QVariantMap icons READ icons NOTIFY iconsChanged)
    Q_PROPERTY(QVariantList suggestions READ suggestions NOTIFY suggestionsChanged)
    Q_PROPERTY(QString error READ error NOTIFY errorChanged)
    Q_PROPERTY(bool nativeContent READ nativeContent NOTIFY nativeContentChanged)
    Q_PROPERTY(bool ready READ ready NOTIFY readyChanged)
    Q_PROPERTY(bool canGoBack READ canGoBack NOTIFY navigationChanged)
    Q_PROPERTY(bool canGoForward READ canGoForward NOTIFY navigationChanged)
    Q_PROPERTY(bool privateMode READ privateMode CONSTANT)
public:
    explicit ShellBackend(QString binary, QString session, bool privateMode, QObject* parent = nullptr);
    ~ShellBackend() override;
    QVariantMap state() const { return m_state; }
    QVariantMap icons() const { return m_icons; }
    void iconUpdated(qulonglong id, bool present);
    QVariantList suggestions() const { return m_suggestions; }
    QString error() const { return m_error; }
    bool nativeContent() const { return m_nativeContent; }
    void setNativeContent() { m_nativeContent = true; emit nativeContentChanged(); }
    bool ready() const { return m_ready; }
    bool canGoBack() const { return m_canGoBack; }
    bool canGoForward() const { return m_canGoForward; }
    void navigationUpdated(bool back, bool forward) {
        if (back == m_canGoBack && forward == m_canGoForward) return;
        m_canGoBack = back;
        m_canGoForward = forward;
        emit navigationChanged();
    }
    bool privateMode() const { return m_private; }
    Q_INVOKABLE void viewport(int x, int y, int width, int height, bool visible, int radius = 10) { emit viewportChanged(x, y, width, height, visible, qBound(0, radius, 24)); }
    Q_INVOKABLE void command(QVariantMap const& command);
    Q_INVOKABLE void dismissError();
    Q_INVOKABLE void moveWindow() { emit moveWindowRequested(); }
    Q_INVOKABLE void resizeWindow(int edges) { emit resizeWindowRequested(edges); }
    void fail(QString const& message);
signals:
    void moveWindowRequested();
    void resizeWindowRequested(int edges);
    void viewportChanged(int x, int y, int width, int height, bool visible, int radius);
    void stateChanged();
    void iconsChanged();
    void suggestionsChanged();
    void errorChanged();
    void readyChanged();
    void nativeContentChanged();
    void navigationChanged();
    void effect(QVariantMap const& effect);

private:
    QProcess m_worker;
    QByteArray m_buffer;
    QVariantMap m_state;
    QVariantMap m_icons;
    qulonglong m_iconRevision { 0 };
    QVariantList m_suggestions;
    QString m_error;
    bool m_ready { false };
    bool m_nativeContent { false };
    bool m_canGoBack { false };
    bool m_canGoForward { false };
    bool m_private { false };
};
