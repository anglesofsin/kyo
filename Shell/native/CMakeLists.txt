add_library(kyo-shell STATIC ShellBackend.cpp ShellBackend.h ShellView.cpp ShellView.h VaultBridge.cpp VaultBridge.h)
# A new Git commit only invalidates the build-info translation unit.
set_property(SOURCE ShellBackend.cpp APPEND PROPERTY COMPILE_DEFINITIONS
    "KYO_BUILD_COMMIT=\"${KYO_BUILD_COMMIT}\"")
target_link_libraries(kyo-shell PUBLIC Qt6::Core Qt6::Gui Qt6::Widgets Qt6::Quick Qt6::QuickWidgets Qt6::QuickControls2 Qt6::Svg)
target_include_directories(kyo-shell PUBLIC "${CMAKE_CURRENT_SOURCE_DIR}")
get_target_property(KYO_QT_QML_LIBRARY Qt6::Quick IMPORTED_LOCATION_RELEASE)
if(NOT KYO_QT_QML_LIBRARY)
    get_target_property(KYO_QT_QML_LIBRARY Qt6::Quick IMPORTED_LOCATION)
endif()
get_filename_component(KYO_QT_LIBRARY_DIR "${KYO_QT_QML_LIBRARY}" DIRECTORY)
find_path(KYO_QT_QML_ROOT QtQuick/qmldir HINTS "${KYO_QT_LIBRARY_DIR}/qt-6/qml" "${KYO_QT_LIBRARY_DIR}/../qml" NO_DEFAULT_PATH)
if(NOT KYO_QT_QML_ROOT)
    set(KYO_QT_QML_ROOT "")
endif()
set_property(SOURCE ShellView.cpp APPEND PROPERTY COMPILE_DEFINITIONS "KYO_QML_IMPORT_PATH=\"${KYO_QT_QML_ROOT}\"")


file(GLOB_RECURSE KYO_QML_FILES CONFIGURE_DEPENDS "qml/*.qml" "qml/*.js" "qml/icons/*.svg" "qml/*.png" "qml/fonts/*.ttf")
# Resource URLs are also QML disk-cache keys. A content-derived namespace prevents
# an older installed/build-tree shell from supplying stale cached components.
set_property(DIRECTORY APPEND PROPERTY CMAKE_CONFIGURE_DEPENDS ${KYO_QML_FILES})
set(KYO_RESOURCE_DIGEST "")
foreach(KYO_RESOURCE IN LISTS KYO_QML_FILES)
    file(SHA256 "${KYO_RESOURCE}" KYO_RESOURCE_HASH)
    string(APPEND KYO_RESOURCE_DIGEST "${KYO_RESOURCE_HASH}")
endforeach()
string(SHA256 KYO_RESOURCE_DIGEST "${KYO_RESOURCE_DIGEST}")
string(SUBSTRING "${KYO_RESOURCE_DIGEST}" 0 16 KYO_RESOURCE_VERSION)
set(KYO_RESOURCE_PREFIX "/kyo/${KYO_RESOURCE_VERSION}")
set(KYO_RESOURCE_ROOT "${KYO_RESOURCE_PREFIX}/KyoShell")
set(KYO_QML_SOURCES "")
set(KYO_QML_ASSETS "")
foreach(KYO_RESOURCE IN LISTS KYO_QML_FILES)
    if(KYO_RESOURCE MATCHES "\\.qml$")
        file(RELATIVE_PATH KYO_RESOURCE_ALIAS "${CMAKE_CURRENT_SOURCE_DIR}/qml" "${KYO_RESOURCE}")
        set_source_files_properties("${KYO_RESOURCE}" PROPERTIES QT_RESOURCE_ALIAS "${KYO_RESOURCE_ALIAS}")
        list(APPEND KYO_QML_SOURCES "${KYO_RESOURCE}")
    else()
        list(APPEND KYO_QML_ASSETS "${KYO_RESOURCE}")
    endif()
