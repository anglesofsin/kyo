// SPDX-License-Identifier: BSD-2-Clause
#include "EngineSettingsBridge.h"
#include "ShellBackend.h"
#include <LibWebView/PermissionManager.h>
#include <LibWebView/Settings.h>
#include <QDir>
#include <QFileDialog>
#include <QJsonDocument>
#include <QJsonObject>
#include <QPointer>
#include <QRegularExpression>
#include <QUrl>
#include <UI/Qt/Application.h>
#include <UI/Qt/BrowserWindow.h>
#include <UI/Qt/HubConnection.h>
#include <UI/Qt/Tab.h>
#include <UI/Qt/WebContentView.h>

namespace Ladybird {

static String engineString(QString const& value)
{
    auto bytes = value.toUtf8();
    return MUST(String::from_utf8(StringView(bytes.constData(), bytes.size())));
}
static QString qtString(String const& value)
{
    return QString::fromUtf8(value.bytes_as_string_view().characters_without_null_termination(), value.bytes_as_string_view().length());
}
void connectEngineSettings(ShellBackend& backend, BrowserWindow& window)
{
    auto publish = [&backend, &window](QString error = {}) {
        auto& settings = Application::settings();
        auto bytes = settings.serialize_json().serialized().to_byte_string();
        auto snapshot = QJsonDocument::fromJson(QByteArray(bytes.characters(), bytes.length())).object().toVariantMap();
        QStringList languages;
        for (auto const& language : settings.languages())
            languages.append(qtString(language));
        snapshot.insert("languages", languages);
        snapshot.insert("gpc", settings.global_privacy_control() == WebView::GlobalPrivacyControl::Yes);
        snapshot.insert("contentBlocker", settings.content_blocker_enabled());
        snapshot.insert("filterUpdates", settings.filter_list_updates_enabled());
        snapshot.insert("customFilters", qtString(settings.custom_content_blocker_filters()));
        QVariantList lists;
        for (auto const& list : settings.content_blocker_lists())
            lists.append(QVariantMap { { "id", qtString(list.identifier) }, { "name", qtString(list.name) }, { "enabled", list.enabled }, { "builtIn", list.built_in } });
        snapshot.insert("filterLists", lists);
        if (auto* page = window.current_tab(); page && page->is_loaded()) {
            auto blocking = page->view().content_blocking_snapshot();
            snapshot.insert("blockingSite", blocking.site.has_value() ? qtString(*blocking.site) : QString {});
            snapshot.insert("blockingSiteEnabled", blocking.enabled());
            snapshot.insert("blockingCanToggle", blocking.can_toggle());
            snapshot.insert("blockedCount", static_cast<int>(blocking.blocked_resources.size()));
        }
        snapshot.insert("zoom", settings.content_settings().default_zoom_level_factor);
        snapshot.insert("websiteAppearance", static_cast<int>(settings.appearance().website_color_scheme));
        snapshot.insert("downloadDirectory", qtString(settings.download_directory()));
        snapshot.insert("askDownloadPath", settings.ask_download_path());
        snapshot.insert("privateMode", window.is_private() == WebView::IsPrivate::Yes);
        QVariantList permissions;
        for (auto name : Web::Permissions::PERMISSION_NAMES) {
            auto text = Web::Permissions::to_string(name);
            permissions.append(QVariantMap { { "name", QString::fromUtf8(text.characters_without_null_termination(), text.length()) }, { "blocked", settings.permission_policy(name) == WebView::PermissionPolicy::Block } });
        }
        snapshot.insert("permissions", permissions);
        QVariantList sitePermissions;
        if (auto* tab = window.current_tab()) {
            auto origin = tab->view().url().origin().serialize();
            snapshot.insert("siteOrigin", qtString(origin));
            for (auto const& row : tab->view().site_permission_rows()) {
                auto name = Web::Permissions::to_string(row.name);
                sitePermissions.append(QVariantMap { { "name", QString::fromUtf8(name.characters_without_null_termination(), name.length()) }, { "decision", row.decision.has_value() ? static_cast<int>(*row.decision) : -1 } });
            }
        }
        snapshot.insert("sitePermissions", sitePermissions);

        QVariantList engines;
        for (auto const& engine : WebView::builtin_search_engines())
            engines.append(QVariantMap { { "name", qtString(engine.name) }, { "url", qtString(engine.query_url) }, { "custom", false } });
        // Custom engines remain owned and persisted by the engine.
        auto serialized = QJsonDocument::fromJson(QByteArray(bytes.characters(), bytes.length())).object().toVariantMap();
        auto search = serialized.value("searchEngine").toMap();
        for (auto const& entry : search.value("custom").toList()) {
            auto map = entry.toMap();
            map.insert("custom", true);
            engines.append(map);
        }
        snapshot.insert("engines", engines);
        snapshot.insert("selectedEngine", settings.search_engine_settings().engine.has_value() ? qtString(settings.search_engine_settings().engine->name) : QString());
        snapshot.insert("error", error);
        snapshot.insert("available", true);
        backend.setEngineState(snapshot);
    };
    QObject::connect(&backend, &ShellBackend::engineRequest, &window, [&backend, &window, publish](QVariantMap const& request) {
        auto action = request.value("action").toString();
        if (action == "refresh") {
            publish();
            return;
        }
        // Application settings belong to the persistent profile. Never modify them from a private window.
        if (window.is_private() == WebView::IsPrivate::Yes) {
            publish(QObject::tr("Open a regular window to change profile settings."));
            return;
        }
        if (action == "sitePermission" || action == "resetSitePermissions") {
            auto* tab = window.current_tab();
            if (!tab) {
                publish(QObject::tr("No active page"));
                return;
            }
            auto origin = tab->view().url().origin();
            if (action == "resetSitePermissions")
                tab->view().reset_site_permissions(origin);
            else {
                auto bytes = request.value("name").toString().toUtf8();
                auto name = Web::Permissions::permission_name_from_string(StringView(bytes.constData(), bytes.size()));
                int decision = request.value("value").toInt();
                if (!name.has_value() || decision < -1 || decision > 2) {
                    publish(QObject::tr("Invalid permission"));
                    return;
                }
                Optional<WebView::PermissionDecision> choice;
                if (decision >= 0)
                    choice = static_cast<WebView::PermissionDecision>(decision);
                tab->view().set_site_permission(origin, *name, choice);
            }
            publish();
            return;
        }
        if (action == "inspectData" || action == "clearData") {
            auto* tab = window.current_tab();
            if (!tab) {
                publish(QObject::tr("No active page"));
                return;
            }
            QPointer<ShellBackend> guarded = &backend;
            auto state = backend.engineState();
            state.insert("dataBusy", true);
            state.insert("cleared", false);
            state.insert("error", QString());
            backend.setEngineState(state);
            HubConnection::the().manage_browsing_data(tab->view().view_id(), action == "clearData", request.value("cache").toBool(), request.value("history").toBool(), request.value("siteData").toBool(), [guarded, history = request.value("history").toBool()](JsonValue result) {
                if (!guarded)
                    return;
                auto bytes = result.serialized().to_byte_string();
                auto values = QJsonDocument::fromJson(QByteArray(bytes.characters(), bytes.length())).object().toVariantMap();
                auto current = guarded->engineState();
                for (auto it = values.begin(); it != values.end(); ++it)
                    current.insert(it.key(), it.value());
                current.insert("dataBusy", false);
                guarded->setEngineState(current);
                if (history && values.value("cleared").toBool())
                    guarded->command({ { "type", "clear_history" } });
            });
            return;
        }
        auto& settings = Application::settings();
        auto value = request.value("value");
        QString error;
        if (action == "gpc")
            settings.set_global_privacy_control(value.toBool() ? WebView::GlobalPrivacyControl::Yes : WebView::GlobalPrivacyControl::No);
        else if (action == "contentBlocker")
            settings.set_content_blocker_enabled(value.toBool());
        else if (action == "filterUpdates")
            settings.set_filter_list_updates_enabled(value.toBool());
        else if (action == "filterList")
            settings.set_content_blocker_list_enabled(engineString(request.value("id").toString()), value.toBool());
        else if (action == "customFilters") {
            auto text = value.toString();
            if (text.toUtf8().size() > 256 * 1024)
                error = QObject::tr("Custom filters exceed 256 KiB.");
            else settings.set_custom_content_blocker_filters(engineString(text));
        } else if (action == "blockingSite") {
            auto* page = window.current_tab();
            if (page && page->is_loaded()) {
                auto blocking = page->view().content_blocking_snapshot();
                if (blocking.can_toggle()) {
                    auto result = settings.set_content_blocker_enabled_for_site(*blocking.site, value.toBool());
                    if (result.is_error()) error = QObject::tr("Could not update this site's blocking preference.");
                }
            }
        }
        else if (action == "languages") {
            Vector<String> languages;
            for (auto const& item : value.toString().split(',', Qt::SkipEmptyParts)) {
                auto tag = item.trimmed();
                if (!QRegularExpression("^[A-Za-z]{2,8}(-[A-Za-z0-9]{1,8})*$").match(tag).hasMatch()) {
                    error = QObject::tr("Enter comma-separated language tags, for example pt-BR, en.");
                    break;
                }
                languages.append(engineString(tag));
            }
            if (languages.is_empty())
                error = QObject::tr("Add at least one language.");
            if (error.isEmpty())
                settings.set_languages(move(languages));
        } else if (action == "zoom") {
            bool ok = false;
            auto zoom = value.toDouble(&ok);
            if (!ok || zoom < 0.25 || zoom > 5)
                error = QObject::tr("Zoom must be between 25% and 500%.");
            else {
                auto content = settings.content_settings();
                content.default_zoom_level_factor = zoom;
                settings.set_content_settings(move(content));
            }
        } else if (action == "websiteAppearance") {
            auto theme = value.toInt();
            if (theme < 0 || theme > 2)
                error = QObject::tr("Invalid appearance.");
            else {
                auto appearance = settings.appearance();
                appearance.website_color_scheme = static_cast<WebView::ThemePreference>(theme);
                settings.set_appearance(appearance);
            }
        } else if (action == "permission") {
            auto text = request.value("name").toString().toUtf8();
            auto name = Web::Permissions::permission_name_from_string(StringView(text.constData(), text.size()));
            if (!name.has_value())
                error = QObject::tr("Unknown permission.");
            else
                settings.set_permission_policy(*name, value.toBool() ? WebView::PermissionPolicy::Block : WebView::PermissionPolicy::Ask);
        } else if (action == "downloadDirectory") {
            auto path = QFileDialog::getExistingDirectory(&window, QObject::tr("Download folder"), qtString(settings.download_directory()));
            if (!path.isEmpty())
                settings.set_download_preferences(engineString(path), settings.ask_download_path());
        } else if (action == "askDownloadPath")
            settings.set_download_preferences(settings.download_directory(), value.toBool());
        else if (action == "selectEngine" || action == "removeEngine" || action == "saveEngine") {
            auto name = engineString(request.value("name").toString().trimmed());
            auto engine = settings.find_search_engine_by_name(name);
            if (action == "selectEngine" && engine.has_value()) {
                auto search = settings.search_engine_settings();
                search.engine = *engine;
                settings.set_search_engine_settings(move(search));
                auto prefs = backend.state().value("preferences").toMap();
                prefs["search"] = qtString(engine->query_url);
                backend.command({ { "type", "preferences" }, { "preferences", prefs } });
            } else if (action == "removeEngine" && engine.has_value())
                settings.remove_custom_search_engine(*engine);
            else if (action == "saveEngine") {
                auto url = request.value("url").toString().trimmed();
                auto parsed = QUrl(url);
                if (name.is_empty() || !url.contains("{}") || !parsed.isValid() || (parsed.scheme() != "https" && parsed.scheme() != "http") || parsed.host().isEmpty())
                    error = QObject::tr("Provide a name and an HTTP(S) search URL containing {}.");
                else {
                    if (engine.has_value())
                        settings.remove_custom_search_engine(*engine);
                    settings.add_custom_search_engine({ name, engineString(url), {} });
                }
            } else
                error = QObject::tr("Search engine not found.");
        } else
            error = QObject::tr("Unknown engine setting.");
        publish(error);
    });
    publish();
}

}
