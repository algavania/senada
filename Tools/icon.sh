#!/bin/zsh
set -eu
cd "${0:A:h}/.."
mkdir -p build
swiftc Sources/Lembayung.swift Tools/Icon.swift -o build/make-icon
build/make-icon
iconutil -c icns build/Senada.iconset -o Sources/Senada.icns
