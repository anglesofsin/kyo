// SPDX-License-Identifier: BSD-2-Clause
#include "ShellBackend.h"
#include "ShellView.h"
#include <QApplication>
#include <QDebug>
#include <QDir>
#include <QElapsedTimer>
#include <QFile>
#include <QFontDatabase>
#include <QJsonDocument>
#include <QJsonObject>
#include <QQuickItem>
#include <QQuickWidget>
#include <QQuickWindow>
#include <QSGRendererInterface>
#include <QTimer>
#include <QKeyEvent>
#include <cstdio>
#include <memory>

int main(int argc, char** argv)
{
    QElapsedTimer startup;
    startup.start();
    QApplication app(argc, argv);
    auto timings = std::make_shared<QJsonObject>();
    timings->insert("application_ms", startup.elapsed());
    timings->insert("scope", "isolated shell preview, without web engine");
    app.setApplicationName("Kyo Shell Preview");
    app.setOrganizationName("KyoDev");
#ifdef Q_OS_MACOS
    app.setFont(QFontDatabase::systemFont(QFontDatabase::GeneralFont));
#else
    app.setFont(QFont("Inter", 10));
#endif
    auto args = app.arguments();
    QString session;
    if (args.contains("--session-file"))
        session = args.value(args.indexOf("--session-file") + 1);
    auto constructStart = startup.elapsed();
    ShellView view(qEnvironmentVariable("KYO_CORE_BINARY", KYO_CORE_BINARY), session, args.contains("--private"));
    timings->insert("shell_constructor_ms", startup.elapsed() - constructStart);
    view.setWindowTitle("Kyo — Shell Preview (no web engine)");
    view.resize(1200, 800);
    view.show();
    view.activateWindow();
    view.quick().setFocus();
    if (args.contains("--capture")) {
        auto directory = args.value(args.indexOf("--capture") + 1);
        QDir().mkpath(directory);
        auto started = std::make_shared<bool>(false);
        auto launch = [&view, directory, &app, started, timings, &startup] {
            if (*started || !view.backend().ready() || view.quick().status() != QQuickWidget::Ready)
                return;
            *started = true;
            timings->insert("ready_ms", startup.elapsed());
            timings->insert("resource", view.quick().source().toString());
            auto root = view.quick().rootObject();
            auto capture = [&view, directory, &app, timings, &startup](QString name) {
                auto image = view.quick().grabFramebuffer();
                auto api = view.quick().quickWindow()->rendererInterface()->graphicsApi();
                fprintf(stderr, "Capture %s: Qt scene graph API %d\n", qPrintable(name), static_cast<int>(api));
                if (!timings->contains("first_capture_ms")) {
                    timings->insert("first_capture_ms", startup.elapsed());
                    timings->insert("graphics_api", static_cast<int>(api));
                    QFile report(directory + "/startup.json");
                    if (!report.open(QIODevice::WriteOnly) || report.write(QJsonDocument(*timings).toJson()) < 0) {
                        fprintf(stderr, "Kyo: Startup timing report could not be written.\n");
                        app.exit(4);
                        return;
                    }
                }
                if (app.arguments().contains("--require-opengl") && api != QSGRendererInterface::OpenGL) {
                    fprintf(stderr, "Expected OpenGL scene graph; refusing fallback capture.\n");
                    app.exit(2);
                    return;
                }
                if (!image.save(directory + "/" + name + ".png")) {
                    fprintf(stderr, "Capture failed: %s\n", qPrintable(name));
                    app.exit(3);
                }
            };
            QTimer::singleShot(800, &view, [capture] { capture("01-new-tab"); });
            QTimer::singleShot(1000, &view, [root] { root->setProperty("panel", "appearance"); });
            QTimer::singleShot(1400, &view, [capture] { capture("02-customization"); });
            QTimer::singleShot(1600, &view, [&view] { auto state=view.backend().state(); auto space=state["spaces"].toList().first().toMap(); auto look=space["look"].toMap(); look["mode"]="dark"; view.backend().command({{"type","appearance"},{"look",look}}); });
            QTimer::singleShot(2000, &view, [capture] { capture("03-customization-dark"); });
            QTimer::singleShot(2200, &view, [root] { root->setProperty("panel", ""); });
            QTimer::singleShot(2500, &view, [capture] { capture("04-dark"); });
            QTimer::singleShot(2700, &view, [root] {root->setProperty("commandText","");root->setProperty("panel","command"); });
            QTimer::singleShot(3100, &view, [capture] { capture("05-command-bar"); });
            QTimer::singleShot(3300, &view, [root, &view] {root->setProperty("panel","");view.backend().command({{"type","new_space"},{"name","Work"}});view.backend().command({{"type","new_folder"},{"name","Research"}}); });
            QTimer::singleShot(3700, &view, [capture] { capture("06-spaces"); });
            QTimer::singleShot(3900, &view, [&view] {auto preferences=view.backend().state().value("preferences").toMap();preferences["tab_layout"]="horizontal";view.backend().command({{"type","preferences"},{"preferences",preferences}}); });
            QTimer::singleShot(4300, &view, [capture] { capture("07-horizontal-tabs"); });
            QTimer::singleShot(4500, &view, [&view] {auto preferences=view.backend().state().value("preferences").toMap();preferences["tab_layout"]="vertical";view.backend().command({{"type","preferences"},{"preferences",preferences}});view.resize(720,520); });
            QTimer::singleShot(4900, &view, [capture] { capture("08-compact-window"); });
            QTimer::singleShot(5200,&view,[&view,root]{
                view.resize(1200,800);
                auto look=view.backend().state().value("spaces").toList().last().toMap().value("look").toMap();
                look["mode"]="light";look["toolbar_in_sidebar"]=true;
                view.backend().command({{"type","appearance"},{"look",look}});
                root->setProperty("panel","");
            });
            QTimer::singleShot(5600,&view,[capture]{capture("09-sidebar-toolbar");});
            QTimer::singleShot(5800, &view, [root] {
                QVariant result;
                bool invoked = QMetaObject::invokeMethod(root, "openBrowserMenu", Q_RETURN_ARG(QVariant, result));
                fprintf(stderr, "Menu invocation %d, visible %d\n", invoked, result.toBool());
            });
            QTimer::singleShot(6200,&view,[capture]{capture("10-browser-menu");});
            QTimer::singleShot(6400,&view,[&view,root]{
                QKeyEvent escape(QEvent::KeyPress,Qt::Key_Escape,Qt::NoModifier);
                QCoreApplication::sendEvent(&view.quick(),&escape);
                root->setProperty("panel","appearance");
            });
            auto category=[root](QString name){if(auto* panel=root->findChild<QObject*>("settingsPanel"))panel->setProperty("category",name);};
            QTimer::singleShot(6750,&view,[category]{category("Tabs & spaces");});
            QTimer::singleShot(7100,&view,[capture]{capture("11-tab-settings");});
            QTimer::singleShot(7300,&view,[category]{category("Privacy");});
            QTimer::singleShot(7700,&view,[capture]{capture("12-privacy-settings");});
            QTimer::singleShot(7900,&view,[category]{category("Shortcuts");});
            QTimer::singleShot(8300,&view,[capture]{capture("13-shortcuts");});
            QTimer::singleShot(8500,&view,[category]{category("About Kyo");});
            QTimer::singleShot(8900,&view,[capture]{capture("14-about");});
            QTimer::singleShot(9200, &app, &QApplication::quit);
        };
        QObject::connect(&view.backend(), &ShellBackend::readyChanged, &view, launch);
        QObject::connect(&view.quick(), &QQuickWidget::statusChanged, &view, launch);
        QTimer::singleShot(0, &view, launch);
        QTimer::singleShot(45000, &app, [&app, &view] {qCritical()<<"Capture timeout; status:"<<view.quick().status()<<view.quick().errors()<<view.backend().error();app.exit(1); });
    }
    return app.exec();
}
