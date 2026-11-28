// SPDX-License-Identifier: BSD-2-Clause
#pragma once
#include <QObject>
#include <QPoint>
#include <QProcess>
#include <QVariantMap>

// The only command bridge belongs to the browser chrome's QML engine. Web pages
// are rendered by Ladybird in a different process and never receive this object.
class ShellBackend final : public QObject {
    Q_OBJECT
    Q_PROPERTY(QVariantMap state READ state NOTIFY stateChanged)
    Q_PROPERTY(QVariantMap presentation READ presentation NOTIFY stateChanged)
    Q_PROPERTY(QVariantList downloads READ downloads NOTIFY downloadsChanged)
    Q_PROPERTY(QPoint pointerPosition READ pointerPosition NOTIFY pointerPositionChanged)
    Q_PROPERTY(bool panelBackdropReady READ panelBackdropReady NOTIFY panelBackdropChanged)
    Q_PROPERTY(qulonglong panelBackdropVersion READ panelBackdropVersion NOTIFY panelBackdropChanged)
    Q_PROPERTY(QString powerStatus READ powerStatus NOTIFY powerStatusChanged)
    Q_PROPERTY(bool preview READ preview NOTIFY previewChanged)
    Q_PROPERTY(bool chromeMenusOpen READ chromeMenusOpen NOTIFY chromeMenusChanged)
    Q_PROPERTY(bool canUndoBookmark READ canUndoBookmark NOTIFY stateChanged)
    Q_PROPERTY(QString buildInfo READ buildInfo CONSTANT)
    Q_PROPERTY(QVariantList shortcutCatalog READ shortcutCatalog NOTIFY stateChanged)
    Q_PROPERTY(bool shortcutRecording MEMBER m_shortcutRecording NOTIFY shortcutRecordingChanged)
    Q_PROPERTY(QVariantMap icons READ icons NOTIFY iconsChanged)
    Q_PROPERTY(QVariantList suggestions READ suggestions NOTIFY suggestionsChanged)
    Q_PROPERTY(QString suggestionsQuery READ suggestionsQuery NOTIFY suggestionsChanged)
    Q_PROPERTY(QString error READ error NOTIFY errorChanged)
    Q_PROPERTY(bool nativeContent READ nativeContent NOTIFY nativeContentChanged)
    Q_PROPERTY(bool ready READ ready NOTIFY readyChanged)
    Q_PROPERTY(bool canGoBack READ canGoBack NOTIFY navigationChanged)
    Q_PROPERTY(bool canGoForward READ canGoForward NOTIFY navigationChanged)
    Q_PROPERTY(QVariantMap engineState READ engineState NOTIFY engineStateChanged)
    Q_PROPERTY(bool privateMode READ privateMode CONSTANT)
    Q_PROPERTY(QVariantMap tabAudio READ tabAudio NOTIFY mediaChanged)
    Q_PROPERTY(QVariantMap nowPlaying READ nowPlaying NOTIFY mediaChanged)
public:
    QVariantMap presentation() const { return m_presentation; }
    QVariantMap tabAudio() const { return m_tabAudio; }
    QVariantMap nowPlaying() const { return m_nowPlaying; }
    void setTabAudio(qulonglong id, QVariantMap const& value) { auto key = QString::number(id); if (m_tabAudio.value(key).toMap() != value) { m_tabAudio[key] = value; emit mediaChanged(); } }
    void removeTabAudio(qulonglong id) { if (m_tabAudio.remove(QString::number(id))) emit mediaChanged(); }
    void setNowPlaying(QVariantMap const& value) { if (m_nowPlaying != value) { m_nowPlaying = value; emit mediaChanged(); } }
    Q_INVOKABLE void dismissMenus() { emit dismissMenusRequested(); }
    Q_INVOKABLE void mediaAction(QString const& action) { emit mediaActionRequested(action); }
    explicit ShellBackend(QString binary, QString session, bool privateMode, QObject* parent = nullptr);
    ~ShellBackend() override;
    QPoint pointerPosition() const { return m_pointerPosition; }
    void setPointerPosition(QPoint position) { if (m_pointerPosition != position) { m_pointerPosition = position; emit pointerPositionChanged(); } }
    bool panelBackdropReady() const { return m_panelBackdropReady; }
    qulonglong panelBackdropVersion() const { return m_panelBackdropVersion; }
    Q_INVOKABLE void requestPanelBackdrop() { m_panelBackdropReady = false; emit panelBackdropChanged(); emit panelBackdropRequested(); }
    void panelBackdropCaptured() { ++m_panelBackdropVersion; m_panelBackdropReady = true; emit panelBackdropChanged(); }
    QString powerStatus() const { return m_powerStatus; }
    void setPowerStatus(QString const& value) { if (m_powerStatus != value) { m_powerStatus = value; emit powerStatusChanged(); } }
    bool preview() const { return m_preview; }
    void setPreview(bool value) { m_preview = value; m_discardSessionOnExit = value; emit previewChanged(); }
    bool chromeMenusOpen() const { return m_chromeMenuCount > 0; }
    Q_INVOKABLE void trackChromeMenu(bool opened) {
        m_chromeMenuCount = qMax(0, m_chromeMenuCount + (opened ? 1 : -1));
        emit chromeMenusChanged();
    }
    QVariantList shortcutCatalog() const { return m_shortcutCatalog; }
    bool shortcutRecording() const { return m_shortcutRecording; }
    QString buildInfo() const;
    QVariantMap state() const { return m_state; }
    QVariantList downloads() const { return m_downloads; }
    bool canUndoBookmark() const { return m_canUndoBookmark; }
    void setDownloads(QVariantList const& value) { if (m_downloads != value) { m_downloads = value; emit downloadsChanged(); } }
    Q_INVOKABLE void downloadCommand(QString const& action, QString const& id = {}) { emit downloadRequested(action, id); }
    QVariantMap icons() const { return m_icons; }
    void iconUpdated(qulonglong id, bool present);
    QVariantList suggestions() const { return m_suggestions; }
    QString suggestionsQuery() const { return m_suggestionsQuery; }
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
    QVariantMap engineState() const { return m_engineState; }
    void setEngineState(QVariantMap const& value) { m_engineState = value; emit engineStateChanged(); }
    Q_INVOKABLE void engineSettings(QVariantMap const& request) { emit engineRequest(request); }
    bool privateMode() const { return m_private; }
    Q_INVOKABLE void viewport(int x, int y, int width, int height, bool visible, int radius = 10);
    void replayViewport();
    Q_INVOKABLE void command(QVariantMap const& command);
    Q_INVOKABLE void dismissError();
    Q_INVOKABLE void moveWindow() { emit moveWindowRequested(); }
    Q_INVOKABLE void resizeWindow(int edges) { emit resizeWindowRequested(edges); }
    void fail(QString const& message);
signals:
    void dismissMenusRequested();
    void mediaChanged();
    void mediaActionRequested(QString action);
    void pointerPositionChanged();
    void panelBackdropChanged();
    void panelBackdropRequested();
    void powerStatusChanged();
    void previewChanged();
    void chromeMenusChanged();
    void downloadsChanged();
    void downloadRequested(QString const& action, QString const& id);
    void shortcutRecordingChanged();
    void engineStateChanged();
    void engineRequest(QVariantMap const& request);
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
    void nativeTabRejected(QString const& token);

private:
    QVariantMap m_presentation;
    QVariantMap m_tabAudio;
    QVariantMap m_nowPlaying;
    QVariantList m_lastViewport;
    int m_chromeMenuCount { 0 };
    QVariantList m_shortcutCatalog;
    bool m_shortcutRecording { false };
    QProcess m_worker;
    QByteArray m_buffer;
    QVariantMap m_state;
    QVariantList m_downloads;
    bool m_canUndoBookmark { false };
    QVariantMap m_engineState;
    QVariantMap m_icons;
    qulonglong m_iconRevision { 0 };
    QVariantList m_suggestions;
    QString m_latestQuery;
    QString m_suggestionsQuery;
    QString m_error;
    bool m_ready { false };
    bool m_nativeContent { false };
    bool m_canGoBack { false };
    bool m_canGoForward { false };
    QPoint m_pointerPosition { -100, -100 };
    bool m_panelBackdropReady { false };
    qulonglong m_panelBackdropVersion { 0 };
    QString m_powerStatus { "unknown" };
    QString m_sessionPath;
    bool m_preview { false };
    bool m_discardSessionOnExit { false };
    bool m_private { false };
};
