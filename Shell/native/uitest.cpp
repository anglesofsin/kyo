// SPDX-License-Identifier: BSD-2-Clause
#include "ShellBackend.h"
#include "ShellView.h"
#include <QApplication>
#include <QDir>
#include <QIcon>
#include <QImageReader>
#include <QPixmap>
#include <QQmlEngine>
#include <QQuickImageProvider>
#include <QQuickItem>
#include <QQuickWidget>
#include <QQuickWindow>
#include <QRegion>
#include <QSignalSpy>
#include <QTest>
#include <QTemporaryDir>
#include <QFileInfo>

static QQuickItem* findVisualItem(QQuickItem* root, QString const& name)
{
    if (root->objectName() == name && root->isVisible())
        return root;
    for (auto* child : root->childItems())
        if (auto* match = findVisualItem(child, name))
            return match;
    // A Popup belongs to the logical tree but its visual content is reparented
    // under the window overlay. ListView delegates may only be in that visual tree.
    for (auto* logical : root->findChildren<QQuickItem*>()) {
        if (logical->objectName() == name && logical->isVisible()) return logical;
        for (auto* child : logical->childItems())
            if (child->objectName() == name && child->isVisible()) return child;
    }
    for (auto* window : QGuiApplication::allWindows()) {
        if (auto* quick = qobject_cast<QQuickWindow*>(window)) {
            QList<QQuickItem*> queue { quick->contentItem() };
            for (qsizetype i = 0; i < queue.size(); ++i) {
                if (queue[i]->objectName() == name && queue[i]->isVisible()) return queue[i];
                queue.append(queue[i]->childItems());
            }
        }
    }
    return nullptr;
}