endforeach()
# Compile QML bytecode and supported bindings at build time. Keep the same
# content-addressed URLs so live-code and compiled-unit caches cannot diverge.
qt_add_qml_module(kyo-shell
    URI KyoShell
    VERSION 1.0
    NO_PLUGIN
    RESOURCE_PREFIX "${KYO_RESOURCE_PREFIX}"
    OUTPUT_DIRECTORY "${CMAKE_CURRENT_BINARY_DIR}/KyoShell"
    IMPORT_PATH "${KYO_QT_QML_ROOT}"
    QML_FILES ${KYO_QML_SOURCES})
# Qt's generated registration and QML cache functions have no prior declarations.
# Suppress this warning only in generated translation units, keeping strict
# declaration checks on the shell and engine sources.
if(CMAKE_CXX_COMPILER_ID MATCHES "GNU|Clang")
    get_target_property(KYO_SHELL_SOURCES kyo-shell SOURCES)
    foreach(KYO_SHELL_SOURCE IN LISTS KYO_SHELL_SOURCES)
        if(KYO_SHELL_SOURCE MATCHES "qmltyperegistrations\\.cpp$|/\\.rcc/qmlcache/.*\\.cpp$")
            set_property(SOURCE "${KYO_SHELL_SOURCE}"
                APPEND PROPERTY COMPILE_OPTIONS -Wno-missing-declarations)
        endif()
    endforeach()
endif()
if(NOT QT_QML_NO_CACHEGEN)
    # Keep the generated cache loader when this backing library is linked statically.
    set_property(SOURCE ShellView.cpp APPEND PROPERTY COMPILE_DEFINITIONS KYO_QML_COMPILED_CACHE)
endif()
qt_add_resources(kyo-shell kyo_shell PREFIX "${KYO_RESOURCE_ROOT}" BASE "qml" FILES ${KYO_QML_ASSETS})
qt_add_resources(kyo-shell kyo_reader PREFIX "/kyo-reader" BASE "reader"
    FILES reader/LICENSE.Apache-2.0 reader/NOTICE)
set_property(SOURCE ShellView.cpp APPEND PROPERTY COMPILE_DEFINITIONS "KYO_QML_RESOURCE_ROOT=\"${KYO_RESOURCE_ROOT}\"")
add_executable(kyo-shell-preview preview.cpp)
target_link_libraries(kyo-shell-preview PRIVATE kyo-shell)
target_compile_definitions(kyo-shell-preview PRIVATE KYO_CORE_BINARY="${KYO_CORE_BINARY}")
add_dependencies(kyo-shell-preview kyo-core-build)


get_target_property(KYO_QT_SVG_LIBRARY Qt6::Svg IMPORTED_LOCATION_RELEASE)
if(NOT KYO_QT_SVG_LIBRARY)
    get_target_property(KYO_QT_SVG_LIBRARY Qt6::Svg IMPORTED_LOCATION)
endif()
get_filename_component(KYO_QT_SVG_LIBRARY_DIR "${KYO_QT_SVG_LIBRARY}" DIRECTORY)
find_path(KYO_QT_SVG_PLUGINS
    NAMES imageformats/libqsvg.so imageformats/libqsvg.dylib imageformats/qsvg.dll
    HINTS "${KYO_QT_SVG_LIBRARY_DIR}/qt-6/plugins" "${KYO_QT_SVG_LIBRARY_DIR}/../plugins"
    NO_DEFAULT_PATH)
if(NOT KYO_QT_SVG_PLUGINS)
    set(KYO_QT_SVG_PLUGINS "")
endif()
set_property(SOURCE ShellView.cpp APPEND PROPERTY COMPILE_DEFINITIONS "KYO_QT_SVG_PLUGIN_PATH=\"${KYO_QT_SVG_PLUGINS}\"")

option(KYO_SHELL_TESTS "Build isolated native shell interaction tests" ${KYO_STANDALONE})
if(KYO_SHELL_TESTS)
    find_package(Qt6 REQUIRED COMPONENTS Test)
    add_executable(kyo-shell-test uitest.cpp)
    target_link_libraries(kyo-shell-test PRIVATE kyo-shell Qt6::Test)
    target_compile_definitions(kyo-shell-test PRIVATE KYO_CORE_BINARY="${KYO_CORE_BINARY}")
    add_dependencies(kyo-shell-test kyo-core-build)
endif()
