{ pkgs ? import <nixpkgs> {} }:
pkgs.mkShell {
  packages = with pkgs; [ cmake ninja pkg-config gcc rustc cargo rustfmt clippy qt6.qtbase qt6.qtdeclarative qt6.qtsvg libGL ];
  QT_QUICK_BACKEND = "software";
}
