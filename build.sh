#!/bin/zsh
set -eu
cd "${0:A:h}"
xcodebuild -project Senada.xcodeproj -scheme Senada -configuration Release \
  -destination 'platform=macOS,arch=arm64' -derivedDataPath "$PWD/build" -quiet build
codesign --verify --strict "$PWD/build/Build/Products/Release/Senada.app"
echo "Built $PWD/build/Build/Products/Release/Senada.app"
