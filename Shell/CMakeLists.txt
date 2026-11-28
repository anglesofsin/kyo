cmake_minimum_required(VERSION 3.30)
if(CMAKE_SOURCE_DIR STREQUAL CMAKE_CURRENT_SOURCE_DIR)
    project(KyoShell LANGUAGES CXX)
    set(KYO_STANDALONE ON)
else()
    set(KYO_STANDALONE OFF)
endif()
# Nix development launches need system libraries outside the conventional /usr paths.
# Keep this build-local; installed packages supply their own runtime environment.
if(DEFINED ENV{KYO_NIX_RUNTIME_LIBRARY_PATH})
    file(GENERATE OUTPUT "${CMAKE_BINARY_DIR}/kyo-runtime-library-path"
        CONTENT "$ENV{KYO_NIX_RUNTIME_LIBRARY_PATH}\n")
endif()
if(DEFINED ENV{KYO_NIX_SYSTEM_FFMPEG_LIBAVCODEC})
    file(GENERATE OUTPUT "${CMAKE_BINARY_DIR}/kyo-system-ffmpeg-libavcodec"
        CONTENT "$ENV{KYO_NIX_SYSTEM_FFMPEG_LIBAVCODEC}\n")
endif()
set(CMAKE_CXX_STANDARD 20)
# This shell has no C++ modules; avoid unnecessary Ninja dependency scanning.
set(CMAKE_CXX_SCAN_FOR_MODULES OFF)
set(CMAKE_AUTOMOC ON)
find_package(Qt6 6.10 REQUIRED GLOBAL COMPONENTS Core Gui Widgets Quick QuickWidgets QuickControls2 Svg)
find_program(CARGO_EXECUTABLE cargo REQUIRED)
find_program(RUSTC_EXECUTABLE rustc REQUIRED)
option(KYO_CORE_DEBUG "Build the Rust core incrementally in Debug for local development" OFF)
if(KYO_CORE_DEBUG)
    set(KYO_CARGO_PROFILE_DIR debug)
    set(KYO_CARGO_PROFILE_ARGS "")
else()
    set(KYO_CARGO_PROFILE_DIR release)
    set(KYO_CARGO_PROFILE_ARGS --release)
endif()
set(KYO_CORE_BINARY "${CMAKE_CURRENT_BINARY_DIR}/cargo/${KYO_CARGO_PROFILE_DIR}/kyo-core${CMAKE_EXECUTABLE_SUFFIX}")
file(GLOB_RECURSE KYO_RUST_SOURCES CONFIGURE_DEPENDS "core/src/*.rs")
add_custom_command(OUTPUT "${KYO_CORE_BINARY}"
    COMMAND ${CMAKE_COMMAND} -E env "RUSTC=${RUSTC_EXECUTABLE}" "CARGO_TARGET_DIR=${CMAKE_CURRENT_BINARY_DIR}/cargo" "${CARGO_EXECUTABLE}" build ${KYO_CARGO_PROFILE_ARGS} --locked --manifest-path "${CMAKE_CURRENT_SOURCE_DIR}/core/Cargo.toml"
    DEPENDS ${KYO_RUST_SOURCES} core/Cargo.toml core/Cargo.lock
    VERBATIM)
add_custom_target(kyo-core-build DEPENDS "${KYO_CORE_BINARY}")
if (NOT KYO_STANDALONE)
    set(KYO_CORE_BINARY "${KYO_CORE_BINARY}" PARENT_SCOPE)
endif()
set(KYO_VAULT_BINARY "${CMAKE_CURRENT_BINARY_DIR}/cargo/${KYO_CARGO_PROFILE_DIR}/kyo-vault${CMAKE_EXECUTABLE_SUFFIX}")
file(GLOB_RECURSE KYO_VAULT_SOURCES CONFIGURE_DEPENDS "vault/src/*.rs")
add_custom_command(OUTPUT "${KYO_VAULT_BINARY}"
    COMMAND ${CMAKE_COMMAND} -E env "RUSTC=${RUSTC_EXECUTABLE}" "CARGO_TARGET_DIR=${CMAKE_CURRENT_BINARY_DIR}/cargo" "${CARGO_EXECUTABLE}" build ${KYO_CARGO_PROFILE_ARGS} --locked --manifest-path "${CMAKE_CURRENT_SOURCE_DIR}/vault/Cargo.toml"
    DEPENDS ${KYO_VAULT_SOURCES} vault/Cargo.toml vault/Cargo.lock
    VERBATIM)
add_custom_target(kyo-vault-build DEPENDS "${KYO_VAULT_BINARY}")
add_dependencies(kyo-core-build kyo-vault-build)
if(NOT KYO_STANDALONE)
    install(PROGRAMS "${KYO_VAULT_BINARY}" DESTINATION "${CMAKE_INSTALL_LIBEXECDIR}" COMPONENT ladybird_Runtime)
endif()
execute_process(COMMAND git rev-parse --short HEAD WORKING_DIRECTORY "${CMAKE_CURRENT_SOURCE_DIR}" OUTPUT_VARIABLE KYO_BUILD_COMMIT OUTPUT_STRIP_TRAILING_WHITESPACE ERROR_QUIET)
if(NOT KYO_BUILD_COMMIT)
    set(KYO_BUILD_COMMIT "development")
endif()
add_subdirectory(native)
