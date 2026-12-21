#!/bin/zsh
set -eu
cd "${0:A:h}/.."
mkdir -p build
xcrun clang -fobjc-arc -c Sources/Bridge.m -o build/Bridge.o
swiftc -enable-bare-slash-regex -import-objc-header Sources/Bridge.h \
  Sources/{Lembayung,Lyrics,Player,TouchLyrics,Overlay,Settings,Spotify}.swift Tests/Smoke.swift build/Bridge.o -o build/smoke
build/smoke "$@"
