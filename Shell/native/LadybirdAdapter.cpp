#include "EngineSettingsBridge.h"
#include <QKeySequence>
#include <QMessageBox>
// SPDX-License-Identifier: BSD-2-Clause
#include "LadybirdAdapter.h"
#include "ShellBackend.h"
#include "ShellView.h"
#include "VaultBridge.h"
#include <AK/String.h>
#include <AK/Time.h>
#include <AK/JsonValue.h>
#include <LibURL/Parser.h>
#include <LibGfx/Bitmap.h>
#include <LibURL/InternalURLs.h>
#include <LibWebView/HistoryStore.h>
#include <LibWebView/Profile.h>
#include <LibWebView/Settings.h>
#include <QAction>
#include <QApplication>
#include <QBuffer>
#include <QClipboard>
#include <QCursor>
#include <QMouseEvent>
#include <QWindow>
#include <QCheckBox>
#include <QUrl>
#include <QDir>
#include <QFile>
#include <QFileDialog>
#include <QFileInfo>
#include <QJsonArray>
#include <QJsonDocument>
#include <QJsonObject>
#include <QIcon>
#include <QImageReader>
#include <QKeyEvent>
#include <QLayout>
#include <QQuickItem>
#include <QQuickWidget>
#include <QWindow>
#include <QPixmap>
#include <QSaveFile>
#include <QSplitter>
#include <QStackedWidget>
#include <QStandardPaths>
#include <QTimer>
#include <QUuid>
#include <UI/Qt/Application.h>
#include <UI/Qt/BrowserWindow.h>
#include <UI/Qt/HubConnection.h>
#include <UI/Qt/Tab.h>
#include <UI/Qt/TabBar.h>
#include <UI/Qt/WebContentView.h>
#include <utility>
#include <memory>

