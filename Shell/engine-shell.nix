# Full Ladybird/Kyo build environment; use shell.nix for the isolated UI only.
{ pkgs ? import <nixpkgs> {} }:
pkgs.mkShell {
  packages = with pkgs; [
    patchelf cmake ninja gcc perl curl pkg-config autoconf autoconf-archive automake
    libtool nasm zip unzip python3 git gnumake rustup ncurses groff bison flex
    qt6.qtbase qt6.qtpositioning qt6.qtdeclarative qt6.qtsvg
    glib pcre2 libffi libpulseaudio libxcb-wm wayland wayland-scanner
    glslang vulkan-loader libGL libdrm libsysprof-capture
  ];
  shellHook = ''
    # vcpkg uses unwrapped pkg-config and needs the target search path explicitly.
    export PATH="${pkgs.pkg-config-unwrapped}/bin:$PATH"
    export PKG_CONFIG_LIBDIR="$PKG_CONFIG_PATH_FOR_TARGET:$PKG_CONFIG_PATH:${pkgs.libsysprof-capture}/lib/pkgconfig"
    export PKG_CONFIG_PATH="$PKG_CONFIG_LIBDIR"
    # Bundled FFmpeg omits H.264/AAC; Ladybird loads system decoders at runtime.
    export KYO_NIX_RUNTIME_LIBRARY_PATH="${pkgs.lib.makeLibraryPath [ pkgs.stdenv.cc.cc.lib pkgs.libdrm pkgs.ffmpeg.lib ]}"
    export KYO_NIX_SYSTEM_FFMPEG_LIBAVCODEC="${pkgs.ffmpeg.lib}/lib/libavcodec.so"
    export LADYBIRD_SYSTEM_FFMPEG_LIBAVCODEC="$KYO_NIX_SYSTEM_FFMPEG_LIBAVCODEC"
    export LD_LIBRARY_PATH="$KYO_NIX_RUNTIME_LIBRARY_PATH''${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}"
    export VCPKG_KEEP_ENV_VARS="LD_LIBRARY_PATH;PKG_CONFIG_LIBDIR"
  '';
}
