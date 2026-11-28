// SPDX-License-Identifier: BSD-2-Clause
#include "ShellBackend.h"
#include "ShellView.h"
#include <QApplication>
#include <QDebug>
#include <QDir>
#include <QElapsedTimer>
#include <QFile>
#include <QFileInfo>
#include <QFontDatabase>
#include <QJsonDocument>
#include <QJsonObject>
#include <QQuickItem>
#include <QQuickWidget>
#include <QQuickWindow>
#include <QSGRendererInterface>
#include <QTimer>
#include <QKeyEvent>
#include <QMouseEvent>
#include <cstdio>
#include <memory>
#include <functional>
#include <vector>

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
    app.setProperty("kyoLiveQml", args.contains("--live-qml"));
    auto constructStart = startup.elapsed();
    ShellView view(qEnvironmentVariable("KYO_CORE_BINARY", KYO_CORE_BINARY), session, args.contains("--private"));
    timings->insert("shell_constructor_ms", startup.elapsed() - constructStart);
    if (args.contains("--media-preview")) {
        QObject::connect(&view.backend(), &ShellBackend::readyChanged, &view, [&view] {
            if (!view.backend().ready()) return;
            view.backend().setNowPlaying({{"title", "Media preview"}, {"artist", "Preview fixture"}, {"playing", true}, {"canPause", true}, {"canPrevious", true}, {"canNext", true}});
            view.backend().setTabAudio(view.backend().state().value("active_tab").toULongLong(), {{"playing", true}, {"muted", false}});
        });
    }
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
            struct CaptureStep { int time; std::function<void()> action; };
            auto steps = std::make_shared<std::vector<CaptureStep>>();
            auto enqueue = [steps](int time, QObject*, std::function<void()> action) {
                steps->push_back({time, std::move(action)});
            };
            enqueue(800, &view, [capture] { capture("01-new-tab"); });
            enqueue(1000, &view, [root] { root->setProperty("panel", "appearance"); });
            enqueue(1400, &view, [capture] { capture("02-customization"); });
            enqueue(1600, &view, [&view] { auto state=view.backend().state(); auto space=state["spaces"].toList().first().toMap(); auto look=space["look"].toMap(); look["mode"]="dark"; view.backend().command({{"type","appearance"},{"look",look}}); });
            enqueue(2000, &view, [capture] { capture("03-customization-dark"); });
            enqueue(2200, &view, [root] { root->setProperty("panel", ""); });
            enqueue(2500, &view, [capture] { capture("04-dark"); });
            enqueue(2700, &view, [root] {root->setProperty("commandText","");root->setProperty("panel","command"); });
            enqueue(3100, &view, [capture] { capture("05-command-bar"); });
            enqueue(3300, &view, [root, &view] {root->setProperty("panel","");view.backend().command({{"type","new_space"},{"name","Work"}});view.backend().command({{"type","new_folder"},{"name","Research"}}); });
            enqueue(3500, &view, [&view] {
                view.backend().command({{"type", "space_symbol"}, {"id", view.backend().state().value("active_space")}, {"symbol", "briefcase"}});
            });
            enqueue(3700, &view, [capture] { capture("06-spaces"); });
            enqueue(3900, &view, [&view] {auto preferences=view.backend().state().value("preferences").toMap();preferences["tab_layout"]="horizontal";view.backend().command({{"type","preferences"},{"preferences",preferences}}); });
            enqueue(4300, &view, [capture] { capture("07-horizontal-tabs"); });
            enqueue(4500, &view, [&view] {auto preferences=view.backend().state().value("preferences").toMap();preferences["tab_layout"]="vertical";view.backend().command({{"type","preferences"},{"preferences",preferences}});view.resize(720,520); });
            enqueue(4900, &view, [capture] { capture("08-compact-window"); });
            enqueue(5200,&view,[&view,root]{
                view.resize(1200,800);
                auto look=view.backend().state().value("spaces").toList().last().toMap().value("look").toMap();
                look["mode"]="light";look["toolbar_in_sidebar"]=true;
                view.backend().command({{"type","appearance"},{"look",look}});
                root->setProperty("panel","");
            });
            enqueue(5600,&view,[capture]{capture("09-sidebar-toolbar");});
            enqueue(5800, &view, [root] {
                QVariant result;
                bool invoked = QMetaObject::invokeMethod(root, "openBrowserMenu", Q_RETURN_ARG(QVariant, result));
                fprintf(stderr, "Menu invocation %d, visible %d\n", invoked, result.toBool());
            });
            enqueue(6200,&view,[capture]{capture("10-browser-menu");});
            enqueue(6400,&view,[&view,root]{
                QKeyEvent escape(QEvent::KeyPress,Qt::Key_Escape,Qt::NoModifier);
                QCoreApplication::sendEvent(&view.quick(),&escape);
                root->setProperty("panel","appearance");
            });
            auto category=[root](QString name){if(auto* panel=root->findChild<QObject*>("settingsPanel"))panel->setProperty("category",name);};
            enqueue(6750,&view,[category]{category("tabs");});
            enqueue(7100,&view,[capture]{capture("11-tab-settings");});
            enqueue(7300,&view,[category]{category("privacy");});
            enqueue(7700,&view,[capture]{capture("12-privacy-settings");});
            enqueue(7900,&view,[category]{category("shortcuts");});
            enqueue(8300,&view,[capture]{capture("13-shortcuts");});
            enqueue(8500,&view,[category]{category("about");});
            enqueue(8900,&view,[capture]{capture("14-about");});
            enqueue(9200, &view, [&view, root, category] {
                view.resize(720, 520);
                category("appearance");
            });
            enqueue(9600, &view, [capture] { capture("15-compact-settings"); });
            enqueue(9800, &view, [&view, root] {
                view.resize(1200, 800);
                if (auto* panel = root->findChild<QObject*>("appearancePanel"))
                    QMetaObject::invokeMethod(panel, "chooseColor", Q_ARG(QVariant, 0));
            });
            enqueue(10300, &view, [root, capture] {
                auto* panel = root->findChild<QObject*>("appearancePanel");
                if (!panel || !panel->property("colorPickerVisible").toBool())
                    fprintf(stderr, "Kyo: Color picker did not open.\n");
                capture("16-color-picker");
            });
            enqueue(10600, &view, [root] {
                if (auto* picker = root->findChild<QObject*>("colorPicker"))
                    QMetaObject::invokeMethod(picker, "close");
                root->setProperty("panel", "");
            });
            enqueue(10800, &view, [&view] {
                QPointF point(25, 27);
                QMouseEvent move(QEvent::MouseMove, point, QPointF(view.quick().mapToGlobal(point.toPoint())), Qt::NoButton, Qt::NoButton, Qt::NoModifier);
                QCoreApplication::sendEvent(&view.quick(), &move);
            });
            enqueue(11200, &view, [capture] { capture("17-window-controls-hover"); });
            if (app.arguments().contains("--audit-all-settings")) {
                int tick = 11500;
                int index = 18;
                auto entries = view.backend().presentation().value("categories").toList();
                if (entries.isEmpty()) {
                    fprintf(stderr, "Kyo: Rust presentation catalog was not supplied.\n");
                    app.exit(5);
                    return;
                }
                for (auto mode : {QStringLiteral("light"), QStringLiteral("dark")}) {
                    for (auto const& entry : entries) {
                        auto id = entry.toMap().value("id").toString();
                        enqueue(tick, &view, [&view, root, category, id, mode] {
                            view.resize(1200, 800);
                            auto spaces = view.backend().state().value("spaces").toList();
                            auto look = spaces.last().toMap().value("look").toMap();
                            look["mode"] = mode;
                            view.backend().command({{"type", "appearance"}, {"look", look}});
                            root->setProperty("panel", "appearance");
                            QTimer::singleShot(60, root, [category, id] { category(id); });
                        });
                        auto name = QString("%1-settings-%2-%3").arg(index++, 2, 10, QLatin1Char('0')).arg(mode, id);
                        enqueue(tick + 350, &view, [capture, name] { capture(name); });
                        tick += 450;
                    }
                }
                enqueue(tick, &app, &QApplication::quit);
            } else {
                enqueue(11500, &app, &QApplication::quit);
            }
            // Delays begin after each action completes, so lazy QML compilation
            // cannot collapse several different scenes into one event-loop turn.
            auto* timer = new QTimer(&view);
            timer->setSingleShot(true);
            QObject::connect(timer, &QTimer::timeout, &view, [steps, timer, index = size_t(0)]() mutable {
                auto current = steps->at(index++);
                current.action();
                if (index < steps->size())
                    timer->start(steps->at(index).time - current.time);
                else
                    timer->deleteLater();
            });
            timer->start(steps->front().time);
        };
        QObject::connect(&view.backend(), &ShellBackend::readyChanged, &view, launch);
        QObject::connect(&view.quick(), &QQuickWidget::statusChanged, &view, launch);
        QTimer::singleShot(0, &view, launch);
        QTimer::singleShot(45000, &app, [&app, &view] {qCritical()<<"Capture timeout; status:"<<view.quick().status()<<view.quick().errors()<<view.backend().error();app.exit(1); });
    }
    return app.exec();
}