namespace Ladybird {

static URL::URL parsedURL(QString const& text)
{
    auto bytes = text.toUtf8();
    return URL::Parser::basic_parse(StringView(bytes.constData(), static_cast<size_t>(bytes.size()))).value_or(URL::URL {});
}
KyoAdapter::KyoAdapter(BrowserWindow& window)
    : QObject(&window)
    , m_window(window)
{
    m_metadataTimer.setSingleShot(true);
    m_metadataTimer.setInterval(80);
    connect(&m_metadataTimer, &QTimer::timeout, this, &KyoAdapter::flushMetadata);
    bool privateMode = window.is_private() == WebView::IsPrivate::Yes;
    auto const& profilePath = Application::the().profile_data_directory();
    auto directory = QString::fromUtf8(profilePath.characters(), static_cast<qsizetype>(profilePath.length())) + "/Shell";
    if (!privateMode && !QFileInfo::exists(directory)) {
        QDir().mkpath(directory);
        QFile::setPermissions(directory, QFileDevice::ReadOwner | QFileDevice::WriteOwner | QFileDevice::ExeOwner);
    }
    // Private windows neither claim the primary session file nor create directories.
    static bool primaryAssigned = false;
    auto name = primaryAssigned ? "window-" + QUuid::createUuid().toString(QUuid::WithoutBraces) : QString("session");
    if (!privateMode)
        primaryAssigned = true;
    auto binary = qEnvironmentVariable("KYO_CORE_BINARY", KYO_CORE_BINARY);
    if (!QFileInfo::exists(binary)) {
        auto installed = QCoreApplication::applicationDirPath() + "/kyo-core";
        if (!QFileInfo::exists(installed))
            installed = QCoreApplication::applicationDirPath() + "/../libexec/kyo-core";
        if (QFileInfo::exists(installed))
            binary = installed;
    }
    m_shell = new ShellView(binary, privateMode ? QString() : directory + "/" + name + ".json", privateMode, &window);
    connect(&m_shell->backend(), &ShellBackend::effect, this, &KyoAdapter::execute);
    auto* edgePointerTimer = new QTimer(this);
    edgePointerTimer->setInterval(50);
    connect(edgePointerTimer, &QTimer::timeout, this, [this] {
        if (!m_window.isVisible() || m_window.isMinimized()) return;
        auto preferences = m_shell->backend().state().value("preferences").toMap();
        if (preferences.value("sidebar_visible", true).toBool() && !m_shell->backend().preview()) return;
        m_shell->backend().setPointerPosition(m_shell->mapFromGlobal(QCursor::pos()));
    });
    edgePointerTimer->start();
    connect(&m_shell->backend(), &ShellBackend::mediaActionRequested, this, [](QString const& action) {
        auto* hub = HubConnection::the_if_connected();
        if (!hub || !hub->media_state().has_value()) return;
        using Action = Web::Bindings::MediaSessionAction;
        Optional<Action> command;
        if (action == "play") command = Action::Play;
        else if (action == "pause") command = Action::Pause;
        else if (action == "next") command = Action::Nexttrack;
        else if (action == "previous") command = Action::Previoustrack;
        if (command.has_value() && hub->media_state()->supported_actions.contains_slow(*command))
            hub->async_media_session_action(*command, {}, {}, {});
    });
    auto* mediaTimer = new QTimer(this);
    mediaTimer->setInterval(400);
    connect(mediaTimer, &QTimer::timeout, this, [this] {
        auto* hub = HubConnection::the_if_connected();
        QVariantMap media;
        if (hub && hub->media_state().has_value() && m_window.is_private() == WebView::IsPrivate::No) {
            auto const& state = *hub->media_state();
            auto convert = [](String const& value) { return QString::fromUtf8(value.bytes_as_string_view().characters_without_null_termination(), static_cast<qsizetype>(value.bytes_as_string_view().length())); };
            using Action = Web::Bindings::MediaSessionAction;
            media = {{"title", convert(state.title)}, {"artist", convert(state.artist)},
                {"playing", state.playback_state == Web::Bindings::MediaSessionPlaybackState::Playing},
                {"canPlay", state.supported_actions.contains_slow(Action::Play)}, {"canPause", state.supported_actions.contains_slow(Action::Pause)},
                {"canNext", state.supported_actions.contains_slow(Action::Nexttrack)}, {"canPrevious", state.supported_actions.contains_slow(Action::Previoustrack)}};
        }
        m_shell->backend().setNowPlaying(media);
    });
    mediaTimer->start();
    connect(m_shell, &ShellView::nativeBackdropRequested, this, [this](qulonglong token) {
        QList<QPointer<Tab>> pages;
        if (m_splitViews.isEmpty()) {
            if (auto* current = m_window.current_tab(); current && current->is_loaded()) pages.append(current);
        } else {
            for (auto const& entry : m_splitViews)
                if (auto* current = tab(entry.id); current && current->is_loaded()) pages.append(current);
        }
        if (pages.isEmpty()) { m_shell->completeBackdrop(token); return; }
        auto remaining = std::make_shared<int>(pages.size());
        for (auto page : pages) {
            auto& view = page->view();
            auto geometry = QRect(view.mapTo(m_shell, QPoint(0, 0)), view.size());
            view.take_frame_snapshot([shell = QPointer<ShellView>(m_shell), page, geometry, token, remaining](Optional<Gfx::ShareableBitmap> bitmap) {
                if (!shell) return;
                if (page && bitmap.has_value() && bitmap->is_valid()) {
                    auto* pixels = bitmap->bitmap();
                    QImage image(pixels->scanline_u8(0), pixels->width(), pixels->height(), pixels->pitch(), QImage::Format_RGB32);
                    shell->composeBackdropPage(token, image, geometry);
                }
                if (--*remaining == 0) shell->completeBackdrop(token);
            });
        }
    });
    auto updateNavigation = [this] {
        auto& app = Application::the();
        m_shell->backend().navigationUpdated(app.navigate_back_action()->isEnabled(), app.navigate_forward_action()->isEnabled());
    };
    connect(Application::the().navigate_back_action(), &QAction::changed, this, updateNavigation);
    connect(Application::the().navigate_forward_action(), &QAction::changed, this, updateNavigation);
    updateNavigation();
    connect(&m_shell->backend(), &ShellBackend::stateChanged, this, [this] {
        auto state = m_shell->backend().state();
        auto active = state.value("active_tab").toULongLong();
        for (auto const& item : state.value("spaces").toList()) {
            auto space = item.toMap();
            if (space.value("id") != state.value("active_space"))
                continue;
            auto mode = space.value("look").toMap().value("mode").toString();
            auto appearance = Application::settings().appearance();
            auto desired = mode == "dark" ? WebView::ThemePreference::Dark : mode == "light" ? WebView::ThemePreference::Light
                                                                                             : WebView::ThemePreference::System;
            if (appearance.interface_theme != desired) {
                appearance.interface_theme = desired;
                Application::settings().set_appearance(appearance);
            }
            break;
        }
        auto splitIds = state.value("split").toList();
        for (auto it = m_tabs.begin(); it != m_tabs.end(); ++it) {
            if (auto* t = it.value().data(); t && t->is_loaded()) {
                bool visible = it.key() == active || splitIds.contains(QVariant::fromValue(it.key()));
                t->view().set_system_visibility_state(visible ? Web::HTML::VisibilityState::Visible : Web::HTML::VisibilityState::Hidden);
            }
        }
    });
    connect(&m_shell->backend(), &ShellBackend::readyChanged, this, [this] { if(m_shell->backend().ready())initialize(); });
    connectEngineSettings(m_shell->backend(), m_window);
    connectDownloads(m_shell->backend(), m_window);
    auto* powerTimer = new QTimer(this);
    powerTimer->setInterval(30000);
    connect(powerTimer, &QTimer::timeout, this, &KyoAdapter::updateEnergyPolicy);
    connect(&m_shell->backend(), &ShellBackend::stateChanged, this, &KyoAdapter::updateEnergyPolicy);
    powerTimer->start();
    if (auto* vault = m_shell->findChild<VaultBridge*>()) {
        connect(vault, &VaultBridge::fillReady, this, [this](QVariantMap const& value) {
            auto active = m_shell->backend().state().value("active_tab").toULongLong();
            auto* current = tab(active);
            if (!current) return;
            auto data = QJsonDocument(QJsonObject::fromVariantMap(value)).toJson(QJsonDocument::Compact);
            auto parsed = JsonValue::from_string(StringView(data.constData(), data.size()));
            if (parsed.is_error()) return;
            HubConnection::the().async_view_fill_form(current->view().view_id(), parsed.release_value());
            data.fill('\0');
        });
    }

    connect(&m_shell->backend(), &ShellBackend::nativeTabRejected, this, [this](QString const& token) {
        auto page = m_pendingNativeTabs.take(token);
        if (page && !page->has_pending_close())
            page->request_close();
    });
    auto* old = window.takeCentralWidget();
    window.setCentralWidget(m_shell);
    old->setParent(&window);
    old->hide();
    auto* stack = m_window.m_tabs_container->m_stacked_widget;
    stack->setProperty("kyoContent", true);
    m_shell->setContent(stack);
    m_splitter = new QSplitter(m_shell);
    ShellView::isolateNativeContent(m_splitter);
    m_splitter->setChildrenCollapsible(false);
    m_splitter->setHandleWidth(6);
    m_splitter->setStyleSheet("QSplitter::handle { background: transparent; } QSplitter::handle:hover { background: rgba(128, 128, 128, 40); }");
    m_splitter->hide();
    auto* splitResizeTimer = new QTimer(this);
    splitResizeTimer->setSingleShot(true);
    splitResizeTimer->setInterval(140);
    connect(m_splitter, &QSplitter::splitterMoved, this, [this, splitResizeTimer] {
        if (!m_applying && m_splitViews.size() >= 2) {
            QVariantList ids;
            for (auto const& entry : m_splitViews)
                ids.append(QVariant::fromValue(entry.id));
            splitResizeTimer->setProperty("paneIds", ids);
            splitResizeTimer->start();
        }
    });
    connect(splitResizeTimer, &QTimer::timeout, this, [this, splitResizeTimer] {
        if (m_applying || m_splitViews.size() < 2)
            return;
        QVariantList ids, sizes;
        for (auto const& entry : m_splitViews)
            ids.append(QVariant::fromValue(entry.id));
        if (ids != splitResizeTimer->property("paneIds").toList())
            return;
        for (auto size : m_splitter->sizes())
            sizes.append(qMax(1, size));
        m_shell->backend().command({ { "type", "set_split_sizes" }, { "ids", ids }, { "sizes", sizes } });
    });
    connect(&m_shell->backend(), &ShellBackend::viewportChanged, this, [this](int x, int y, int width, int height, bool visible, int radius) {
        if (visible && !m_viewportVisible) {
            if (auto* t = m_window.current_tab(); t && t->is_loaded())
                t->view().setFocus(Qt::OtherFocusReason);
        }
        m_viewportVisible = visible;
        if (m_splitViews.isEmpty())
            return;
        m_window.m_tabs_container->m_stacked_widget->hide();
        m_splitter->setGeometry(x, y, width, height);
        ShellView::applyViewportMask(m_splitter, radius);
        m_splitter->setVisible(visible);
        if (visible)
            m_splitter->raise();
    });
    window.setWindowFlag(Qt::FramelessWindowHint, true);
    qApp->installEventFilter(this);
}
KyoAdapter::~KyoAdapter()
{
    qApp->removeEventFilter(this);
    restoreSplit();
}
bool KyoAdapter::eventFilter(QObject* object, QEvent* event)
{
    if (m_initialized && m_window.isActiveWindow() && event->type() == QEvent::MouseButtonPress) {
        auto* mouse = static_cast<QMouseEvent*>(event);
        auto point = m_shell->mapFromGlobal(mouse->globalPosition().toPoint());
        QVariant dismissed;
        if (auto* root = m_shell->quick().rootObject())
            QMetaObject::invokeMethod(root, "dismissSidebarOutside", Q_RETURN_ARG(QVariant, dismissed), Q_ARG(QVariant, QVariant(point.x())), Q_ARG(QVariant, QVariant(point.y())));
        auto* popupWindow = qobject_cast<QWindow*>(object);
        if (dismissed.toBool() && popupWindow && popupWindow->type() == Qt::Popup) {
            // Native popup grabs can deliver an outside press to the popup rather
            // than the embedded page. Preserve that first click when dismissing it.
            if (auto* target = m_shell->childAt(point)) {
                auto local = target->mapFromGlobal(mouse->globalPosition().toPoint());
                QMouseEvent forwarded(mouse->type(), QPointF(local), mouse->globalPosition(), mouse->button(), mouse->buttons(), mouse->modifiers(), mouse->pointingDevice());
                QCoreApplication::sendEvent(target, &forwarded);
                return true;
            }
        }
        return QObject::eventFilter(object, event);
    }
    if (!m_initialized || !m_window.isActiveWindow() || (event->type() != QEvent::ShortcutOverride && event->type() != QEvent::KeyPress))
        return QObject::eventFilter(object, event);
    auto* key = static_cast<QKeyEvent*>(event);
    auto modifiers = key->modifiers() & (Qt::ControlModifier | Qt::ShiftModifier | Qt::AltModifier | Qt::MetaModifier);
    if (m_shell->backend().shortcutRecording())
        return QObject::eventFilter(object, event);
    if (key->modifiers().testFlag(Qt::GroupSwitchModifier))
        return QObject::eventFilter(object, event);
    QString combination = QKeySequence(key->key() | modifiers.toInt()).toString(QKeySequence::PortableText);
    QString action;
    for (auto const& item : m_shell->backend().shortcutCatalog()) {
        auto record = item.toMap();
        if (record.value("bindings").toStringList().contains(combination)) {
            action = record.value("id").toString();
            break;
        }
    }
    if (action.isEmpty()) {
        for (auto const& item : m_shell->backend().shortcutCatalog()) {
            if (item.toMap().value("defaults").toStringList().contains(combination)) {
                event->accept();
                return true;
            }
        }
        return QObject::eventFilter(object, event);
    }
    // Suppress held browser shortcuts before opening any priority prompt.
    if (event->type() == QEvent::KeyPress && key->isAutoRepeat()) {
        event->accept();
        return true;
    }
    if (auto* root = m_shell->quick().rootObject(); root && root->property("panel").toString() == "appearance" && (action == "back" || action == "forward")) {
        if (event->type() == QEvent::KeyPress) QMetaObject::invokeMethod(root, "activateShortcut", Q_ARG(QVariant, QVariant(action)));
        event->accept();
        return true;
    }
    auto priority = m_shell->backend().state().value("preferences").toMap().value("shortcut_priority").toMap().value(action, "browser").toString();
    auto* currentPage = tab(m_shell->backend().state().value("active_tab").toULongLong());
    auto* focus = QApplication::focusWidget();
    bool pageFocused = currentPage && focus && (focus == &currentPage->view() || currentPage->view().isAncestorOf(focus));
    QString siteRule;
    if (pageFocused) {
        for (auto const& item : m_shell->backend().state().value("tabs").toList()) {
            auto record = item.toMap();
            if (record.value("id") == m_shell->backend().state().value("active_tab")) {
                auto url = QUrl(record.value("url").toString());
                if (url.scheme() == "http" || url.scheme() == "https") siteRule = url.adjusted(QUrl::RemovePath | QUrl::RemoveQuery | QUrl::RemoveFragment | QUrl::RemoveUserInfo).toString() + "|" + action;
            }
        }
        auto saved = m_shell->backend().state().value("preferences").toMap().value("site_shortcut_priority").toMap();
        if (!siteRule.isEmpty() && priority == "ask" && saved.contains(siteRule)) priority = saved.value(siteRule).toString();
    }
    if (pageFocused && priority != "browser") {
        if (event->type() == QEvent::ShortcutOverride) { event->accept(); return true; }
        if (priority == "ask") {
            QMessageBox question(QMessageBox::Question, tr("Keyboard shortcut"), tr("Use this shortcut in the browser? Choose No to send it to the current page."), QMessageBox::Yes | QMessageBox::No | QMessageBox::Cancel, &m_window);
            auto* remember = new QCheckBox(tr("Remember for this site"), &question);
            remember->setEnabled(!siteRule.isEmpty());
            question.setCheckBox(remember);
            auto answer = question.exec();
            if (answer == QMessageBox::Cancel) return true;
            if (remember->isChecked() && !siteRule.isEmpty()) {
                auto prefs = m_shell->backend().state().value("preferences").toMap();
                auto rules = prefs.value("site_shortcut_priority").toMap();
                rules.insert(siteRule, answer == QMessageBox::Yes ? "browser" : "site");
                prefs.insert("site_shortcut_priority", rules);
                m_shell->backend().command({{"type", "preferences"}, {"preferences", prefs}});
            }
            if (answer == QMessageBox::No) return QObject::eventFilter(object, event);
        } else return QObject::eventFilter(object, event);
    }
    if (action == "tab_switcher_forward" || action == "tab_switcher_backward") {
        if (event->type() == QEvent::KeyPress) {
            m_shell->quick().setFocus(Qt::ShortcutFocusReason);
            if (auto* root=m_shell->quick().rootObject()) QMetaObject::invokeMethod(root,"openTabSwitcher",Q_ARG(QVariant,QVariant(action == "tab_switcher_backward")));
        }
        event->accept(); return true;
    }
    if (action == "next_tab" || action == "previous_tab" || (action.startsWith("tab_") && action.size() == 5) || QStringList{"duplicate","pin","mute","close_others","close_right","unsplit"}.contains(action)) {
        if (event->type() == QEvent::KeyPress) m_shell->backend().command({{"type","activate_shortcut"},{"action",action}});
        event->accept(); return true;
    }
    bool control = true;
    bool shifted = false;
    int code = 0;
    if (action == "address") code = Qt::Key_L;
    else if (action == "command") code = Qt::Key_K;
    else if (action == "new_tab") code = Qt::Key_T;
    else if (action == "close_tab") code = Qt::Key_W;
    else if (action == "bookmark") code = Qt::Key_D;
    else if (action == "settings") code = Qt::Key_Comma;
    else if (action == "history") code = Qt::Key_H;
    else if (action == "bookmarks") { control = false; shifted = true; code = Qt::Key_O; }
    else if (action == "reopen") { control = false; shifted = true; code = Qt::Key_T; }
    else if (action == "copy_url") { control = false; shifted = true; code = Qt::Key_C; }
    else if (action == "tab_layout") { control = false; shifted = true; code = Qt::Key_S; }
    else if (event->type() == QEvent::KeyPress) {
        if (action == "sidebar") m_shell->backend().command({ { "type", "toggle_sidebar" } });
        else m_shell->backend().command({ { "type", "native" }, { "action", action } });
        event->accept();
        return true;
    }
    event->accept();
    if (event->type() == QEvent::ShortcutOverride)
        return true;
    auto& core = m_shell->backend();
    auto id = core.state().value("active_tab");
    if (control && (code == Qt::Key_L || code == Qt::Key_K)) {
        if (code == Qt::Key_K) {
            if (auto* root = m_shell->quick().rootObject()) QMetaObject::invokeMethod(root, "openCommandPalette");
        } else showCommandBar();
    } else if (control && code == Qt::Key_T) {
        if (auto* root = m_shell->quick().rootObject())
            QMetaObject::invokeMethod(root, "openNewTabCommand");
    }
    else if (control && code == Qt::Key_W)
        core.command({ { "type", "request_close" }, { "id", id } });
    else if (control && code == Qt::Key_D)
        core.command({ { "type", "bookmark" } });
    else if (control && code == Qt::Key_Comma) {
        m_shell->quick().setFocus(Qt::ShortcutFocusReason);
        if (auto* root = m_shell->quick().rootObject())
            root->setProperty("panel", "appearance");
    } else if ((control && code == Qt::Key_H) || (shifted && code == Qt::Key_O)) {
        m_shell->quick().setFocus(Qt::ShortcutFocusReason);
        if (auto* root = m_shell->quick().rootObject())
            root->setProperty("panel", code == Qt::Key_H ? "history" : "bookmarks");
    } else if ((control && (code == Qt::Key_J || code == Qt::Key_F)) || (shifted && code == Qt::Key_N)) {
        core.command({ { "type", "native" }, { "action", code == Qt::Key_J ? "downloads" : code == Qt::Key_F ? "find" : "private_window" } });
    } else if (shifted && code == Qt::Key_T)
        core.command({ { "type", "reopen" } });
    else if (shifted && code == Qt::Key_C)
        core.command({ { "type", "native" }, { "action", "copy_url" } });
    else if (shifted && code == Qt::Key_S) {
        auto preferences = core.state().value("preferences").toMap();
        preferences["tab_layout"] = preferences.value("tab_layout").toString() == QStringLiteral("horizontal") ? "vertical" : "horizontal";
        core.command({ { "type", "preferences" }, { "preferences", preferences } });
    }
    return true;
}
Tab* KyoAdapter::tab(qulonglong id) const { return m_tabs.value(id).data(); }
void KyoAdapter::previewLink(qulonglong viewId, QString const& url)
{
    for (auto* widget : QApplication::topLevelWidgets()) {
        auto* window = qobject_cast<BrowserWindow*>(widget);
        if (!window || !window->m_kyo_adapter)
            continue;
        for (int index = 0; index < window->m_tabs_container->count(); ++index) {
            auto* page = window->m_tabs_container->tab(index);
            if (page->is_loaded() && page->view().view_id() == viewId) {
                window->m_kyo_adapter->m_shell->backend().command({ { "type", "peek" }, { "input", url } });
                return;
            }
        }
    }
}
void KyoAdapter::openPreview(QString const& url)
{
    if (m_previewWindow) {
        if (auto* page = m_previewWindow->current_tab())
            page->navigate(parsedURL(url));
        m_previewWindow->show();
        m_previewWindow->raise();
        m_previewWindow->activateWindow();
        return;
    }
    WindowConfiguration configuration {
        .x = Web::DevicePixels { m_window.geometry().center().x() - 360 },
        .y = Web::DevicePixels { m_window.geometry().center().y() - 280 },
        .width = Web::DevicePixels { 720 },
        .height = Web::DevicePixels { 560 },
        .maximized = false,
    };
    auto& window = Application::the().new_window({ parsedURL(url) }, configuration, BrowserWindow::IsPopupWindow::No, m_window.is_private(), {}, ShowWindow::No);
    m_previewWindow = &window;
    auto* adapter = window.m_kyo_adapter;
    if (!adapter) { window.close(); return; }
    adapter->m_previewSource = &m_window;
    adapter->m_shell->backend().setPreview(true);
    window.setWindowFlag(Qt::Tool, true);
    if (window.windowHandle())
        window.windowHandle()->setTransientParent(m_window.windowHandle());
    connect(&m_window, &QObject::destroyed, &window, &QWidget::close);
    QVariantMap look;
    auto sourceState = m_shell->backend().state();
    for (auto const& record : sourceState.value("spaces").toList()) {
        auto space = record.toMap();
        if (space.value("id") == sourceState.value("active_space")) { look = space.value("look").toMap(); break; }
    }
    auto configure = [adapter, look] {
        auto preferences = adapter->m_shell->backend().state().value("preferences").toMap();
        preferences.insert("sidebar_visible", false);
        adapter->m_shell->backend().command({ { "type", "preferences" }, { "preferences", preferences } });
        if (!look.isEmpty())
            adapter->m_shell->backend().command({ { "type", "appearance" }, { "look", look } });
    };
    if (adapter->m_shell->backend().ready()) configure();
    else connect(&adapter->m_shell->backend(), &ShellBackend::readyChanged, adapter, configure, Qt::SingleShotConnection);
    connect(&adapter->m_shell->backend(), &ShellBackend::stateChanged, adapter, [adapter] {
        auto state = adapter->m_shell->backend().state();
        QString activeUrl;
        for (auto const& record : state.value("tabs").toList()) {
            auto tab = record.toMap();
            if (tab.value("id") == state.value("active_tab")) { activeUrl = tab.value("url").toString(); break; }
        }
        if (!adapter->m_window.isVisible() && (activeUrl.startsWith("https://") || activeUrl.startsWith("http://")) && !state.value("preferences").toMap().value("sidebar_visible").toBool()) {
            adapter->m_window.show();
            adapter->m_window.raise();
        }
    });
    connect(&adapter->m_shell->backend(), &ShellBackend::errorChanged, adapter, [adapter] {
        if (!adapter->m_window.isVisible()) adapter->m_window.show();
    });
}
bool KyoAdapter::keepsSiteAwake(Tab const& page) const
{
    auto bytes = page.url().serialize().to_byte_string();
    auto url = QUrl(QString::fromUtf8(bytes.characters(), static_cast<qsizetype>(bytes.length())));
    auto host = QString::fromLatin1(QUrl::toAce(url.host())).toLower();
    while (host.endsWith('.')) host.chop(1);
    return m_shell->backend().state().value("preferences").toMap().value("awake_hosts").toStringList().contains(host);
}
bool KyoAdapter::canAdoptNativeTab() const
{
    return m_shell->backend().state().value("tabs").toList().size() + m_pendingNativeTabs.size() < 4096;
}
bool KyoAdapter::restoreHistory(Tab& page, QVariantMap const& record)
{
    if (m_window.is_private() == WebView::IsPrivate::Yes || !page.is_loaded())
        return false;
    bool valid = false;
    auto historyId = record.value("session_history").toString().toLongLong(&valid);
    if (!valid || historyId <= 0)
        return false;
    auto history = m_window.session().load_tab_history(historyId);
    if (!history.has_value() || history->used_steps.is_empty() || history->current_used_step_index >= history->used_steps.size())
        return false;
    auto step = history->used_steps[history->current_used_step_index];
    auto entry = history->entries.last_matching([&](auto const& entry) { return entry.step <= step; });
    // A late engine/session write must not restore an unrelated page over the
    // newer shell URL. Fall back to loading that URL when snapshots differ.
    if (!entry.has_value() || WebView::display_url_for_session_history_entry(*entry) != parsedURL(record.value("url").toString()))
        return false;
    return !page.view().restore_session_history_from_snapshot(history.release_value()).is_error();
}
Tab* KyoAdapter::materialize(qulonglong id)
{
    if (auto* existing = tab(id))
        return existing;
    auto records = m_shell->backend().state().value("tabs").toList();
    for (auto const& record : records) {
        auto info = record.toMap();
        if (info.value("id").toULongLong() != id)
            continue;
        auto applying = m_applying;
        m_applying = true;
        auto& t = m_window.create_new_tab(Web::HTML::ActivateTab::No, BrowserWindow::TabLocation::end());
        if (!restoreHistory(t, info))
            t.navigate(parsedURL(info.value("url").toString()));
        attach(id, t);
        if (info.value("pinned").toBool())
            m_window.pin_tab(t);
        if (info.value("muted").toBool())
            t.view().toggle_page_mute_state();
        m_applying = applying;
        return &t;
    }
    return nullptr;
}
void KyoAdapter::updateEnergyPolicy()
{
    if (!m_shell->backend().ready())
        return;
    QString status = m_shell->backend().powerStatus();
    if (!m_powerSampleAge.isValid() || m_powerSampleAge.elapsed() >= 30000) {
        m_powerSampleAge.start();
        status = "unknown";
#ifdef Q_OS_LINUX
        bool battery = false, discharging = false, external = false;
        QDir supplies("/sys/class/power_supply");
        for (auto const& directory : supplies.entryList(QDir::Dirs | QDir::NoDotAndDotDot)) {
            auto read = [&](QString const& name) {
                QFile file(supplies.filePath(directory + "/" + name));
                return file.open(QIODevice::ReadOnly) ? QString::fromUtf8(file.read(128)).trimmed() : QString {};
            };
            if (read("type") == "Battery") {
                battery = true;
                discharging |= read("status") == "Discharging";
            } else {
                external |= read("online") == "1";
            }
        }
        if (external) status = "external";
        else if (battery && discharging) status = "battery";
#endif
        m_shell->backend().setPowerStatus(status);
    }
    auto preferences = m_shell->backend().state().value("preferences").toMap();
    auto policy = preferences.value("energy_saver").toString();
    bool saving = policy == "always" || (policy == "battery" && status == "battery");
    auto configured = preferences.value("sleep_minutes").toUInt();
    auto effective = saving && configured > 0 ? qMin(configured, 15u) : configured;
    auto settings = Application::settings().tab_settings();
    if (settings.discard_hidden_tabs_after_minutes != effective) {
        settings.discard_hidden_tabs_after_minutes = effective;
        Application::settings().set_tab_settings(settings);
    }
}
void KyoAdapter::processCloseQueue()
{
    if (m_closingId || m_closeQueue.isEmpty())
        return;
    auto id = m_closeQueue.dequeue();
    m_closingId = id;
    auto* page = tab(id);
    if (!page) {
        m_shell->backend().command({ { "type", "close_tab" }, { "id", QVariant::fromValue(id) } });
        m_closingId = 0;
        QTimer::singleShot(0, this, &KyoAdapter::processCloseQueue);
        return;
    }
    // Native removal or cancellation signals advance/clear the queue. There is
    // no retry timer that could escalate an unanswered beforeunload prompt.
    if (!page->has_pending_close())
        m_window.request_to_close_tab(m_window.tab_index(page));
}
void KyoAdapter::attach(qulonglong id, Tab& t)
{
    t.setProperty("kyoId", QVariant::fromValue(id));
    m_tabs.insert(id, &t);
    auto updateAudio = [this, id, &t] {
        m_shell->backend().setTabAudio(id, {{"playing", t.view().tab_indicator_visible(WebView::TabIndicator::PlayingAudio)}, {"muted", t.view().page_mute_state() == Web::HTML::MuteState::Muted}});
    };
    connect(&t, &Tab::audio_state_changed, this, [updateAudio](int) { updateAudio(); });
    connect(&t, &QObject::destroyed, this, [this, id] { m_shell->backend().removeTabAudio(id); });
    updateAudio();
    if (m_window.is_private() == WebView::IsPrivate::No && t.session_tab_id().has_value())
        m_shell->backend().command({ { "type", "engine_session" }, { "id", QVariant::fromValue(id) }, { "history", QString::number(*t.session_tab_id()) } });
    auto imported = t.property("kyoImportedState").toMap();
    if (!imported.isEmpty()) {
        t.setProperty("kyoImportedState", QVariant {});
        imported.insert("type", "engine_flags");
        imported.insert("id", QVariant::fromValue(id));
        m_shell->backend().command(imported);
    }
    if (!t.tab_icon().isNull() && t.url() != URL::about_newtab() && t.url() != URL::about_welcome())
        m_shell->setTabIcon(id, t.tab_icon());
    connect(&t, &Tab::favicon_changed, this, [this, &t, id] { if (tab(id) == &t) m_shell->setTabIcon(id, t.url() == URL::about_newtab() || t.url() == URL::about_welcome() ? QIcon {} : t.tab_icon()); });
    connect(&t, &Tab::engine_state_changed, this, [this] {
        auto* root=m_shell->quick().rootObject();
        if (!root || root->property("panel").toString() != "appearance") return;
        auto* settings=root->findChild<QObject*>("settingsPanel");
        if (settings && settings->property("category").toString() == "permissions") m_shell->backend().engineSettings({{"action","refresh"}});
    });
    connect(&t, &Tab::title_changed, this, [this, &t] { metadataChanged(t); });
    connect(&t, &Tab::close_cancelled, this, [this, id] {
        if (m_closingId != id)
            return;
        m_closingId = 0;
        m_closeQueue.clear();
    });
    connect(&t, &Tab::loaded, this, [this, &t, id] {
        if (m_initialized && tab(id) == &t) {
            m_shell->backend().command({ { "type", "engine_presence" }, { "id", QVariant::fromValue(id) }, { "sleeping", false } });
            metadataChanged(t, true);
        }
    });
    connect(&t, &Tab::loading_changed, this, [this, &t] { metadataChanged(t, true); });
    connect(&t, &QObject::destroyed, this, [this, id, pointer = &t] {if(!m_tabs.value(id)||m_tabs.value(id).data()==pointer){m_tabs.remove(id);m_shell->setTabIcon(id,{});} });
}
void KyoAdapter::initialize()
{
    if (m_initialized)
        return;
    m_applying = true;
    auto state = m_shell->backend().state();
    // Start with fresh engine tabs. The Rust session is authoritative for Kyo's shell.
    // Closing old bootstrap tabs goes through the native session store after replacements exist.
    QList<QPointer<Tab>> old;
    for (int i = 0; i < m_window.m_tabs_container->count(); ++i)
        old.append(m_window.m_tabs_container->tab(i));
    // Keep the initial native browsing context: WebDriver, external navigation
    // and permission requests may already hold its identity during startup.
    auto activeId=state.value("active_tab").toULongLong();
    if(!old.isEmpty() && old.first()) {
        auto initial=old.takeFirst();
        attach(activeId,*initial);
        for(auto const& record:state.value("tabs").toList()) {
            auto info=record.toMap();
            auto url=info.value("url").toString();
            if(info.value("id").toULongLong()==activeId && url!="about:newtab" && url!="about:blank") {
                if (!restoreHistory(*initial, info))
                    initial->navigate(parsedURL(url));
            }
        }
    } else {
        // Background records remain in Rust until selected or split.
        materialize(activeId);
    }
    QList<QPair<QPointer<Tab>, QString>> incoming;
    for (auto const& t : old) {
        if (!t)
            continue;
        auto bytes = t->url().serialize().to_byte_string();
        auto url = QString::fromUtf8(bytes.characters(), static_cast<qsizetype>(bytes.length()));
        auto defaultBytes = Application::settings().new_tab_page_url().serialize().to_byte_string();
        auto defaultUrl = QString::fromUtf8(defaultBytes.characters(), static_cast<qsizetype>(defaultBytes.length()));
        if (!url.isEmpty() && url != "about:blank" && url != "about:newtab" && url != "about:welcome" && url != defaultUrl) {
            // Preserve URLs opened from the command line, external links, and
            // bootstrap restore instead of silently replacing them with home.
            t->setProperty("kyoPending", true);
            incoming.append({ t, url });
        } else {
            m_window.close_tab_without_keeping_it(m_window.tab_index(t));
        }
    }
    m_initialized = true;
    activate(state.value("active_tab").toULongLong());
    if (state.value("split").toList().size() >= 2)
        split(state.value("split").toList(), state.value("split_vertical").toBool());
    m_applying = false;
    QTimer::singleShot(0, this, [this] { if (auto* page = m_window.current_tab()) metadataChanged(*page, true); });
    for (auto const& entry : incoming)
        if (entry.first)
            m_shell->backend().command({ { "type", "new_tab" }, { "input", entry.second } });
    if (m_window.is_private() == WebView::IsPrivate::No)
        QTimer::singleShot(0, this, [this, records = state.value("tabs").toList()] { restoreCachedIcons(records); });
}
void KyoAdapter::restoreCachedIcons(QVariantList const& records, qsizetype offset)
{
    // Restore the appearance of sleeping tabs without loading their pages or
    // making favicon requests. Private windows never consult persisted history.
    if (m_window.is_private() != WebView::IsPrivate::No)
        return;
    QHash<qulonglong, QString> currentUrls;
    for (auto const& record : m_shell->backend().state().value("tabs").toList()) {
        auto info = record.toMap();
        currentUrls.insert(info.value("id").toULongLong(), info.value("url").toString());
    }
    auto end = qMin(offset + 16, records.size());
    for (auto i = offset; i < end; ++i) {
        auto info = records[i].toMap();
        auto id = info.value("id").toULongLong();
        auto url = info.value("url").toString();
        if (m_tabs.contains(id) || currentUrls.value(id) != url || (!url.startsWith("https://") && !url.startsWith("http://")))
            continue;
        auto entry = Application::history_store().entry_for_url(parsedURL(url));
        if (!entry.has_value() || !entry->favicon_png.has_value())
            continue;
        auto const& png = *entry->favicon_png;
        if (png.is_empty() || png.size() > WebView::FaviconStore::MAXIMUM_FAVICON_BYTE_COUNT)
            continue;
        auto bytes = QByteArray::fromRawData(reinterpret_cast<char const*>(png.data()), static_cast<qsizetype>(png.size()));
        QBuffer buffer(&bytes);
        if (!buffer.open(QIODevice::ReadOnly))
            continue;
        QImageReader reader(&buffer, "png");
        auto size = reader.size();
        if (size.width() <= 0 || size.height() <= 0 || size.width() > 1024 || size.height() > 1024)
            continue;
        reader.setScaledSize(QSize(32, 32));
        auto image = reader.read();
        if (!image.isNull())
            m_shell->setTabIcon(id, QIcon(QPixmap::fromImage(image)));
    }
    // Small batches leave the UI responsive when restoring a large session.
    if (end < records.size())
        QTimer::singleShot(1, this, [this, records, end] { restoreCachedIcons(records, end); });
}
void KyoAdapter::metadataChanged(Tab& t, bool immediate)
{
    if (!m_initialized || m_applying)
        return;
    // Hub discarding swaps the Qt tab object while retaining the native session ID.
    // Reassociate the Rust ID before dereferencing an old QPointer.
    if (!t.property("kyoId").toULongLong()) {
        for (auto it = m_tabs.begin(); it != m_tabs.end(); ++it) {
            auto* previous = it.value().data();
            if (previous && previous != &t && previous->session_tab_id() == t.session_tab_id() && t.session_tab_id().has_value()) {
                auto id = it.key();
                attach(id, t);
                break;
            }
        }
    }
    auto id = t.property("kyoId").toULongLong();
    if (!id || tab(id) != &t)
        return;
    auto bytes = t.url().serialize().to_byte_string();
    // Scripts can update a document title repeatedly. Coalesce updates per tab
    // before crossing IPC and syncing the session, keeping only the latest value.
    auto displayUrl=QString::fromUtf8(bytes.characters(), static_cast<qsizetype>(bytes.length()));
    if(displayUrl.startsWith("about:newtab"))displayUrl="about:newtab";
    // Only an existing shell home may normalize the engine's blank/welcome
    // document. Script-created and background blank documents are real tabs.
    if (displayUrl == "about:welcome" || displayUrl == "about:blank") {
        auto records = m_shell->backend().state().value("tabs").toList();
        for (auto const& record : records) {
            auto info = record.toMap();
            if (info.value("id").toULongLong() == id && info.value("url").toString() == "about:newtab")
                displayUrl = "about:newtab";
        }
    }
    auto requestedUrl = t.property("kyoRequestedUrl").toString();
    if (!requestedUrl.isEmpty()) {
        // A newly allocated browsing context begins at about:blank. It is not
        // a user navigation and must never overwrite the requested shell URL.
        if (displayUrl == "about:blank" || displayUrl == "about:newtab" || displayUrl == "about:welcome")
            return;
        t.setProperty("kyoRequestedUrl", QVariant {});
    }
    if (displayUrl == "about:newtab")
        m_shell->setTabIcon(id, {});
    m_metadataUpdates.insert(id, { { "type", "engine_update" }, { "id", QVariant::fromValue(id) }, { "url", displayUrl }, { "title", displayUrl == "about:newtab" ? tr("New Tab") : t.title().left(512) }, { "loading", t.is_loading() } });
    if (immediate) {
        // Preserve load start/completion even for a navigation faster than the
        // debounce interval; history depends on observing this transition.
        m_shell->backend().command(m_metadataUpdates.take(id));
    } else if (!m_metadataTimer.isActive()) {
        m_metadataTimer.start();
    }
}
void KyoAdapter::flushMetadata()
{
    auto updates = std::exchange(m_metadataUpdates, {});
    for (auto it = updates.constBegin(); it != updates.constEnd(); ++it)
        if (tab(it.key()))
            m_shell->backend().command(it.value());
}
void KyoAdapter::tabAdded(Tab& t)
{
    // A discarded page's replacement already owns its existing shell identity.
    if (t.property("kyoId").toULongLong())
        return;
    if (!m_initialized || m_applying)
        return;
    // Native links, shortcuts and popup requests must enter the same Rust model.
    auto bytes = t.url().serialize().to_byte_string();
    auto url = QString::fromUtf8(bytes.characters(), static_cast<qsizetype>(bytes.length()));
    auto token = QUuid::createUuid().toString(QUuid::WithoutBraces);
    t.setProperty("kyoNativeToken", token);
    m_pendingNativeTabs.insert(token, &t);
    // initialize_tab runs before new_tab_from_url navigates. Adopt this native
    // blank document rather than invoking the configurable shell start page.
    // In particular, a middle-click must not activate its new background tab.
    bool background = !t.property("kyoTransferredForeground").toBool() && m_window.current_tab() != &t;
    t.setProperty("kyoTransferredForeground", false);
    m_shell->backend().command({ { "type", "adopt_native_tab" }, { "token", token }, { "background", background }, { "input", url.isEmpty() ? QString("about:blank") : url } });
}
void KyoAdapter::tabReplaced(Tab& oldTab, Tab& replacement)
{
    auto id = oldTab.property("kyoId").toULongLong();
    if (!id || !m_initialized)
        return;
    m_metadataUpdates.remove(id);
    attach(id, replacement);
    m_shell->backend().command({ { "type", "engine_presence" }, { "id", QVariant::fromValue(id) }, { "sleeping", !replacement.is_loaded() } });
}
void KyoAdapter::tabDetached(Tab& t)
{
    auto id = t.property("kyoId").toULongLong();
    if (!id)
        return;
    restoreSplit();
    for (auto const& record : m_shell->backend().state().value("tabs").toList()) {
        auto info = record.toMap();
        if (info.value("id").toULongLong() == id) {
            t.setProperty("kyoImportedState", QVariantMap { { "pinned", info.value("pinned") }, { "muted", info.value("muted") }, { "pinned_url", info.value("pinned_url") } });
            break;
        }
    }
    QObject::disconnect(&t, nullptr, this, nullptr);
    m_closeQueue.removeAll(id);
    if (m_closingId == id) {
        m_closingId = 0;
        QTimer::singleShot(0, this, &KyoAdapter::processCloseQueue);
    }
    m_tabs.remove(id);
    m_metadataUpdates.remove(id);
    m_pendingNativeTabs.remove(t.property("kyoNativeToken").toString());
    m_shell->setTabIcon(id, {});
    t.setProperty("kyoId", QVariant {});
    t.setProperty("kyoTransferredForeground", true);
    m_shell->backend().command({ { "type", "forget_tab" }, { "id", QVariant::fromValue(id) } });
}
void KyoAdapter::tabRemoved(Tab& t)
{
    m_pendingNativeTabs.remove(t.property("kyoNativeToken").toString());
    // Restore a split page before its owning tab is detached/deleted.
    // Waiting for the worker's close acknowledgement can outlive deleteLater.
    if (!m_splitViews.isEmpty())
        restoreSplit();
    if (m_window.m_tabs_container->count() == 1) {
        auto applying = m_applying;
        m_applying = true;
        m_window.create_new_tab(Web::HTML::ActivateTab::No, BrowserWindow::TabLocation::end()).setProperty("kyoPending", true);
        m_applying = applying;
    }
    auto id = t.property("kyoId").toULongLong();
    m_closeQueue.removeAll(id);
    if (m_closingId == id) {
        m_closingId = 0;
        QTimer::singleShot(0, this, &KyoAdapter::processCloseQueue);
    }
    m_tabs.remove(id);
    m_metadataUpdates.remove(id);
    m_shell->setTabIcon(id, {});
    // Native removal is the acknowledgement even if it happens reentrantly
    // while another Rust effect is being applied. Never drop that acknowledgement.
    if (m_initialized && id)
        m_shell->backend().command({ { "type", "close_tab" }, { "id", QVariant::fromValue(id) } });
}
void KyoAdapter::tabSelected(Tab& t)
{
    if (m_initialized && !m_applying) {
        auto id = t.property("kyoId").toULongLong();
        if (id && m_shell->backend().state().value("active_tab").toULongLong() != id)
            m_shell->backend().command({ { "type", "select_tab" }, { "id", QVariant::fromValue(id) } });
    }
}
void KyoAdapter::focusAddress()
{
    auto* root = m_shell->quick().rootObject();
    if (root && root->property("newTab").toBool()) {
        if (auto* input = root->findChild<QQuickItem*>("newTabSearch")) {
            m_shell->quick().setFocus(Qt::ShortcutFocusReason);
            input->forceActiveFocus(Qt::ShortcutFocusReason);
        }
        return;
    }
    showCommandBar();
}
void KyoAdapter::showCommandBar()
{
    m_shell->quick().setFocus(Qt::ShortcutFocusReason);
    if (auto* root = m_shell->quick().rootObject())
        QMetaObject::invokeMethod(root, "openCommand");
}
void KyoAdapter::activate(qulonglong id)
{
    if (auto* t = materialize(id)) {
        m_window.m_tabs_container->set_current_tab(t);
        t->ensure_loaded();
        metadataChanged(*t);
        if (auto* root = m_shell->quick().rootObject(); root && root->property("panel").toString().isEmpty())
            t->view().setFocus(Qt::OtherFocusReason);
    }
}
void KyoAdapter::restoreSplit()
{
    for (auto const& entry : m_splitViews)
        if (entry.view && entry.parent) {
            entry.view->setParent(entry.parent);
            if (entry.parent->layout())
                entry.parent->layout()->addWidget(entry.view);
            entry.view->show();
        }
    m_splitViews.clear();
    if (m_splitter)
        m_splitter->hide();
}
void KyoAdapter::split(QVariantList const& ids, bool vertical)
{
    restoreSplit();
    m_splitter->setOrientation(vertical ? Qt::Vertical : Qt::Horizontal);
    for (auto const& id : ids)
        if (auto* t = materialize(id.toULongLong())) {
            t->ensure_loaded();
            auto* view = &t->view();
            m_splitViews.append({ id.toULongLong(), view, view->parentWidget() });
            m_splitter->addWidget(view);
            view->show();
        }
    if (m_splitViews.size() < 2) {
        restoreSplit();
        return;
    }
    for (auto const& id : ids)
        if (auto* t = tab(id.toULongLong()))
            t->view().set_system_visibility_state(Web::HTML::VisibilityState::Visible);
    auto* stack = m_window.m_tabs_container->m_stacked_widget;
    m_splitter->setGeometry(stack->geometry());
    QList<int> sizes;
    for (auto const& size : m_shell->backend().state().value("split_sizes").toList())
        sizes.append(qMax(1, size.toInt()));
    if (sizes.size() == m_splitViews.size())
        m_splitter->setSizes(sizes);
    else
        m_splitter->setSizes(QList<int>(m_splitViews.size(), 1000));
    stack->hide();
    m_splitter->show();
    m_splitter->raise();
}
void KyoAdapter::execute(QVariantMap const& effect)
{
    m_applying = true;
    auto type = effect.value("type").toString();
    auto id = effect.value("id").toULongLong();
    if (type == "peek") {
        openPreview(effect.value("url").toString());
    } else if (type == "detach_tab") {
        if (auto* page = materialize(id))
            m_window.detach_tab_to_new_window(m_window.tab_index(page), m_window.pos() + QPoint(40, 40));
    } else if (type == "show_command") {
        if (auto* root = m_shell->quick().rootObject())
            QMetaObject::invokeMethod(root, "openNewTabCommand");
    } else if (type == "open_profile") {
        if (!QProcess::startDetached(QCoreApplication::applicationFilePath(), { "--profile=" + effect.value("name").toString() }))
            m_shell->backend().fail(tr("The profile could not be opened."));
    } else if (type == "clear_history_since") {
        if (m_window.is_private() == WebView::IsPrivate::No)
            Application::history_store().remove_entries_accessed_since(UnixDateTime::from_seconds_since_epoch(effect.value("since").toLongLong()));
    } else if (type == "remove_history_many") {
        if (m_window.is_private() == WebView::IsPrivate::No) {
            auto pending = std::make_shared<QVariantList>(effect.value("urls").toList());
            auto position = std::make_shared<qsizetype>(0);
            auto* timer = new QTimer(this);
            connect(timer, &QTimer::timeout, this, [timer, pending, position] {
                auto end = qMin(*position + 32, pending->size());
                while (*position < end)
                    Application::history_store().remove_entry_for_url(parsedURL(pending->at((*position)++).toString()));
                if (*position == pending->size()) { timer->stop(); timer->deleteLater(); }
            });
            timer->start(0);
        }
    } else if (type == "remove_history") {
        if (m_window.is_private() == WebView::IsPrivate::No)
            Application::history_store().remove_entry_for_url(parsedURL(effect.value("url").toString()));
    } else if (type == "copy_text")
        QApplication::clipboard()->setText(effect.value("value").toString());
    else if (type == "open") {
        bool background = effect.value("background").toBool();
        if (!background) m_shell->coverNavigation(id);
        if (!background)
            restoreSplit();
        auto nativeToken = effect.value("native_token").toString();
        auto nativePage = nativeToken.isEmpty() ? QPointer<Tab> {} : m_pendingNativeTabs.take(nativeToken);
        if (!nativeToken.isEmpty() && !nativePage) {
            // The page closed before its worker acknowledgement. Never adopt
            // another page or recreate the already-closed native document.
            m_shell->backend().command({ { "type", "close_tab" }, { "id", QVariant::fromValue(id) } });
            m_applying = false;
            return;
        }
        Tab* pending = nativePage.data();
        if (nativeToken.isEmpty()) {
            for (int i = 0; i < m_window.m_tabs_container->count(); ++i)
                if (m_window.m_tabs_container->tab(i)->property("kyoPending").toBool()) {
                    pending = m_window.m_tabs_container->tab(i);
                    break;
                }
        }
        auto& t = pending ? *pending : m_window.create_new_tab(background ? Web::HTML::ActivateTab::No : Web::HTML::ActivateTab::Yes, BrowserWindow::TabLocation::end());
        if (!pending) {
            auto targetUrl = effect.value("url").toString();
            if (targetUrl.startsWith("https://") || targetUrl.startsWith("http://"))
                t.setProperty("kyoRequestedUrl", targetUrl);
            bool restored = false;
            for (auto const& record : m_shell->backend().state().value("tabs").toList()) {
                auto info = record.toMap();
                if (info.value("id").toULongLong() == id) { restored = restoreHistory(t, info); break; }
            }
            if (!restored)
                t.navigate(parsedURL(effect.value("url").toString()));
        }
        t.setProperty("kyoPending", false);
        attach(id, t);
        if (!background && t.is_loaded()) {
            connect(&t.view(), &WebContentView::frame_available, m_shell, [shell = QPointer<ShellView>(m_shell), id] {
                if (shell) QTimer::singleShot(0, shell.data(), [shell, id] { if (shell) shell->revealNavigation(id); });
            }, Qt::SingleShotConnection);
        }
        if (pending) {
            // A native navigation can start or finish while the worker assigns
            // its shell ID. Catch up after this effect's reentrancy guard clears.
            QTimer::singleShot(0, this, [this, page = QPointer<Tab>(&t), id] {
                if (page && tab(id) == page.data())
                    metadataChanged(*page, true);
            });
        }
        if (!background)
            activate(id);
    } else if (type == "navigate") {
        restoreSplit();
        m_metadataUpdates.remove(id);
        m_shell->setTabIcon(id, {});
        if (auto* t = tab(id)) {
            auto targetUrl = effect.value("url").toString();
            if (targetUrl.startsWith("https://") || targetUrl.startsWith("http://"))
                t->setProperty("kyoRequestedUrl", targetUrl);
            t->ensure_loaded();
            t->navigate(parsedURL(targetUrl));
        }
    } else if (type == "activate") {
        auto ids = m_shell->backend().state().value("split").toList();
        if (ids.isEmpty())
            restoreSplit();
        activate(id);
        if (auto* root = m_shell->quick().rootObject(); root && root->property("newTab").toBool())
            focusAddress();
    } else if (type == "request_sleep") {
        auto* current = tab(id);
        if (current && keepsSiteAwake(*current)) {
            m_shell->backend().fail(tr("This site is kept awake. Remove its exception before sleeping it."));
            m_applying = false;
            return;
        }
        if (!current || !current->is_loaded()) {
            m_shell->backend().command({ { "type", "engine_presence" }, { "id", QVariant::fromValue(id) }, { "sleeping", true } });
        } else {
            if (!current->view().kyo_request_sleep())
                m_shell->backend().fail(tr("This page is busy or protected and cannot sleep yet."));
        }
    } else if (type == "request_close") {
        if (m_closingId != id && !m_closeQueue.contains(id)) {
            m_closeQueue.enqueue(id);
            QTimer::singleShot(0, this, &KyoAdapter::processCloseQueue);
        }
    } else if (type == "close") {
        restoreSplit();
        m_shell->setTabIcon(id, {});
        if (auto* t = tab(id)) { // Ensure closing the final tab does not close its window before Rust's replacement arrives.
            if (m_window.m_tabs_container->count() == 1)
                m_window.create_new_tab(Web::HTML::ActivateTab::No, BrowserWindow::TabLocation::end()).setProperty("kyoPending", true);
            m_window.request_to_close_tab(m_window.tab_index(t));
        }
    } else if (type == "pin") {
        if (auto* t = tab(id)) {
            if (effect.value("value").toBool())
                m_window.pin_tab(*t);
            else
                m_window.unpin_tab(*t);
        }
    } else if (type == "mute") {
        if (auto* t = tab(id)) {
            t->ensure_loaded();
            t->view().toggle_page_mute_state();
        }
    } else if (type == "split")
        split(effect.value("ids").toList(), effect.value("vertical").toBool());
    else if (type == "unsplit") {
        restoreSplit();
        activate(m_shell->backend().state().value("active_tab").toULongLong());
    } else if (type == "preferences") {
        updateEnergyPolicy();
    } else if (type == "backup_export") {
        auto path = QFileDialog::getSaveFileName(&m_window, m_pendingBackupImport.isEmpty() ? tr("Export settings backup") : tr("Save recovery backup before restoring"), "kyo-settings.json", tr("Kyo backup (*.json)"));
        if (!path.isEmpty()) {
            QSaveFile file(path);
            auto bytes = effect.value("json").toString().toUtf8();
            if (!file.open(QIODevice::WriteOnly) || file.write(bytes) != bytes.size() || !file.commit())
                m_shell->backend().fail(tr("Could not save the settings backup."));
            else if (!m_pendingBackupImport.isEmpty())
                m_shell->backend().command({ { "type", "import_backup" }, { "json", m_pendingBackupImport } });
        }
        m_pendingBackupImport.clear();
    } else if (type == "native") {
        auto action = effect.value("action").toString();
        auto& app = Application::the();
        QAction* native = nullptr;
        if (action == "export_backup")
            m_shell->backend().command({ { "type", "export_backup" } });
        else if (action == "import_backup") {
            auto path = QFileDialog::getOpenFileName(&m_window, tr("Restore settings backup"), {}, tr("Kyo backup (*.json)"));
            if (!path.isEmpty() && QMessageBox::question(&m_window, tr("Restore settings"), tr("Replace settings with this backup? Save a recovery backup first.")) == QMessageBox::Yes) {
                QFile file(path);
                if (!file.open(QIODevice::ReadOnly) || file.size() > 8 * 1024 * 1024)
                    m_shell->backend().fail(tr("Could not read backup (maximum 8 MiB)."));
                else {
                    // The Rust worker processes export before import, preserving the original settings.
                    m_pendingBackupImport = QString::fromUtf8(file.readAll());
                    m_shell->backend().command({ { "type", "export_backup" } });
                }
            }
        }
        else if (action == "back")
            native = app.navigate_back_action();
        else if (action == "forward")
            native = app.navigate_forward_action();
        else if (action == "reload")
            native = app.reload_action();
        else if (action == "force_reload")
            native = app.reload_bypassing_cache_action();
        else if (action == "find_next")
            native = app.find_next_action();
        else if (action == "find_previous")
            native = app.find_previous_action();
        else if (action == "open_file")
            native = app.open_file_action();
        else if (action == "stop")
            native = app.stop_action();
        else if (action == "find")
            native = app.find_in_page_action();
        else if (action == "downloads") {
            m_shell->quick().setFocus(Qt::ShortcutFocusReason);
            if (auto* root = m_shell->quick().rootObject())
                root->setProperty("panel", "downloads");
        }
        else if (action == "promote_preview") {
            if (m_previewSource && m_previewSource->m_kyo_adapter && !m_previewSource->m_kyo_adapter->canAdoptNativeTab()) {
                m_shell->backend().fail(tr("The destination window has reached its tab limit."));
            } else if (m_previewSource && m_previewSource->m_kyo_adapter) {
                auto* page = m_window.current_tab();
                if (page)
                    m_window.move_tab_to_window(m_window.tab_index(page), *m_previewSource, m_previewSource->m_tabs_container->count());
            } else {
                m_shell->backend().setPreview(false);
                auto flags = m_window.windowFlags();
                flags &= ~Qt::WindowType_Mask;
                flags |= Qt::Window;
                m_window.setWindowFlags(flags);
                if (m_window.windowHandle()) m_window.windowHandle()->setTransientParent(nullptr);
                m_window.resize(1100, 760);
                m_window.show();
            }
        }
        else if (action == "reader") {
            auto* current = m_window.current_tab();
            if (!current || !current->is_loaded() || (current->url().scheme() != "https"sv && current->url().scheme() != "http"sv)) {
                m_shell->backend().fail(tr("Reader view requires a loaded web page."));
            } else {
                auto preferences = m_shell->backend().state().value("preferences").toMap();
                auto* root = m_shell->quick().rootObject();
                auto bytes = QJsonDocument(QJsonObject { { "dark", root && root->property("dark").toBool() }, { "font", preferences.value("reader_font").toString() }, { "size", preferences.value("reader_size").toInt() }, { "language", preferences.value("ui_language").toString() } }).toJson(QJsonDocument::Compact);
                auto options = JsonValue::from_string(StringView(bytes.constData(), bytes.size()));
                if (options.is_error() || !current->view().kyo_toggle_reader(options.release_value()))
                    m_shell->backend().fail(tr("Reader could not be opened for this page."));
            }
        }
        else if (action == "engine_settings")
            native = app.open_settings_action();
        else if (action == "private_window")
            native = app.new_private_window_action();
        else if (action == "new_window")
            native = app.new_window_action();
        else if (action == "zoom_in")
            native = app.zoom_in_action();
        else if (action == "zoom_out")
            native = app.zoom_out_action();
        else if (action == "zoom_reset")
            native = app.reset_zoom_action();
        else if (action == "import_theme") {
            auto path = QFileDialog::getOpenFileName(&m_window, tr("Import space appearance"), {}, tr("Kyo appearance (*.json)"));
            if (!path.isEmpty()) {
                QFile file(path);
                if (!file.open(QIODevice::ReadOnly) || file.size() > 32 * 1024) {
                    m_shell->backend().fail(tr("Choose a Kyo appearance file smaller than 32 KiB."));
                } else {
                    QJsonParseError error;
                    auto document = QJsonDocument::fromJson(file.readAll(), &error);
                    auto root = document.object();
                    if (error.error != QJsonParseError::NoError || root.value("format").toString() != "kyo-appearance" || root.value("version").toInt() != 1 || !root.value("look").isObject())
                        m_shell->backend().fail(tr("This file is not a supported Kyo appearance."));
                    else
                        m_shell->backend().command({ { "type", "appearance" }, { "look", root.value("look").toObject().toVariantMap() } });
                }
            }
        } else if (action == "export_theme") {
            auto path = QFileDialog::getSaveFileName(&m_window, tr("Export space appearance"), "kyo-appearance.json", tr("Kyo appearance (*.json)"));
            if (!path.isEmpty()) {
                auto state = m_shell->backend().state();
                for (auto const& entry : state.value("spaces").toList()) {
                    auto space = entry.toMap();
                    if (space.value("id") != state.value("active_space"))
                        continue;
                    QSaveFile file(path);
                    auto bytes = QJsonDocument(QJsonObject { { "format", "kyo-appearance" }, { "version", 1 }, { "look", QJsonObject::fromVariantMap(space.value("look").toMap()) } }).toJson();
                    if (!file.open(QIODevice::WriteOnly) || file.write(bytes) != bytes.size() || !file.commit())
                        m_shell->backend().fail(tr("The appearance could not be exported."));
                    break;
                }
            }
        } else if (action == "import_bookmarks") {
            auto path = QFileDialog::getOpenFileName(&m_window, tr("Import bookmarks"), {}, tr("Bookmark exports (*.html *.htm *.json);;Chromium Bookmarks (Bookmarks);;All files (*)"));
            if (!path.isEmpty()) {
                QFile file(path);
                if (!file.open(QIODevice::ReadOnly) || file.size() > 16 * 1024 * 1024)
                    m_shell->backend().fail(tr("The bookmark file could not be read or is too large."));
                else if (QFileInfo(path).suffix().compare("html", Qt::CaseInsensitive) == 0 || QFileInfo(path).suffix().compare("htm", Qt::CaseInsensitive) == 0) {
                    if (file.size() > 512 * 1024)
                        m_shell->backend().fail(tr("Bookmark HTML files must be smaller than 512 KiB."));
                    else
                        m_shell->backend().command({ { "type", "import_bookmark_html" }, { "html", QString::fromUtf8(file.readAll()) } });
                } else {
                    QJsonParseError error;
                    auto document = QJsonDocument::fromJson(file.readAll(), &error);
                    auto entries = document.isArray() ? document.array() : document.object().value("bookmarks").toArray();
                    auto folders = document.isObject() ? document.object().value("folders").toArray() : QJsonArray {};
                    bool unsupported = document.isObject() && document.object().value("format").toString() == "kyo-bookmarks" && document.object().value("version").toInt() != 1;
                    bool browserTree = document.isObject() && (document.object().contains("roots") || document.object().contains("children"));
                    if (error.error == QJsonParseError::NoError && browserTree) {
                        auto bytes = document.toJson(QJsonDocument::Compact);
                        if (bytes.size() > 700 * 1024)
                            m_shell->backend().fail(tr("Bookmark JSON must be smaller than 700 KiB."));
                        else
                            m_shell->backend().command({ { "type", "import_browser_bookmarks" }, { "json", QString::fromUtf8(bytes) } });
                    } else if (error.error != QJsonParseError::NoError || unsupported || (entries.isEmpty() && folders.isEmpty()))
                        m_shell->backend().fail(tr("Choose a valid Kyo bookmark JSON file."));
                    else if (document.isObject() && document.object().value("format").toString() == "kyo-bookmarks" && document.object().value("version").toInt() == 1)
                        m_shell->backend().command({ { "type", "import_bookmark_tree" }, { "entries", entries.toVariantList() }, { "folders", folders.toVariantList() } });
                    else
                        m_shell->backend().command({ { "type", "import_bookmarks" }, { "entries", entries.toVariantList() } });
                }
            }
        } else if (action == "export_bookmarks") {
            auto path = QFileDialog::getSaveFileName(&m_window, tr("Export bookmarks"), "kyo-bookmarks.html", tr("Bookmarks HTML (*.html);;Bookmarks JSON (*.json)"));
            if (!path.isEmpty()) {
                QSaveFile file(path);
                auto bookmarks = m_shell->backend().state().value("bookmarks").toList();
                QByteArray bytes;
                if (QFileInfo(path).suffix().compare("json", Qt::CaseInsensitive) == 0)
                    bytes = QJsonDocument(QJsonObject { { "format", "kyo-bookmarks" }, { "version", 1 }, { "bookmarks", QJsonArray::fromVariantList(bookmarks) }, { "folders", QJsonArray::fromVariantList(m_shell->backend().state().value("bookmark_folders").toList()) } }).toJson();
                else {
                    QString html = "<!DOCTYPE NETSCAPE-Bookmark-file-1>\n<meta charset=\"UTF-8\">\n<title>Kyo bookmarks</title>\n<h1>Kyo bookmarks</h1>\n<DL><p>\n";
                    auto folders = m_shell->backend().state().value("bookmark_folders").toList();
                    auto appendFolder = [&](auto&& append, QVariant const& parent, int depth) -> void {
                        if (depth > 64)
                            return;
                        for (auto const& value : folders) {
                            auto folder = value.toMap();
                            if (folder.value("parent") != parent && !(folder.value("parent").isNull() && parent.isNull()))
                                continue;
                            html += "<DT><H3>" + folder.value("name").toString().toHtmlEscaped() + "</H3>\n<DL><p>\n";
                            append(append, folder.value("id"), depth + 1);
                            html += "</DL><p>\n";
                        }
                        for (auto const& entry : bookmarks) {
                            auto item = entry.toMap();
                            if (item.value("folder") != parent && !(item.value("folder").isNull() && parent.isNull()))
                                continue;
                            html += "<DT><A HREF=\"" + item.value("url").toString().toHtmlEscaped() + "\">" + item.value("title").toString().toHtmlEscaped() + "</A>\n";
                        }
                    };
                    appendFolder(appendFolder, QVariant {}, 0);
                    html += "</DL><p>\n";
                    bytes = html.toUtf8();
                }
                if (!file.open(QIODevice::WriteOnly) || file.write(bytes) != bytes.size() || !file.commit())
                    m_shell->backend().fail(tr("The bookmarks could not be exported."));
            }
        } else if (action == "clear_history" && m_window.is_private() == WebView::IsPrivate::No)
            Application::history_store().remove_entries_accessed_since(UnixDateTime::from_seconds_since_epoch(0));
        else if (action == "copy_url")
            QApplication::clipboard()->setText(effect.value("url").toString());
        else if (action == "minimize")
            m_window.showMinimized();
        else if (action == "maximize") {
            if (m_window.isMaximized())
                m_window.showNormal();
            else
                m_window.showMaximized();
        } else if (action == "close_window")
            m_window.close();
        else if (action == "picture_in_picture") {
            if (auto* t = m_window.current_tab())
                t->view().enable_picture_in_picture_controls();
        } else if (action == "screenshot") {
            if (auto* t = m_window.current_tab())
                t->view().take_and_save_screenshot(RemoteView::ScreenshotType::Visible);
        } else if (action == "screenshot_full") {
            if (auto* t = m_window.current_tab())
                t->view().take_and_save_screenshot(RemoteView::ScreenshotType::Full);
        } else if (action == "fullscreen") {
            if (m_window.isFullScreen())
                m_window.exit_fullscreen();
            else
                m_window.enter_fullscreen();
        } else if (action == "devtools")
            HubConnection::the().async_launch_devtools_client();
        else if (action == "site_settings") {
            if (auto* t = m_window.current_tab())
                t->show_site_settings_popover();
        } else
            m_shell->backend().fail(tr("This engine action is not connected yet: %1").arg(action));
        if (native) {
            m_applying = false;
            native->trigger();
        }
    }
    m_applying = false;
    QTimer::singleShot(0, this, [this] {if(auto* t=m_window.current_tab())metadataChanged(*t); });
}

}
