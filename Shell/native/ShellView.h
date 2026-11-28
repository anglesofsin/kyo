// SPDX-License-Identifier: BSD-2-Clause
#pragma once
#include <QWidget>
#include <QImage>
class QQuickWidget;
class QLabel;
class ShellBackend;
class ShellIconProvider;
class QIcon;
class ShellView final : public QWidget {
    Q_OBJECT
public:
    ShellView(QString const& coreBinary, QString const& session, bool privateMode, QWidget* parent = nullptr);
    ~ShellView() override;
    ShellBackend& backend() { return *m_backend; }
    QQuickWidget& quick() { return *m_quick; }
    void setContent(QWidget*);
    void composeBackdropPage(qulonglong token, QImage const&, QRect const&);
    void completeBackdrop(qulonglong token);
    void coverNavigation(qulonglong id);
    void revealNavigation(qulonglong id);
signals:
    void nativeBackdropRequested(qulonglong token);
public:
    static void applyViewportMask(QWidget*, int radius);
    static void isolateNativeContent(QWidget*);
    void setTabIcon(qulonglong id, QIcon const&);

protected:
    void resizeEvent(QResizeEvent*) override;
    bool eventFilter(QObject*, QEvent*) override;

private:
    ShellBackend* m_backend;
    QQuickWidget* m_quick;
    ShellIconProvider* m_icons;
    ShellIconProvider* m_backdropProvider;
    QImage m_backdrop;
    QImage m_lastBackdrop;
    QLabel* m_navigationCover { nullptr };
    qulonglong m_navigationId { 0 };
    qulonglong m_backdropToken { 0 };
    bool m_backdropPending { false };
    QWidget* m_content { nullptr };
    QLabel* m_failure { nullptr };
};
