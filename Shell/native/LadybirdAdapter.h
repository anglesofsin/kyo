// SPDX-License-Identifier: BSD-2-Clause
#pragma once
#include <QHash>
#include <QElapsedTimer>
#include <QObject>
#include <QPointer>
#include <QQueue>
#include <QTimer>
#include <QVariantMap>
#include <QWidget>
class ShellView;
class QSplitter;
namespace Ladybird {

class BrowserWindow;
class Tab;
// Owns integration only; browser policy and interface state remain in Rust.
class KyoAdapter final : public QObject {
    Q_OBJECT
public:
    explicit KyoAdapter(BrowserWindow&);
    ~KyoAdapter() override;
    void tabAdded(Tab&);
    void tabRemoved(Tab&);
    void tabDetached(Tab&);
    bool canAdoptNativeTab() const;
    bool keepsSiteAwake(Tab const&) const;
    static void previewLink(qulonglong viewId, QString const& url);
    void tabReplaced(Tab&, Tab&);
    void tabSelected(Tab&);
    void metadataChanged(Tab&, bool immediate = false);
    void showCommandBar();
    void focusAddress();

protected:
    bool eventFilter(QObject*, QEvent*) override;

private:
    void initialize();
    void processCloseQueue();
    void updateEnergyPolicy();
    void openPreview(QString const& url);
    void restoreCachedIcons(QVariantList const&, qsizetype offset = 0);
    void execute(QVariantMap const&);
    void attach(qulonglong, Tab&);
    bool restoreHistory(Tab&, QVariantMap const&);
    void flushMetadata();
    void activate(qulonglong);
    void restoreSplit();
    void split(QVariantList const&, bool vertical);
    Tab* tab(qulonglong) const;
    Tab* materialize(qulonglong);
    BrowserWindow& m_window;
    QPointer<BrowserWindow> m_previewSource;
    QPointer<BrowserWindow> m_previewWindow;
    ShellView* m_shell { nullptr };
    QHash<qulonglong, QPointer<Tab>> m_tabs;
    QHash<QString, QPointer<Tab>> m_pendingNativeTabs;
    QHash<qulonglong, QVariantMap> m_metadataUpdates;
    QTimer m_metadataTimer;
    QElapsedTimer m_powerSampleAge;
    QQueue<qulonglong> m_closeQueue;
    qulonglong m_closingId { 0 };
    struct SplitView {
        qulonglong id;
        QPointer<QWidget> view;
        QPointer<QWidget> parent;
    };
    QList<SplitView> m_splitViews;
    QSplitter* m_splitter { nullptr };
    QString m_pendingBackupImport;
    bool m_applying { false };
    bool m_initialized { false };
    bool m_viewportVisible { false };
};

}
