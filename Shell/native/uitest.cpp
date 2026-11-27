// SPDX-License-Identifier: BSD-2-Clause
#include "ShellBackend.h"
#include "ShellView.h"
#include <QApplication>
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

static QQuickItem* findVisualItem(QQuickItem* root, QString const& name)
{
    if (root->objectName() == name)
        return root;
    for (auto* child : root->childItems())
        if (auto* match = findVisualItem(child, name))
            return match;
    return nullptr;
}

class ShellTest : public QObject {
    Q_OBJECT
private slots:
    void mouseActionsDoNotKeepFocusRingsOrRedundantHints()
    {
        ShellView shell(KYO_CORE_BINARY, {}, false);
        shell.resize(1200, 800);
        shell.show();
        QTRY_VERIFY_WITH_TIMEOUT(shell.backend().ready(), 10000);
        QTRY_COMPARE_WITH_TIMEOUT(shell.quick().status(), QQuickWidget::Ready, 10000);
        auto* root = shell.quick().rootObject();
        auto* customize = findVisualItem(root, "customizeButton");
        QVERIFY(customize);
        QVERIFY(!customize->property("hintEnabled").toBool());
        QCOMPARE(customize->property("focusPolicy").toInt(), int(Qt::TabFocus));
        auto position = customize->mapToScene(QPointF(15, 15)).toPoint();
        QTest::mouseClick(&shell.quick(), Qt::LeftButton, Qt::NoModifier, position);
        QTRY_COMPARE(root->property("panel").toString(), QString("appearance"));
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
        for (int hovered = 0; hovered < 3; ++hovered) {
            auto* target = findVisualItem(scene, "windowControl-" + QString::number(hovered));
            QVERIFY(target);
            QTest::mouseMove(&shell.quick(), target->mapToScene(QPointF(7, 7)).toPoint());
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
    void controlsAndKeyboard()
    {
        ShellView shell(KYO_CORE_BINARY, {}, false);
        shell.resize(1200, 800);
        shell.show();
        QTRY_VERIFY_WITH_TIMEOUT(shell.backend().ready(), 10000);
        QTRY_COMPARE_WITH_TIMEOUT(shell.quick().status(), QQuickWidget::Ready, 10000);
        auto root = shell.quick().rootObject();
        QVERIFY(root);
        QImageReader icon(":" + shell.quick().source().resolved(QUrl("icons/search.svg")).path());
        QVERIFY2(!icon.read().isNull(), qPrintable(icon.errorString()));
        QCOMPARE(shell.backend().state().value("tabs").toList().size(), 1);
        auto button = root->findChild<QQuickItem*>("newTabButton");
        QVERIFY(button);
        QTRY_VERIFY(button->width() > 0 && button->height() > 0);
        QTest::qWait(150);
        auto center = button->mapToItem(root, QPointF(button->width() / 2, button->height() / 2)).toPoint();
        QTest::mouseClick(&shell.quick(), Qt::LeftButton, Qt::NoModifier, center);
        QTRY_COMPARE(shell.backend().state().value("tabs").toList().size(), 1);
        shell.backend().command({ { "type", "navigate" }, { "input", "https://example.com/" } });
        QTRY_COMPARE(root->property("activeUrl").toString(), QString("https://example.com/"));
        QTest::mouseClick(&shell.quick(), Qt::LeftButton, Qt::NoModifier, center);
        QTRY_COMPARE(shell.backend().state().value("tabs").toList().size(), 2);
        shell.quick().setFocus();
        QTest::keyClick(&shell.quick(), Qt::Key_L, Qt::ControlModifier);
        QTRY_COMPARE(root->property("panel").toString(), QString("command"));
        QTest::keyClick(&shell.quick(), Qt::Key_Escape);
        QTRY_COMPARE(root->property("panel").toString(), QString());
        auto customize = root->findChild<QQuickItem*>("customizeButton");
        QVERIFY(customize);
        center = customize->mapToItem(root, QPointF(customize->width() / 2, customize->height() / 2)).toPoint();
        QTest::mouseClick(&shell.quick(), Qt::LeftButton, Qt::NoModifier, center);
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
