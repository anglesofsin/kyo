// SPDX-License-Identifier: BSD-2-Clause
#pragma once
#include <QWidget>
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
    static void applyViewportMask(QWidget*, int radius);
    static void isolateNativeContent(QWidget*);
    void setTabIcon(qulonglong id, QIcon const&);

protected:
    void resizeEvent(QResizeEvent*) override;

private:
    ShellBackend* m_backend;
    QQuickWidget* m_quick;
    ShellIconProvider* m_icons;
    QWidget* m_content { nullptr };
    QLabel* m_failure { nullptr };
};
