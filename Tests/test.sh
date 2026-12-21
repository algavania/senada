#!/bin/zsh
set -eu
cd "${0:A:h}/.."
mkdir -p build
swiftc -enable-bare-slash-regex Sources/Lyrics.swift Tests/LyricsTest.swift -o build/test
build/test "$@"