class ShellTest : public QObject {
    Q_OBJECT
private slots:
    void initTestCase()
    {
        if (qEnvironmentVariableIsSet("KYO_TEST_LIVE_QML")) qApp->setProperty("kyoLiveQml", true);
    }
    void metadataUpdatesPreserveTabDelegates()
    {
        ShellView shell(KYO_CORE_BINARY, {}, false);
        shell.resize(1200, 800);
        shell.show();
        QTRY_VERIFY_WITH_TIMEOUT(shell.backend().ready(), 10000);
        auto id = shell.backend().state().value("active_tab").toULongLong();
        QQuickItem* row = nullptr;
        auto* root = shell.quick().rootObject();
        shell.backend().command({{"type", "new_folder"}, {"name", "Stable group"}});
        QTRY_COMPARE(shell.backend().state().value("folders").toList().size(), 1);
        auto group = shell.backend().state().value("folders").toList().first().toMap().value("id");
        shell.backend().command({{"type", "move_tab"}, {"id", QVariant::fromValue(id)}, {"space", shell.backend().state().value("active_space")}, {"folder", group}});
        QTRY_COMPARE(shell.backend().state().value("tabs").toList().first().toMap().value("folder"), group);
        QTest::qWait(50); // Settle the intentional move into a different list before tracking identity.
        QTRY_VERIFY((row = findVisualItem(root, QString("tabRow-%1").arg(id))));
        QPointer<QQuickItem> original(row);
        for (int i = 0; i < 8; ++i) {
            shell.backend().command({{"type", "engine_update"}, {"id", QVariant::fromValue(id)}, {"url", "https://fixture.example/"}, {"title", QString("Frame %1").arg(i)}, {"loading", i % 2 == 0}});
            QTest::qWait(20);
        }
        QTRY_VERIFY(original);
        QCOMPARE(findVisualItem(root, QString("tabRow-%1").arg(id)), original.data());
        QVERIFY(!shell.backend().presentation().value("categories").toList().isEmpty());
    }
    void newTabOverflowOpensWithoutCreatingAnEmptyTab()
    {
        ShellView shell(KYO_CORE_BINARY, {}, false);
        shell.resize(1200, 800);
        shell.show();
        QTRY_VERIFY_WITH_TIMEOUT(shell.backend().ready(), 10000);
        auto* root = shell.quick().rootObject();
        QQuickItem* button = nullptr;
        QTRY_VERIFY((button = findVisualItem(root, "tabOverflowButton")));
        QTRY_VERIFY(button->isVisible() && button->width() > 0 && button->height() > 0);
        QTest::qWait(150);
        auto before = shell.backend().state().value("tabs").toList().size();
        auto center = button->mapToItem(root, QPointF(button->width()/2, button->height()/2)).toPoint();
        QTest::mouseClick(&shell.quick(), Qt::LeftButton, Qt::NoModifier, center);
        auto* menu = root->findChild<QObject*>("tabOverflowMenu");
        QVERIFY(menu);
        QTRY_VERIFY(menu->property("visible").toBool());
        QCOMPARE(shell.backend().state().value("tabs").toList().size(), before);
        QVERIFY(root->property("panel").toString().isEmpty());
        QMetaObject::invokeMethod(menu, "close");
        QTRY_VERIFY(!menu->property("visible").toBool());
    }
    void directTabSwitchAndMediaChrome()
    {
        ShellView shell(KYO_CORE_BINARY, {}, false);
        shell.resize(1200, 800);
        shell.show();
        QTRY_VERIFY_WITH_TIMEOUT(shell.backend().ready(), 10000);
        shell.backend().command({{"type", "navigate"}, {"input", "https://one.example/"}});
        shell.backend().command({{"type", "new_tab"}, {"input", "https://two.example/"}});
        auto* root = shell.quick().rootObject();
        QTRY_COMPARE(shell.backend().state().value("tabs").toList().size(), 2);
        auto active = shell.backend().state().value("active_tab").toULongLong();
        QMetaObject::invokeMethod(root, "openTabSwitcher", Q_ARG(QVariant, QVariant(false)));
        QTRY_VERIFY(shell.backend().state().value("active_tab").toULongLong() != active);
        QVERIFY(root->property("panel").toString().isEmpty());
        shell.backend().setTabAudio(active, {{"playing", true}, {"muted", false}});
        shell.backend().setNowPlaying({{"title", "Preview media"}, {"artist", "Kyo playback fixture"}, {"playing", true}, {"canPause", true}, {"canNext", false}});
        QTRY_VERIFY(findVisualItem(root, "sidebarMediaPlayer"));
        QVERIFY(findVisualItem(root, "sidebarMediaPlayer")->isVisible());
        QSignalSpy actions(&shell.backend(), &ShellBackend::mediaActionRequested);
        shell.backend().mediaAction("pause");
        QCOMPARE(actions.count(), 1);
        QMetaObject::invokeMethod(root, "openNewTabCommand");
        QTRY_COMPARE(root->property("panel").toString(), QString("command"));
        QQuickItem* command = nullptr;
        QTRY_VERIFY((command = root->findChild<QQuickItem*>("commandBar")));
        QTRY_VERIFY(command->isVisible());
        QVERIFY(command->width() <= 640);
        QDir().mkpath("output/kyo-media-chrome");
        QTest::qWait(200);
        QVERIFY(shell.quick().grab().save("output/kyo-media-chrome/command.png"));
    }
    void sidebarFooterStaysAtBottomForShortTabLists()
    {
        ShellView shell(KYO_CORE_BINARY, {}, false);
        shell.resize(1200, 800);
        shell.show();
        QTRY_VERIFY_WITH_TIMEOUT(shell.backend().ready(), 10000);
        auto* root = shell.quick().rootObject();
        auto* footer = findVisualItem(root, "sidebarFooter");
        QVERIFY(footer);
        QTRY_COMPARE(qRound(footer->height()), 30);
        QTRY_VERIFY(footer->mapToScene(QPointF(0, footer->height())).y() >= shell.height() - 10);
        shell.resize(900, 520);
        QTRY_VERIFY(footer->mapToScene(QPointF(0, footer->height())).y() >= shell.height() - 10);
        auto* home = findVisualItem(root, "sidebarHomeButton");
        QVERIFY(home);
        QTest::mouseClick(&shell.quick(), Qt::LeftButton, Qt::NoModifier, home->mapToScene(QPointF(14, 14)).toPoint());
        QTRY_VERIFY(root->property("panel").toString().isEmpty());
    }
    void settingsOverlayRetainsNativePageVisibility()
    {
        ShellView shell(KYO_CORE_BINARY, {}, false);
        shell.resize(1200, 800);
        auto* content = new QWidget;
        shell.setContent(content);
        shell.show();
        QTRY_VERIFY_WITH_TIMEOUT(shell.backend().ready(), 10000);
        shell.backend().command({ { "type", "navigate" }, { "input", "https://example.org/" } });
        QTRY_VERIFY(content->isVisible());
        auto geometry = content->geometry();
        auto* root = shell.quick().rootObject();
        root->setProperty("panel", "appearance");
        QTRY_VERIFY(root->findChild<QObject*>("settingsPanel"));
        QVERIFY(content->isVisible());
        QCOMPARE(content->geometry(), geometry);
        QVERIFY(QGuiApplication::topLevelWindows().size() >= 2);
        root->setProperty("panel", "");
        QTRY_VERIFY(content->isVisible());
    }
    void viewportUpdatesAreDeduplicatedAndReplayedWhenContentAttaches()
    {
        ShellView shell(KYO_CORE_BINARY, {}, false);
        shell.resize(1200, 800);
        QSignalSpy viewport(&shell.backend(), &ShellBackend::viewportChanged);
        shell.backend().viewport(240, 6, 954, 788, true, 10);
        shell.backend().viewport(240, 6, 954, 788, true, 10);
        QCOMPARE(viewport.count(), 1);
        auto* content = new QWidget;
        shell.setContent(content);
        QVERIFY(content->testAttribute(Qt::WA_NativeWindow));
        QVERIFY(content->testAttribute(Qt::WA_DontCreateNativeAncestors));
        QCOMPARE(viewport.count(), 2);
        QCOMPARE(content->geometry(), QRect(240, 6, 954, 788));
        QVERIFY(!content->isHidden());
        shell.backend().viewport(240, 6, -1, 0, true, 99);
        QCOMPARE(viewport.last()[2].toInt(), 0);
        QCOMPARE(viewport.last()[4].toBool(), false);
        QCOMPARE(viewport.last()[5].toInt(), 24);
        QVERIFY(content->isHidden());
    }
    void compactPreviewUsesDedicatedChromeAndTemporarySession()
    {
        QTemporaryDir directory;
        QVERIFY(directory.isValid());
        auto session = directory.path() + "/preview.json";
        {
            ShellView shell(KYO_CORE_BINARY, session, false);
            shell.resize(720, 560);
            shell.backend().setPreview(true);
            shell.show();
            QTRY_VERIFY_WITH_TIMEOUT(shell.backend().ready(), 10000);
            shell.backend().command({ { "type", "navigate" }, { "input", "https://preview.example/" } });
            auto* root = shell.quick().rootObject();
            QTRY_VERIFY(root->property("immersive").toBool());
            QCOMPARE(root->property("sidebarWidth").toInt(), 0);
            QQuickItem* toolbar = nullptr;
            QTRY_VERIFY((toolbar = findVisualItem(root, "previewToolbar")));
            QVERIFY(toolbar->isVisible());
            QTRY_VERIFY(QFileInfo::exists(session));
        }
        QVERIFY(!QFileInfo::exists(session));
        QVERIFY(!QFileInfo::exists(directory.path() + "/preview.lock"));
    }
    void immersiveSidebarKeepsNativeContentAndRevealsInAWindow()
    {
        ShellView shell(KYO_CORE_BINARY, {}, false);
        shell.resize(1200, 800);
        auto* page = new QWidget;
        shell.setContent(page);
        shell.show();
        QTRY_VERIFY_WITH_TIMEOUT(shell.backend().ready(), 10000);
        shell.backend().command({ { "type", "navigate" }, { "input", "https://example.org/" } });
        auto preferences = shell.backend().state().value("preferences").toMap();
        preferences["sidebar_visible"] = false;
        shell.backend().command({ { "type", "preferences" }, { "preferences", preferences } });
        auto* root = shell.quick().rootObject();
        QTRY_VERIFY(root->property("immersive").toBool());
        QCOMPARE(root->property("sidebarWidth").toInt(), 0);
        QVERIFY(!root->property("horizontalTabs").toBool());
        QTRY_COMPARE(page->geometry().y(), 9);
        QTRY_VERIFY(page->isVisible());
        // Exercise the native-page pointer bridge outside the six-pixel QML edge.
        shell.backend().setPointerPosition(QPoint(18, 200));
        auto* popup = root->findChild<QObject*>("floatingSidebarPopup");
        QVERIFY(popup);
        QTRY_VERIFY(popup->property("visible").toBool());
        QVERIFY(page->isVisible());
        QCOMPARE(page->geometry().y(), 9);
        QVERIFY(root->property("panel").toString().isEmpty());
        shell.backend().setPointerPosition(QPoint(600, 200));
        QTest::qWait(350);
        QVERIFY(popup->property("visible").toBool());
        // Returning through the tolerance area cancels dismissal.
        shell.backend().setPointerPosition(QPoint(40, 200));
        QTest::qWait(1100);
        QVERIFY(popup->property("visible").toBool());
        QTest::mouseMove(&shell.quick(), QPoint(700, 200));
        shell.backend().setPointerPosition(QPoint(700, 200));
        QTRY_VERIFY_WITH_TIMEOUT(!popup->property("visible").toBool(), 2500);
        shell.backend().setPointerPosition(QPoint(18, 200));
        QTRY_VERIFY(popup->property("visible").toBool());
        QMetaObject::invokeMethod(popup, "close");
        QTRY_VERIFY(!popup->property("visible").toBool());
        QVERIFY(page->isVisible());
    }
    void nativeAdoptionRejectionKeepsItsToken()
    {
        ShellView shell(KYO_CORE_BINARY, {}, false);
        QTRY_VERIFY_WITH_TIMEOUT(shell.backend().ready(), 10000);
        QSignalSpy rejected(&shell.backend(), &ShellBackend::nativeTabRejected);
        auto before = shell.backend().state().value("tabs").toList();
        shell.backend().command({ { "type", "adopt_native_tab" }, { "input", "javascript:alert(1)" }, { "background", true }, { "token", "native-rejected" } });
        QTRY_COMPARE(rejected.count(), 1);
        QCOMPARE(rejected.first().first().toString(), QString("native-rejected"));
        QCOMPARE(shell.backend().state().value("tabs").toList(), before);
    }
    void blankDocumentDoesNotBecomeShellHome()
    {
        ShellView shell(KYO_CORE_BINARY, {}, false);
        shell.resize(1200, 800);
        shell.show();
        QTRY_VERIFY_WITH_TIMEOUT(shell.backend().ready(), 10000);
        auto* root = shell.quick().rootObject();
        QTRY_VERIFY(root->property("newTab").toBool());
        shell.backend().command({ { "type", "navigate" }, { "input", "about:blank" } });
        QTRY_COMPARE(root->property("activeUrl").toString(), QString("about:blank"));
        QVERIFY(!root->property("newTab").toBool());
        shell.backend().command({ { "type", "navigate" }, { "input", "about:newtab" } });
        QTRY_VERIFY(root->property("newTab").toBool());
    }
    void rightSidebarAndTopNewTabReserveViewport()
    {
        ShellView shell(KYO_CORE_BINARY, {}, false);
        shell.resize(1200, 800);
        shell.show();
        QTRY_VERIFY_WITH_TIMEOUT(shell.backend().ready(), 10000);
        auto prefs = shell.backend().state().value("preferences").toMap();
        prefs["sidebar_side"] = "right";
        prefs["new_tab_button_position"] = "top";
        shell.backend().command({ { "type", "preferences" }, { "preferences", prefs } });
        auto* root = shell.quick().rootObject();
        QTRY_VERIFY(root->property("sidebarOnRight").toBool());
        QCOMPARE(root->property("pageX").toInt(), 9);
        QCOMPARE(root->property("sidebarX").toInt(), 1200 - root->property("sidebarWidth").toInt());
        QQuickItem* button = nullptr;
        QTRY_VERIFY((button = findVisualItem(root, "newTabButton")));
        QVERIFY(button->mapToScene(QPointF(0, 0)).x() > 900);
        QVERIFY(button->isVisible());
        QTest::mouseClick(&shell.quick(), Qt::LeftButton, Qt::NoModifier, button->mapToScene(QPointF(40, 14)).toPoint());
        QTRY_COMPARE(shell.backend().state().value("tabs").toList().size(), 1);
        QVERIFY(shell.backend().error().isEmpty());
    }
    void bookmarkFoldersAndBarFollowPersistedState()
    {
        ShellView shell(KYO_CORE_BINARY, {}, false);
        shell.resize(1200, 800);
        shell.show();
        QTRY_VERIFY_WITH_TIMEOUT(shell.backend().ready(), 10000);
        shell.backend().command({ { "type", "new_bookmark_folder" }, { "name", "Research" } });
        QTRY_COMPARE(shell.backend().state().value("bookmark_folders").toList().size(), 1);
        auto folder = shell.backend().state().value("bookmark_folders").toList().first().toMap().value("id");
        shell.backend().command({ { "type", "navigate" }, { "input", "https://example.org/" } });
        shell.backend().command({ { "type", "bookmark_to_folder" }, { "folder", folder } });
        QTRY_COMPARE(shell.backend().state().value("bookmarks").toList().size(), 1);
        auto prefs = shell.backend().state().value("preferences").toMap();
        prefs["bookmarks_bar"] = "always";
        shell.backend().command({ { "type", "preferences" }, { "preferences", prefs } });
        auto* root = shell.quick().rootObject();
        QTRY_VERIFY(root->property("bookmarksBarVisible").toBool());
        auto* bar = findVisualItem(root, "bookmarksBar");
        QVERIFY(bar);
        QVERIFY(bar->height() > 0);
        root->setProperty("panel", "bookmarks");
        QQuickItem* panel = nullptr;
        QTRY_VERIFY((panel = findVisualItem(root, "collectionPanel-bookmarks")));
        QQuickItem* row = nullptr;
        QTRY_VERIFY((row = findVisualItem(root, "collectionRow-bookmarks-0")));
        QTest::mouseClick(&shell.quick(), Qt::LeftButton, Qt::NoModifier, row->mapToScene(QPointF(80, 18)).toPoint());
        QTRY_COMPARE(panel->property("currentFolder"), folder);
        QDir().mkpath("output/kyo-bookmark-tree");
        QTest::qWait(120);
        QVERIFY(shell.quick().grab().save("output/kyo-bookmark-tree/folder.png"));
        QVERIFY(shell.backend().error().isEmpty());
    }
    void downloadsPanelUsesChromeBridge()
    {
        ShellView shell(KYO_CORE_BINARY, {}, false);
        shell.resize(1200, 800);
        shell.show();
        QTRY_VERIFY_WITH_TIMEOUT(shell.backend().ready(), 10000);
        shell.backend().setDownloads({ QVariantMap { { "id", "18446744073709551614" }, { "name", "Example.bin" }, { "status", "paused" }, { "description", "Paused" }, { "progress", 0.5 }, { "knownSize", true }, { "canResume", true } } });
        QSignalSpy requests(&shell.backend(), &ShellBackend::downloadRequested);
        auto* root = shell.quick().rootObject();
        root->setProperty("panel", "downloads");
        QQuickItem* panel = nullptr;
        QTRY_VERIFY((panel = findVisualItem(root, "downloadsPanel")));
        QVERIFY(panel->isVisible());
        QVERIFY(shell.backend().error().isEmpty());
        shell.backend().downloadCommand("resume", "18446744073709551614");
        QCOMPARE(requests.count(), 1);
        QCOMPARE(requests.first().at(1).toString(), QString("18446744073709551614"));
    }
    void settingsCategoriesAndPortugueseRemainUsable()
    {
        ShellView shell(KYO_CORE_BINARY, {}, false);
        shell.resize(1200,800);shell.show();
        QTRY_VERIFY_WITH_TIMEOUT(shell.backend().ready(),10000);
        auto* root=shell.quick().rootObject();QVERIFY(root);
        root->setProperty("panel","appearance");
        QObject* settings=nullptr;
        QTRY_VERIFY((settings=root->findChild<QObject*>("settingsPanel")));
        QSignalSpy warnings(shell.quick().engine(), &QQmlEngine::warnings);
        for (auto category:{"appearance","tabs","shortcuts","profiles","search","privacy","passwords","downloads","navigation","accessibility","languages","permissions","about"}) {
            settings->setProperty("category",category);QTest::qWait(40);
            QCOMPARE(shell.quick().status(),QQuickWidget::Ready);
        }
        auto prefs=shell.backend().state().value("preferences").toMap();prefs["ui_language"]="pt-BR";
        shell.backend().command({{"type","preferences"},{"preferences",prefs}});
        QTRY_VERIFY(settings->property("portuguese").toBool());
        QVariant name;
        QVERIFY(QMetaObject::invokeMethod(settings,"categoryName",Q_RETURN_ARG(QVariant,name),Q_ARG(QVariant,"shortcuts")));
        QCOMPARE(name.toString(),QString("Atalhos do teclado"));
        QDir().mkpath("/tmp/kyo-settings-review");
        for (auto category:{"shortcuts","profiles","passwords","languages","permissions","about"}) {
            settings->setProperty("category",category);QTest::qWait(100);
            QVERIFY(shell.quick().grab().save(QString("/tmp/kyo-settings-review/%1-pt.png").arg(category)));
        }
        QCOMPARE(warnings.count(),0);
        QVERIFY(shell.backend().error().isEmpty());
    }
    void shortcutEditorRecordsAndRestores()
    {
        ShellView shell(KYO_CORE_BINARY, {}, false);
        shell.resize(1200, 800);
        shell.show();
        QTRY_VERIFY_WITH_TIMEOUT(shell.backend().ready(), 10000);
        auto* root = shell.quick().rootObject();
        QVERIFY(root);
        root->setProperty("panel", "appearance");
        QObject* settings = nullptr;
        QTRY_VERIFY((settings = root->findChild<QObject*>("settingsPanel")));
        settings->setProperty("category", "shortcuts");
        QQuickItem* editor = nullptr;
        QTRY_VERIFY((editor = root->findChild<QQuickItem*>("shortcutEditor")));
        QVERIFY(QMetaObject::invokeMethod(editor, "begin", Q_ARG(QVariant, "sidebar"), Q_ARG(QVariant, false)));
        QTRY_VERIFY(shell.backend().shortcutRecording());
        QTest::keyClick(&shell.quick(), Qt::Key_F9, Qt::ControlModifier);
        QTRY_VERIFY(!shell.backend().shortcutRecording());
        QTRY_COMPARE(shell.backend().state().value("preferences").toMap().value("custom_bindings").toMap().value("sidebar").toStringList(), QStringList{"Ctrl+F9"});
        root->setProperty("panel", "");
        shell.activateWindow();
        shell.quick().setFocus();
        QTRY_VERIFY(shell.quick().hasFocus());
        QTest::qWait(100); // Allow the window to regain focus after the popup closes.
        QTest::keyClick(&shell.quick(), Qt::Key_F9, Qt::ControlModifier);
        QTRY_VERIFY(!shell.backend().state().value("preferences").toMap().value("sidebar_visible").toBool());
        shell.backend().command({{"type", "reset_shortcuts"}});
        QTRY_VERIFY(shell.backend().state().value("preferences").toMap().value("custom_bindings").toMap().isEmpty());
        QVERIFY(shell.backend().error().isEmpty());
    }
    void customSearchCanBeAddedAndSelected()
    {
        ShellView shell(KYO_CORE_BINARY, {}, false);
        shell.resize(1200, 800);
        shell.show();
        QTRY_VERIFY_WITH_TIMEOUT(shell.backend().ready(), 10000);
        auto* root = shell.quick().rootObject();
        root->setProperty("panel", "appearance");
        QObject* settings = nullptr;
        QTRY_VERIFY((settings = root->findChild<QObject*>("settingsPanel")));
        settings->setProperty("category", "Search");
        QQuickItem* name = nullptr;
        QTRY_VERIFY((name = findVisualItem(root, "searchEngineName")));
        auto* keyword = findVisualItem(root, "searchEngineKeyword");
        auto* url = findVisualItem(root, "searchEngineUrl");
        QVERIFY(keyword && url);
        name->setProperty("text", "Docs");
        keyword->setProperty("text", "docs");
        url->setProperty("text", "https://search.example/?q={query}");
        auto* save = findVisualItem(root, "saveSearchEngine");
        QVERIFY(save);
        QTest::mouseClick(&shell.quick(), Qt::LeftButton, Qt::NoModifier, save->mapToScene(QPointF(20, 15)).toPoint());
        QTRY_COMPARE(shell.backend().state().value("preferences").toMap().value("custom_search_engines").toList().size(), 1);
        auto prefs = shell.backend().state().value("preferences").toMap();
        prefs["search"] = "custom:docs";
        shell.backend().command({ { "type", "preferences" }, { "preferences", prefs } });
        QTest::qWait(100);
        QDir().mkpath("output/kyo-custom-search");
        QVERIFY(shell.quick().grab().save("output/kyo-custom-search/settings.png"));
        shell.backend().command({ { "type", "navigate" }, { "input", "hello world" } });
        QTRY_COMPARE(root->property("activeUrl").toString(), QString("https://search.example/?q=hello+world"));
        QVERIFY(shell.backend().error().isEmpty());
    }
    void tabSwitchingCommitsImmediatelyWithoutAMenu()
    {
        ShellView shell(KYO_CORE_BINARY, {}, false);
        shell.resize(1200, 800);
        shell.show();
        QTRY_VERIFY_WITH_TIMEOUT(shell.backend().ready(), 10000);
        for (auto const& url : {"https://one.example/", "https://two.example/"})
            shell.backend().command({{"type", "new_tab"}, {"input", url}});
        QTRY_COMPARE(shell.backend().state().value("tabs").toList().size(), 3);
        auto* root = shell.quick().rootObject();
        auto original = shell.backend().state().value("active_tab");
        QVERIFY(QMetaObject::invokeMethod(root, "openTabSwitcher", Q_ARG(QVariant, false)));
        QTRY_VERIFY(shell.backend().state().value("active_tab") != original);
        auto selected = shell.backend().state().value("active_tab");
        QVERIFY(root->property("panel").toString().isEmpty());
        QTest::keyRelease(&shell.quick(), Qt::Key_Control);
        QCOMPARE(shell.backend().state().value("active_tab"), selected);
        QVERIFY(QMetaObject::invokeMethod(root, "openTabSwitcher", Q_ARG(QVariant, true)));
        QTRY_COMPARE(shell.backend().state().value("active_tab"), original);
        QVERIFY(root->property("panel").toString().isEmpty());
    }
    void addressPreferencesUpdateLive()
    {
        ShellView shell(KYO_CORE_BINARY, {}, false);
        shell.resize(1200, 800);
        shell.show();
        QTRY_VERIFY_WITH_TIMEOUT(shell.backend().ready(), 10000);
        shell.backend().command({ { "type", "navigate" }, { "input", "https://example.org/path?q=1" } });
        auto* root = shell.quick().rootObject();
        QTRY_COMPARE(root->property("displayAddress").toString(), QString("example.org"));
        auto preferences = shell.backend().state().value("preferences").toMap();
        preferences["show_full_url"] = true;
        preferences["address_buttons_always"] = true;
        shell.backend().command({ { "type", "preferences" }, { "preferences", preferences } });
        QTRY_COMPARE(root->property("displayAddress").toString(), QString("https://example.org/path?q=1"));
        auto* address = findVisualItem(root, "addressField");
        QVERIFY(address);
        QTRY_VERIFY(address->property("controlsShown").toBool());
        QVERIFY(shell.backend().error().isEmpty());
    }
    void visibleControlsHoverAcrossSettings()
    {
        ShellView shell(KYO_CORE_BINARY, {}, false);
        shell.resize(1200, 800);
        shell.show();
        QTRY_VERIFY_WITH_TIMEOUT(shell.backend().ready(), 10000);
        auto* root = shell.quick().rootObject();
        QVERIFY(root);
        int hovered = 0;
        auto hoverVisible = [&](auto&& visit, QQuickItem* item) -> void {
            if (!item->isVisible() || !item->isEnabled())
                return;
            if (item->property("hovered").isValid() && item->width() > 0 && item->height() > 0) {
                auto point = item->mapToScene(QPointF(item->width() / 2, item->height() / 2)).toPoint();
                if (shell.quick().rect().contains(point)) {
                    QTest::mouseMove(&shell.quick(), point);
                    ++hovered;
                }
            }
            for (auto* child : item->childItems())
                visit(visit, child);
        };
        hoverVisible(hoverVisible, root);
        root->setProperty("panel", "appearance");
        QObject* settings = nullptr;
        QTRY_VERIFY((settings = root->findChild<QObject*>("settingsPanel")));
        for (auto const& category : {"Appearance", "Tabs & spaces", "Search", "Privacy", "Shortcuts", "About Kyo"}) {
            settings->setProperty("category", category);
            QTest::qWait(20);
            hoverVisible(hoverVisible, root);
        }
        QVERIFY(hovered >= 30);
        QVERIFY(shell.backend().error().isEmpty());
    }
    void collectionMenusEditAndRemoveEntries()
    {
        ShellView shell(KYO_CORE_BINARY, {}, false);
        shell.resize(1200, 800);
        shell.show();
        QTRY_VERIFY_WITH_TIMEOUT(shell.backend().ready(), 10000);
        auto* root = shell.quick().rootObject();
        QVERIFY(root);
        shell.backend().command({ { "type", "navigate" }, { "input", "https://example.com/" } });
        shell.backend().command({ { "type", "engine_update" }, { "id", 2 }, { "url", "https://example.com/" }, { "title", "Fixture page" }, { "loading", false } });
        shell.backend().command({ { "type", "bookmark" } });
        QTRY_COMPARE(shell.backend().state().value("bookmarks").toList().size(), 1);
        root->setProperty("panel", "bookmarks");
        QQuickItem* panel = nullptr;
        QTRY_VERIFY((panel = findVisualItem(root, "collectionPanel-bookmarks")));
        QQuickItem* more = nullptr;
        QTRY_VERIFY((more = findVisualItem(root, "collectionMore-bookmarks-0")));
        auto point = more->mapToScene(QPointF(12, 12)).toPoint();
        QTest::mouseMove(&shell.quick(), point);
        QTest::mouseClick(&shell.quick(), Qt::LeftButton, Qt::NoModifier, point);
        auto* menu = panel->findChild<QObject*>("collectionEntryMenu");
        QVERIFY(menu);
        QTRY_VERIFY(menu->property("visible").toBool());
        QTest::keyClick(&shell.quick(), Qt::Key_Escape);
        QTRY_VERIFY(!menu->property("visible").toBool());
        QCOMPARE(root->property("panel").toString(), QString("bookmarks"));
        auto bookmark = shell.backend().state().value("bookmarks").toList().first().toMap();
        QVERIFY(QMetaObject::invokeMethod(panel, "editEntry", Q_ARG(QVariant, QVariant(bookmark))));
        auto* editor = panel->findChild<QObject*>("bookmarkEditor");
        QVERIFY(editor);
        QTRY_VERIFY(editor->property("visible").toBool());
        auto* title = panel->findChild<QQuickItem*>("bookmarkEditTitle");
        auto* url = panel->findChild<QQuickItem*>("bookmarkEditUrl");
        QVERIFY(title && url);
        title->setProperty("text", "Edited bookmark");
        url->setProperty("text", "https://example.org/docs");
        QTest::qWait(150);
        QDir().mkpath("output/kyo-flow-audit");
        QVERIFY(shell.quick().grab().save("output/kyo-flow-audit/bookmark-editor.png"));
        auto* save = findVisualItem(shell.quick().quickWindow()->contentItem(), "bookmarkSave");
        QVERIFY(save);
        QTest::mouseClick(&shell.quick(), Qt::LeftButton, Qt::NoModifier, save->mapToScene(QPointF(save->width() / 2, 16)).toPoint());
        QTRY_VERIFY(!editor->property("visible").toBool());
        QTRY_COMPARE(shell.backend().state().value("bookmarks").toList().first().toMap().value("title").toString(), QString("Edited bookmark"));
        QCOMPARE(shell.backend().state().value("bookmarks").toList().first().toMap().value("url").toString(), QString("https://example.org/docs"));
        QQuickItem* bookmarkRow = nullptr;
        QTRY_VERIFY((bookmarkRow = findVisualItem(root, "collectionRow-bookmarks-0")));
        auto active = shell.backend().state().value("active_tab");
        QTest::mouseClick(&shell.quick(), Qt::MiddleButton, Qt::NoModifier, bookmarkRow->mapToScene(QPointF(90, 18)).toPoint());
        QTRY_COMPARE(shell.backend().state().value("tabs").toList().size(), 2);
        QCOMPARE(shell.backend().state().value("active_tab"), active);
        QCOMPARE(root->property("panel").toString(), QString("bookmarks"));
        root->setProperty("panel", "history");
        QTRY_VERIFY((panel = findVisualItem(root, "collectionPanel-history")));
        QQuickItem* row = nullptr;
        QTRY_VERIFY((row = findVisualItem(root, "collectionRow-history-0")));
        row->forceActiveFocus(Qt::TabFocusReason);
        QTest::keyClick(&shell.quick(), Qt::Key_Delete);
        QTRY_VERIFY(shell.backend().state().value("history").toList().isEmpty());
        QCOMPARE(shell.backend().state().value("bookmarks").toList().size(), 1);
        QVERIFY(shell.backend().error().isEmpty());
    }
    void commandGoUsesHighlightedTab()
    {
        ShellView shell(KYO_CORE_BINARY, {}, false);
        shell.resize(1200, 800);
        shell.show();
        QTRY_VERIFY_WITH_TIMEOUT(shell.backend().ready(), 10000);
        shell.backend().command({ { "type", "new_tab" }, { "input", "https://target.example/" } });
        QTRY_COMPARE(shell.backend().state().value("tabs").toList().size(), 2);
        auto target = shell.backend().state().value("active_tab");
        shell.backend().command({ { "type", "select_tab" }, { "id", 2 } });
        shell.activateWindow();
        shell.quick().setFocus();
        QTest::qWait(100);
        QTest::keyClick(&shell.quick(), Qt::Key_L, Qt::ControlModifier);
        auto* root = shell.quick().rootObject();
        QTRY_COMPARE(root->property("panel").toString(), QString("command"));
        QQuickItem* input = nullptr;
        QTRY_VERIFY((input = root->findChild<QQuickItem*>("commandInput")));
        QTRY_VERIFY(input->hasActiveFocus());
        QTest::keyClicks(&shell.quick(), "target.example");
        QTRY_VERIFY(!shell.backend().suggestions().isEmpty());
        QTest::keyClick(&shell.quick(), Qt::Key_Down);
        QQuickItem* go = nullptr;
        QTRY_VERIFY((go = findVisualItem(root, "commandGo")));
        QTest::mouseClick(&shell.quick(), Qt::LeftButton, Qt::NoModifier, go->mapToScene(QPointF(15, 15)).toPoint());
        QTRY_COMPARE(shell.backend().state().value("active_tab"), target);
        QCOMPARE(shell.backend().state().value("tabs").toList().size(), 2);
        QVERIFY(shell.backend().error().isEmpty());
    }
    void mouseActionsDoNotKeepFocusRingsOrRedundantHints()
    {
        ShellView shell(KYO_CORE_BINARY, {}, false);
        shell.resize(1200, 800);
        shell.show();
        QTRY_VERIFY_WITH_TIMEOUT(shell.backend().ready(), 10000);
        QTRY_COMPARE_WITH_TIMEOUT(shell.quick().status(), QQuickWidget::Ready, 10000);
        auto* root = shell.quick().rootObject();
        auto* customize = findVisualItem(root, "addSpaceButton");
        QVERIFY(customize);
        QVERIFY(!customize->property("hintEnabled").toBool());
        QCOMPARE(customize->property("focusPolicy").toInt(), int(Qt::TabFocus));
        auto position = customize->mapToScene(QPointF(15, 15)).toPoint();
        QTest::mouseClick(&shell.quick(), Qt::LeftButton, Qt::NoModifier, position);
        QTRY_COMPARE(root->property("panel").toString(), QString("name"));
        QVERIFY(!customize->property("visualFocus").toBool());
        QVERIFY(!customize->hasActiveFocus());
        customize->forceActiveFocus(Qt::TabFocusReason);
        QTRY_VERIFY(customize->property("visualFocus").toBool());
        QVERIFY(shell.backend().error().isEmpty());
    }
    void nativePageMenusStayAboveContent()
    {
        ShellView shell(KYO_CORE_BINARY, {}, false);
        shell.resize(1200, 800);
        auto* page = new QWidget;
        shell.setContent(page);
        shell.show();
        QTRY_VERIFY_WITH_TIMEOUT(shell.backend().ready(), 10000);
        QTRY_COMPARE_WITH_TIMEOUT(shell.quick().status(), QQuickWidget::Ready, 10000);
        QVERIFY(shell.backend().nativeContent());
        auto* root = shell.quick().rootObject();
        QVERIFY(QMetaObject::invokeMethod(root, "openBrowserMenu"));
        auto* menu = root->findChild<QObject*>("browserMenu");
        QVERIFY(menu);
        QTRY_VERIFY(menu->property("visible").toBool());
        QCOMPARE(menu->property("popupType").toInt(), 1);
        QTRY_VERIFY(QGuiApplication::topLevelWindows().size() >= 2);
        QVERIFY(QMetaObject::invokeMethod(menu, "close"));
    }
    void windowControlsHoverIndividually()
    {
        ShellView shell(KYO_CORE_BINARY, {}, false);
        shell.resize(1200, 800);
        shell.show();
        QTRY_VERIFY_WITH_TIMEOUT(shell.backend().ready(), 10000);
        QTRY_COMPARE_WITH_TIMEOUT(shell.quick().status(), QQuickWidget::Ready, 10000);
        auto* scene = shell.quick().quickWindow()->contentItem();
        QTest::qWait(150);
        for (int hovered = 0; hovered < 3; ++hovered) {
            auto* target = findVisualItem(scene, "windowControl-" + QString::number(hovered));
            QVERIFY(target);
            QTest::mouseMove(&shell.quick(), QPoint(600, 400));
            QTest::mouseMove(&shell.quick(), target->mapToScene(QPointF(target->width()/2, target->height()/2)).toPoint());
            QTRY_VERIFY(target->property("hovered").toBool());
            for (int index = 0; index < 3; ++index) {
                auto* button = findVisualItem(scene, "windowControl-" + QString::number(index));
                QVERIFY(button);
                QCOMPARE(button->property("glyphVisible").toBool(), index == hovered);
            }
        }
    }
    void nativeViewportCorners()
    {
        QWidget surface;
        surface.resize(600, 400);
        ShellView::applyViewportMask(&surface, 10);
        QVERIFY(!surface.mask().contains(QPoint(0, 0)));
        QVERIFY(!surface.mask().contains(QPoint(599, 399)));
        QVERIFY(surface.mask().contains(QPoint(300, 200)));
        surface.resize(800, 500);
        ShellView::applyViewportMask(&surface, 10);
        QVERIFY(surface.mask().contains(QPoint(790, 250)));
        ShellView::applyViewportMask(&surface, 0);
        QVERIFY(surface.mask().isEmpty());
    }
    void addressFieldActions()
    {
        ShellView shell(KYO_CORE_BINARY, {}, false);
        shell.resize(1200, 800);
        shell.show();
        QTRY_VERIFY_WITH_TIMEOUT(shell.backend().ready(), 10000);
        QTRY_COMPARE_WITH_TIMEOUT(shell.quick().status(), QQuickWidget::Ready, 10000);
        shell.backend().command({ { "type", "new_tab" }, { "input", "https://example.com/" } });
        auto* root = shell.quick().rootObject();
        QTRY_COMPARE(root->property("activeUrl").toString(), QString("https://example.com/"));
        auto* scene = shell.quick().quickWindow()->contentItem();
        auto* address = findVisualItem(scene, "addressField");
        QVERIFY(address);
        QTest::mouseMove(&shell.quick(), address->mapToScene(QPointF(address->width() / 2, 15)).toPoint());
        QTRY_VERIFY(address->property("controlsShown").toBool());
        auto* bookmark = findVisualItem(scene, "bookmarkAddressButton");
        QVERIFY(bookmark);
        QTRY_VERIFY(bookmark->isVisible());
        QTRY_VERIFY(bookmark->mapToScene(QPointF(12, 12)).x() > address->mapToScene(QPointF(address->width() - 70, 0)).x());
        auto point = bookmark->mapToScene(QPointF(12, 12)).toPoint();
        QTest::mouseClick(&shell.quick(), Qt::LeftButton, Qt::NoModifier, point);
        QTRY_COMPARE(shell.backend().state().value("bookmarks").toList().size(), 1);
        QCOMPARE(root->property("panel").toString(), QString());
        QTest::mouseClick(&shell.quick(), Qt::LeftButton, Qt::NoModifier, point);
        QTRY_VERIFY(shell.backend().state().value("bookmarks").toList().isEmpty());
        auto* more = findVisualItem(scene, "browserMenuButton");
        QVERIFY(more);
        QTest::mouseClick(&shell.quick(), Qt::LeftButton, Qt::NoModifier, more->mapToScene(QPointF(12, 12)).toPoint());
        auto* menu = root->findChild<QObject*>("browserMenu");
        QVERIFY(menu);
        QTRY_VERIFY(menu->property("visible").toBool());
        QCOMPARE(root->property("panel").toString(), QString());
        QTest::keyClick(&shell.quick(), Qt::Key_Escape);
        QTRY_VERIFY(!menu->property("visible").toBool());
        auto* addressText = findVisualItem(scene, "addressText");
        QVERIFY(addressText);
        QTest::mouseClick(&shell.quick(), Qt::LeftButton, Qt::NoModifier, addressText->mapToScene(QPointF(30, 15)).toPoint());
        QTRY_COMPARE(root->property("panel").toString(), QString("command"));
        QVERIFY(shell.backend().error().isEmpty());
    }
    void colorPickerAndSpaceIcons()
    {
#ifdef Q_OS_MACOS
        QSKIP("The native macOS color panel requires a platform interaction test.");
#endif
        ShellView shell(KYO_CORE_BINARY, {}, false);
        shell.resize(1200, 800);
        shell.show();
        QTRY_VERIFY_WITH_TIMEOUT(shell.backend().ready(), 10000);
        QTRY_COMPARE_WITH_TIMEOUT(shell.quick().status(), QQuickWidget::Ready, 10000);
        auto* root = shell.quick().rootObject();
        root->setProperty("panel", "appearance");
        QObject* appearance = nullptr;
        QTRY_VERIFY((appearance = root->findChild<QObject*>("appearancePanel")));
        QVERIFY(QMetaObject::invokeMethod(appearance, "chooseColor", Q_ARG(QVariant, 0)));
        QObject* picker = nullptr;
        QTRY_VERIFY((picker = root->findChild<QObject*>("colorPicker")));
        QTRY_VERIFY(picker->property("visible").toBool());
        auto* scene = shell.quick().quickWindow()->contentItem();
        QQuickItem* hex = nullptr;
        QTRY_VERIFY((hex = findVisualItem(scene, "colorHex")));
        QTest::mouseClick(&shell.quick(), Qt::LeftButton, Qt::NoModifier, hex->mapToScene(QPointF(20, 16)).toPoint());
        QTRY_VERIFY(hex->hasActiveFocus());
        QTest::keyClick(&shell.quick(), Qt::Key_A, Qt::ControlModifier);
        QTest::keyClicks(&shell.quick(), "#aabbcc");
        auto* done = findVisualItem(scene, "colorDone");
        QVERIFY(done);
        QTest::mouseClick(&shell.quick(), Qt::LeftButton, Qt::NoModifier, done->mapToScene(QPointF(30, 15)).toPoint());
        QTRY_VERIFY(!picker->property("visible").toBool());
        auto colors = [&shell] { return shell.backend().state().value("spaces").toList().first().toMap().value("look").toMap().value("colors").toList(); };
        QTRY_COMPARE(colors().first().toString(), QString("#aabbcc"));
        QVERIFY(QMetaObject::invokeMethod(appearance, "chooseColor", Q_ARG(QVariant, 0)));
        QTRY_VERIFY(picker->property("visible").toBool());
        QVERIFY(QMetaObject::invokeMethod(picker, "setColor", Q_ARG(QVariant, "#112233")));
        QVERIFY(QMetaObject::invokeMethod(picker, "close"));
        QCOMPARE(colors().first().toString(), QString("#aabbcc"));
        auto* settings = root->findChild<QObject*>("settingsPanel");
        QVERIFY(settings);
        settings->setProperty("category", "Tabs & spaces");
        QQuickItem* workIcon = nullptr;
        QTRY_VERIFY((workIcon = findVisualItem(scene, "spaceIcon-briefcase")));
        QTest::mouseClick(&shell.quick(), Qt::LeftButton, Qt::NoModifier, workIcon->mapToScene(QPointF(15, 15)).toPoint());
        QTRY_COMPARE(shell.backend().state().value("spaces").toList().first().toMap().value("symbol").toString(), QString("briefcase"));
        QVERIFY(shell.backend().error().isEmpty());
    }
    void commandBarKeyboard()
    {
        ShellView shell(KYO_CORE_BINARY, {}, false);
        shell.resize(1200, 800);
        shell.show();
        QTRY_VERIFY_WITH_TIMEOUT(shell.backend().ready(), 10000);
        QTRY_COMPARE_WITH_TIMEOUT(shell.quick().status(), QQuickWidget::Ready, 10000);
        auto* root = shell.quick().rootObject();
        QVERIFY(root);
        for (int i = 0; i < 15; ++i)
            shell.backend().command({ { "type", "new_tab" }, { "input", QString("https://keyboard%1.example/").arg(i) } });
        QTRY_COMPARE(shell.backend().state().value("tabs").toList().size(), 16);
        auto first = shell.backend().state().value("tabs").toList().at(1).toMap().value("id");
        shell.quick().setFocus();
        QTest::keyClick(&shell.quick(), Qt::Key_L, Qt::ControlModifier);
        QTRY_COMPARE(root->property("panel").toString(), QString("command"));
        QQuickItem* input = nullptr;
        QTRY_VERIFY((input = root->findChild<QQuickItem*>("commandInput")));
        QTRY_VERIFY(input->hasActiveFocus());
        QTest::keyClicks(&shell.quick(), "keyboard");
        QTRY_VERIFY(shell.backend().suggestions().size() >= 12);
        auto suggestions = shell.backend().suggestions();
        shell.backend().command({ { "type", "engine_update" }, { "id", first }, { "url", "https://keyboard0.example/" }, { "title", "Background update" }, { "loading", false } });
        QTRY_COMPARE(shell.backend().state().value("tabs").toList().at(1).toMap().value("title").toString(), QString("Background update"));
        QCOMPARE(shell.backend().suggestions(), suggestions);
        auto* bar = root->findChild<QQuickItem*>("commandBar");
        QVERIFY(bar);
        QCOMPARE(bar->property("selectedRow").toInt(), -1);
        for (int i = 0; i < 15; ++i)
            QTest::keyClick(&shell.quick(), Qt::Key_Down);
        QCOMPARE(bar->property("selectedRow").toInt(), shell.backend().suggestions().size() - 1);
        for (int i = 0; i < 15; ++i)
            QTest::keyClick(&shell.quick(), Qt::Key_Up);
        QCOMPARE(bar->property("selectedRow").toInt(), -1);
        QTest::keyClick(&shell.quick(), Qt::Key_Down);
        QTest::keyClick(&shell.quick(), Qt::Key_Return);
        QTRY_COMPARE(shell.backend().state().value("active_tab"), first);
        QTRY_COMPARE(root->property("panel").toString(), QString());
        // Return without choosing a suggestion navigates using exactly the input.
        QTest::keyClick(&shell.quick(), Qt::Key_L, Qt::ControlModifier);
        QTRY_COMPARE(root->property("panel").toString(), QString("command"));
        QTRY_VERIFY((input = root->findChild<QQuickItem*>("commandInput")));
        QTRY_VERIFY(input->hasActiveFocus());
        QTest::keyClicks(&shell.quick(), "https://typed.example/path");
        QTest::keyClick(&shell.quick(), Qt::Key_Return);
        QTRY_COMPARE(root->property("activeUrl").toString(), QString("https://typed.example/path"));
        QVERIFY(shell.backend().error().isEmpty());
    }
    void folderRenameDialog()
    {
        ShellView shell(KYO_CORE_BINARY, {}, false);
        shell.resize(1200, 800);
        shell.show();
        QTRY_VERIFY_WITH_TIMEOUT(shell.backend().ready(), 10000);
        QTRY_COMPARE_WITH_TIMEOUT(shell.quick().status(), QQuickWidget::Ready, 10000);
        auto* root = shell.quick().rootObject();
        shell.backend().command({ { "type", "new_folder" }, { "name", "Reading" } });
        QTRY_COMPARE(shell.backend().state().value("folders").toList().size(), 1);
        auto id = shell.backend().state().value("folders").toList().first().toMap().value("id");
        QVERIFY(QMetaObject::invokeMethod(root, "askName", Q_ARG(QVariant, "rename_folder"), Q_ARG(QVariant, id), Q_ARG(QVariant, "Reading")));
        QQuickItem* input = nullptr;
        QTRY_VERIFY((input = root->findChild<QQuickItem*>("nameInput")));
        QTRY_VERIFY(input->hasActiveFocus());
        QCOMPARE(input->property("text").toString(), QString("Reading"));
        QTest::keyClicks(&shell.quick(), "Research");
        QTest::keyClick(&shell.quick(), Qt::Key_Return);
        QTRY_COMPARE(shell.backend().state().value("folders").toList().first().toMap().value("name").toString(), QString("Research"));
        QTRY_COMPARE(root->property("panel").toString(), QString());
        QVERIFY(shell.backend().error().isEmpty());
    }
    void tabIconsRemainLocalRasterImages()
    {
        ShellView shell(KYO_CORE_BINARY, {}, false);
        shell.resize(1200, 800);
        shell.show();
        QTRY_VERIFY_WITH_TIMEOUT(shell.backend().ready(), 10000);
        QTRY_COMPARE_WITH_TIMEOUT(shell.quick().status(), QQuickWidget::Ready, 10000);
        QImage raster(32, 32, QImage::Format_ARGB32_Premultiplied);
        raster.fill(Qt::red);
        auto icon = QIcon(QPixmap::fromImage(raster));
        shell.setTabIcon(2, icon);
        QVERIFY(shell.backend().icons().contains("2"));
        auto revision = shell.backend().icons().value("2");
        shell.setTabIcon(2, icon);
        QCOMPARE(shell.backend().icons().value("2"), revision);
        auto* provider = static_cast<QQuickImageProvider*>(shell.quick().engine()->imageProvider("tab-icons"));
        QVERIFY(provider);
        QSize original;
        auto decoded = provider->requestImage("2?v=1", &original, QSize(4096, 4096));
        QCOMPARE(original, QSize(32, 32));
        QCOMPARE(decoded.size(), QSize(128, 128));
        QCOMPARE(decoded.pixelColor(64, 64), QColor(Qt::red));
        QVERIFY(provider->requestImage("file:///etc/passwd", nullptr, {}).isNull());
        QVERIFY(provider->requestImage("https://example.com/icon.svg", nullptr, {}).isNull());
        // A cached favicon remains useful while its page is sleeping.
        auto* root = shell.quick().rootObject();
        auto* row = findVisualItem(root, "tabRow-2");
        QVERIFY(row);
        auto sleepingTab = shell.backend().state().value("tabs").toList().first().toMap();
        sleepingTab["sleeping"] = true;
        row->setProperty("tab", sleepingTab);
        auto* displayedIcon = findVisualItem(root, "tabIcon-2");
        QVERIFY(displayedIcon);
        QTRY_VERIFY(displayedIcon->property("source").toUrl().toString().startsWith("image://tab-icons/2"));
        shell.setTabIcon(2, {});
        QVERIFY(!shell.backend().icons().contains("2"));
        QVERIFY(provider->requestImage("2", nullptr, {}).isNull());
        QVERIFY(shell.backend().error().isEmpty());
    }
    void draggingTabIntoFolder()
    {
        ShellView shell(KYO_CORE_BINARY, {}, false);
        shell.resize(1200, 800);
        shell.show();
        QTRY_VERIFY_WITH_TIMEOUT(shell.backend().ready(), 10000);
        QTRY_COMPARE_WITH_TIMEOUT(shell.quick().status(), QQuickWidget::Ready, 10000);
        shell.backend().command({ { "type", "new_folder" }, { "name", "Research" } });
        QTRY_COMPARE(shell.backend().state().value("folders").toList().size(), 1);
        auto id = shell.backend().state().value("folders").toList().first().toMap().value("id");
        auto* root = shell.quick().rootObject();
        QQuickItem* zone = nullptr;
        QQuickItem* row = nullptr;
        QTRY_VERIFY((zone = findVisualItem(root, "folderButton-" + id.toString())));
        QTRY_VERIFY((row = findVisualItem(root, "tabRow-2")));
        QTest::qWait(150);
        auto from = row->mapToItem(root, QPointF(row->width() / 2, row->height() / 2)).toPoint();
        auto to = zone->mapToItem(root, QPointF(zone->width() / 2, zone->height() / 2)).toPoint();
        QVERIFY((to - from).manhattanLength() > 12);
        QTest::mousePress(&shell.quick(), Qt::LeftButton, Qt::NoModifier, from);
        QTest::mouseMove(&shell.quick(), (from + to) / 2, 30);
        QTest::mouseMove(&shell.quick(), to, 30);
        QTest::mouseRelease(&shell.quick(), Qt::LeftButton, Qt::NoModifier, to);
        QTRY_COMPARE(shell.backend().state().value("tabs").toList().first().toMap().value("folder"), id);
        QVERIFY(shell.backend().state().value("split").toList().isEmpty());
        QVERIFY(shell.backend().error().isEmpty());
    }
    void sidebarHoverAndFooterSurviveMetadataChanges()
    {
        ShellView shell(KYO_CORE_BINARY, {}, false);
        shell.resize(1200, 800);
        shell.show();
        QTRY_VERIFY_WITH_TIMEOUT(shell.backend().ready(), 10000);
        auto* root = shell.quick().rootObject();
        auto id = shell.backend().state().value("active_tab").toULongLong();
        auto space = shell.backend().state().value("active_space").toULongLong();
        QQuickItem* title = nullptr;
        QQuickItem* row = nullptr;
        QQuickItem* footer = nullptr;
        QTRY_VERIFY((title = findVisualItem(root, QString("tabTitle-%1").arg(id))));
        QTRY_VERIFY((row = findVisualItem(root, QString("tabRow-%1").arg(id))));
        QTRY_VERIFY((footer = findVisualItem(root, QString("spaceSwitch-%1").arg(space))));
        QPointer<QQuickItem> originalFooter(footer);
        QTest::mouseMove(&shell.quick(), QPoint(700, 400));
        QTest::qWait(150);
        auto restingWidth = title->width();
        QTest::mouseMove(&shell.quick(), row->mapToScene(QPointF(60, row->height()/2)).toPoint());
        QTest::qWait(150);
        QCOMPARE(title->width(), restingWidth);
        for (int i = 0; i < 5; ++i) {
            shell.backend().command({{"type", "engine_update"}, {"id", QVariant::fromValue(id)}, {"url", "https://sidebar.example/"}, {"title", QString("Sidebar title %1").arg(i)}, {"loading", false}});
            QTest::qWait(30);
        }
        QVERIFY(originalFooter);
        QCOMPARE(findVisualItem(root, QString("spaceSwitch-%1").arg(space)), originalFooter.data());
    }
    void historySiteFilterAndSettingsDestination()
    {
        ShellView shell(KYO_CORE_BINARY, {}, false);
        shell.resize(1200, 800);
        shell.show();
        QTRY_VERIFY_WITH_TIMEOUT(shell.backend().ready(), 10000);
        auto id = shell.backend().state().value("active_tab").toULongLong();
        for (auto const& url : {"https://example.com/one", "https://example.com/two", "https://example.com.evil.test/"})
            shell.backend().command({{"type", "engine_update"}, {"id", QVariant::fromValue(id)}, {"url", url}, {"title", url}, {"loading", false}});
        QTRY_COMPARE(shell.backend().state().value("history").toList().size(), 3);
        auto* root = shell.quick().rootObject();
        root->setProperty("panel", "history");
        QQuickItem* panel = nullptr;
        QQuickItem* list = nullptr;
        QTRY_VERIFY((panel = findVisualItem(root, "collectionPanel-history")));
        QTRY_VERIFY((list = findVisualItem(root, "collectionList-history")));
        QTRY_COMPARE(list->property("count").toInt(), 3);
        QVERIFY(QMetaObject::invokeMethod(panel, "moreFromSite", Q_ARG(QVariant, QVariant("https://EXAMPLE.com/other"))));
        QTRY_COMPARE(list->property("count").toInt(), 2);
        QCOMPARE(panel->property("historyHost").toString(), QString("example.com"));
        panel->setProperty("historyHost", "");
        QTRY_COMPARE(list->property("count").toInt(), 3);
        QVERIFY(QMetaObject::invokeMethod(root, "openSettingsCategory", Q_ARG(QVariant, QVariant("shortcuts"))));
        QQuickItem* settings = nullptr;
        QTRY_VERIFY((settings = findVisualItem(root, "settingsPanel")));
        QCOMPARE(settings->property("category").toString(), QString("shortcuts"));
        QVERIFY(QMetaObject::invokeMethod(root, "openSettingsCategory", Q_ARG(QVariant, QVariant("appearance"))));
        QTRY_COMPARE(settings->property("category").toString(), QString("appearance"));
        auto* button = findVisualItem(root, "settingsCategory-appearance");
        auto* label = findVisualItem(root, "settingsCategoryLabel-appearance");
        QVERIFY(button && label);
        auto center = label->mapToItem(button, QPointF(0, label->height()/2)).y();
        QVERIFY(qAbs(center - button->height()/2) < 1);
    }
    void rapidSidebarAndCommandCyclesRemainResponsive()
    {
        ShellView shell(KYO_CORE_BINARY, {}, false);
        shell.resize(1200, 800);
        shell.show();
        shell.activateWindow();
        shell.quick().setFocus();
        QTRY_VERIFY_WITH_TIMEOUT(shell.backend().ready(), 10000);
        auto* root = shell.quick().rootObject();
        bool initial = shell.backend().state().value("preferences").toMap().value("sidebar_visible").toBool();
        QSignalSpy changes(&shell.backend(), &ShellBackend::stateChanged);
        for (int i = 0; i < 151; ++i) shell.backend().command({{"type", "toggle_sidebar"}});
        QTRY_COMPARE_WITH_TIMEOUT(shell.backend().state().value("preferences").toMap().value("sidebar_visible").toBool(), !initial, 10000);
        for (int i = 0; i < 50; ++i) {
            QVERIFY(QMetaObject::invokeMethod(root, "openNewTabCommand"));
            root->setProperty("panel", "");
        }
        QVERIFY(QMetaObject::invokeMethod(root, "openNewTabCommand"));
        QQuickItem* focused = nullptr;
        QTRY_VERIFY((focused = shell.quick().quickWindow()->activeFocusItem()) && focused->objectName() == "commandInput");
        root->setProperty("panel", "");
        shell.backend().command({{"type", "new_tab"}, {"input", "https://after-burst.example/"}});
        QTRY_COMPARE(root->property("activeUrl").toString(), QString("https://after-burst.example/"));
        QVERIFY(shell.backend().error().isEmpty());
        QVERIFY(changes.count() > 0);
    }
    void commandPaletteExecutesLocallyAndUnknownCommandsDoNotNavigate()
    {
        ShellView shell(KYO_CORE_BINARY, {}, false);
        shell.resize(1200, 800);
        shell.show();
        shell.activateWindow();
        shell.quick().setFocus();
        QTRY_VERIFY_WITH_TIMEOUT(shell.backend().ready(), 10000);
        auto* root = shell.quick().rootObject();
        auto initialTabs = shell.backend().state().value("tabs").toList().size();
        auto initialUrl = root->property("activeUrl").toString();
        QVERIFY(QMetaObject::invokeMethod(root, "openCommandPalette"));
        QQuickItem* input = nullptr;
        QTRY_VERIFY((input = shell.quick().quickWindow()->activeFocusItem()) && input->objectName() == "commandInput");
        QTest::keyClicks(&shell.quick(), "> settings");
        QTest::keyClick(&shell.quick(), Qt::Key_Return);
        QTRY_COMPARE(root->property("panel").toString(), QString("appearance"));
        QCOMPARE(shell.backend().state().value("tabs").toList().size(), initialTabs);
        QCOMPARE(root->property("activeUrl").toString(), initialUrl);
        root->setProperty("panel", "");
        QVERIFY(QMetaObject::invokeMethod(root, "openCommandPalette"));
        QTRY_VERIFY((input = shell.quick().quickWindow()->activeFocusItem()) && input->objectName() == "commandInput");
        QTest::keyClicks(&shell.quick(), "> non-existing-command");
        QTest::keyClick(&shell.quick(), Qt::Key_Return);
        QTRY_COMPARE(shell.backend().suggestionsQuery(), QString("> non-existing-command"));
        QVERIFY(shell.backend().suggestions().isEmpty());
        QCOMPARE(root->property("panel").toString(), QString("command"));
        QCOMPARE(shell.backend().state().value("tabs").toList().size(), initialTabs);
        QDir().mkpath("output/kyo-command-history-flow");
        QVERIFY(shell.quick().grab().save("output/kyo-command-history-flow/unknown-command.png"));
    }
    void bulkHistoryConfirmationAndBackgroundOpening()
    {
        ShellView shell(KYO_CORE_BINARY, {}, false);
        shell.resize(1200, 800);
        shell.show();
        shell.activateWindow();
        shell.quick().setFocus();
        QTRY_VERIFY_WITH_TIMEOUT(shell.backend().ready(), 10000);
        auto id = shell.backend().state().value("active_tab").toULongLong();
        for (auto const& url : {"https://one.example/", "https://two.example/", "https://three.example/"})
            shell.backend().command({{"type", "engine_update"}, {"id", QVariant::fromValue(id)}, {"url", url}, {"title", url}, {"loading", false}});
        QTRY_COMPARE(shell.backend().state().value("history").toList().size(), 3);
        shell.backend().command({{"type", "bookmark"}});
        QTRY_COMPARE(shell.backend().state().value("bookmarks").toList().size(), 1);
        auto* root = shell.quick().rootObject();
        root->setProperty("panel", "history");
        QQuickItem* panel = nullptr;
        QTRY_VERIFY((panel = findVisualItem(root, "collectionPanel-history")));
        panel->setProperty("selecting", true);
        QVERIFY(QMetaObject::invokeMethod(panel, "selectAllShown"));
        QTRY_COMPARE(panel->property("selectedIds").toList().size(), 3);
        QSignalSpy copyEffects(&shell.backend(), &ShellBackend::effect);
        QVERIFY(QMetaObject::invokeMethod(panel, "copySelectedLinks"));
        QTRY_VERIFY(!copyEffects.isEmpty());
        QCOMPARE(copyEffects.last().first().toMap().value("type").toString(), QString("copy_text"));
        QCOMPARE(copyEffects.last().first().toMap().value("value").toString().split('\n').size(), 3);
        QVERIFY(QMetaObject::invokeMethod(panel, "openSelectedNow"));
        QTRY_COMPARE(shell.backend().state().value("tabs").toList().size(), 4);
        QCOMPARE(shell.backend().state().value("active_tab").toULongLong(), id);
        QCOMPARE(root->property("panel").toString(), QString("history"));
        QVERIFY(QMetaObject::invokeMethod(panel, "requestRemoveSelected"));
        auto* confirmation = panel->findChild<QObject*>("historySelectionConfirmation");
        QVERIFY(confirmation);
        QTRY_VERIFY(confirmation->property("visible").toBool());
        QTest::qWait(150);
        QDir().mkpath("output/kyo-command-history-flow");
        QVERIFY(shell.quick().grab().save("output/kyo-command-history-flow/history-confirmation.png"));
        QTest::keyClick(&shell.quick(), Qt::Key_Escape);
        QTRY_VERIFY(!confirmation->property("visible").toBool());
        QCOMPARE(root->property("panel").toString(), QString("history"));
        QCOMPARE(shell.backend().state().value("history").toList().size(), 3);
        QVERIFY(QMetaObject::invokeMethod(panel, "requestRemoveSelected"));
        QTRY_VERIFY(confirmation->property("visible").toBool());
        QTest::qWait(100);
        auto* accept = findVisualItem(root, "confirmationAccept");
        QVERIFY(accept);
        QTest::mouseClick(&shell.quick(), Qt::LeftButton, Qt::NoModifier, accept->mapToScene(QPointF(accept->width()/2, accept->height()/2)).toPoint());
        QTRY_VERIFY(shell.backend().state().value("history").toList().isEmpty());
        QCOMPARE(shell.backend().state().value("tabs").toList().size(), 4);
        QCOMPARE(shell.backend().state().value("bookmarks").toList().size(), 1);
        QVERIFY(shell.backend().error().isEmpty());
    }
    void staleQueriesCannotReplaceCurrentResults()
    {
        ShellBackend backend(KYO_CORE_BINARY, {}, false);
        QTRY_VERIFY_WITH_TIMEOUT(backend.ready(), 10000);
        for (int i = 0; i < 30; ++i) backend.command({{"type", "query"}, {"text", QString("> no-match-%1").arg(i)}});
        backend.command({{"type", "query"}, {"text", "> history"}});
        QTRY_COMPARE(backend.suggestionsQuery(), QString("> history"));
        QVERIFY(!backend.suggestions().isEmpty());
        QCOMPARE(backend.suggestions().first().toMap().value("action").toString(), QString("history"));
    }
    void settingsNavigationTruncatesForwardBranch()
    {
        ShellView shell(KYO_CORE_BINARY, {}, false);
        shell.resize(1200, 800);
        shell.show();
        shell.activateWindow();
        shell.quick().setFocus();
        QTRY_VERIFY_WITH_TIMEOUT(shell.backend().ready(), 10000);
        auto* root = shell.quick().rootObject();
        root->setProperty("panel", "appearance");
        QQuickItem* settings = nullptr;
        QTRY_VERIFY((settings = findVisualItem(root, "settingsPanel")));
        settings->setProperty("category", "privacy");
        settings->setProperty("category", "tabs");
        QVERIFY(settings->property("canGoBack").toBool());
        QTest::keyClick(&shell.quick(), Qt::Key_Left, Qt::AltModifier);
        QTRY_COMPARE(settings->property("category").toString(), QString("privacy"));
        QVERIFY(settings->property("canGoForward").toBool());
        QTest::keyClick(&shell.quick(), Qt::Key_Right, Qt::AltModifier);
        QTRY_COMPARE(settings->property("category").toString(), QString("tabs"));
        QVERIFY(QMetaObject::invokeMethod(settings, "navigateHistory", Q_ARG(QVariant, QVariant(false))));
        settings->setProperty("category", "search");
        QVERIFY(!settings->property("canGoForward").toBool());
        QCOMPARE(settings->property("visits").toList(), QVariantList({"appearance", "privacy", "search"}));
    }
    void controlsAndKeyboard()
    {
        ShellView shell(KYO_CORE_BINARY, {}, false);
        shell.resize(1200, 800);
        shell.show();
        QTRY_VERIFY_WITH_TIMEOUT(shell.backend().ready(), 10000);
        QTRY_COMPARE_WITH_TIMEOUT(shell.quick().status(), QQuickWidget::Ready, 10000);
        auto root = shell.quick().rootObject();
        QVERIFY(root);
        auto iconUrl = shell.quick().source().resolved(QUrl("icons/search.svg"));
        QImageReader icon(iconUrl.isLocalFile() ? iconUrl.toLocalFile() : ":" + iconUrl.path());
        QVERIFY2(!icon.read().isNull(), qPrintable(icon.errorString()));
        QCOMPARE(shell.backend().state().value("tabs").toList().size(), 1);
        auto button = root->findChild<QQuickItem*>("newTabButton");
        QVERIFY(button);
        QTRY_VERIFY(button->width() > 0 && button->height() > 0);
        shell.activateWindow();
        shell.quick().setFocus();
        QTest::qWait(150);
        auto center = button->mapToItem(root, QPointF(button->width() / 2, button->height() / 2)).toPoint();
        QTest::mouseClick(&shell.quick(), Qt::LeftButton, Qt::NoModifier, center);
        QTRY_COMPARE(shell.backend().state().value("tabs").toList().size(), 1);
        shell.backend().command({ { "type", "navigate" }, { "input", "https://example.com/" } });
        QTRY_COMPARE(root->property("activeUrl").toString(), QString("https://example.com/"));
        QTest::keyClick(&shell.quick(), Qt::Key_Escape);
        QTRY_COMPARE(root->property("panel").toString(), QString());
        QTest::mouseClick(&shell.quick(), Qt::LeftButton, Qt::NoModifier, center);
        QTRY_COMPARE(root->property("panel").toString(), QString("command"));
        QCOMPARE(shell.backend().state().value("tabs").toList().size(), 1);
        // A just-closed Popup can remain in the logical tree until deferred deletion.
        // Assert against the actual active field rather than finding that stale item.
        QQuickItem* commandInput = nullptr;
        QTRY_VERIFY((commandInput = shell.quick().quickWindow()->activeFocusItem())
            && commandInput->objectName() == "commandInput");
        QTest::keyClicks(&shell.quick(), "https://example.org/");
        QTest::keyClick(&shell.quick(), Qt::Key_Return);
        QTRY_COMPARE(shell.backend().state().value("tabs").toList().size(), 2);
        QTRY_COMPARE(root->property("activeUrl").toString(), QString("https://example.org/"));
        shell.quick().setFocus();
        QTest::keyClick(&shell.quick(), Qt::Key_L, Qt::ControlModifier);
        QTRY_COMPARE(root->property("panel").toString(), QString("command"));
        QTest::keyClick(&shell.quick(), Qt::Key_Escape);
        QTRY_COMPARE(root->property("panel").toString(), QString());
        shell.quick().setFocus();
        QTest::keyClick(&shell.quick(), Qt::Key_Comma, Qt::ControlModifier);
        QTRY_COMPARE(root->property("panel").toString(), QString("appearance"));
        auto appearance = root->findChild<QObject*>("appearancePanel");
        QVERIFY(appearance);
        QVERIFY(appearance->property("shell").value<QObject*>() == root);
        root->setProperty("panel", "");
        auto preferences = shell.backend().state().value("preferences").toMap();
        preferences["tab_layout"] = "horizontal";
        shell.backend().command({ { "type", "preferences" }, { "preferences", preferences } });
        QTRY_VERIFY(root->property("horizontalTabs").toBool());
        QCOMPARE(root->property("sidebarWidth").toInt(), 0);
        preferences["tab_layout"] = "vertical";
        shell.backend().command({ { "type", "preferences" }, { "preferences", preferences } });
        QTRY_VERIFY(!root->property("horizontalTabs").toBool());
        shell.resize(720, 520);
        QTest::qWait(100);
        QVERIFY(root->width() <= 720);
        QVERIFY(shell.backend().error().isEmpty());
    }
};
QTEST_MAIN(ShellTest)
#include "uitest.moc"
