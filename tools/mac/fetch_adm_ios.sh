#!/bin/bash
# Downloads AppLovin's SDK for iOS from artifacts.applovin.com (the file of AppLovin's own Swift package,
# github.com/AppLovin/AppLovin-MAX-Swift-Package) and checks its checksum. Only its headers are needed, to compile src/ios.
# The SDK is AppLovin's: never commit it. A game gets it from CocoaPods.
set -euo pipefail
V=13.7.1; SHA=ab8487cd0506da4d9b48c8f38b8e1186937a1308377973eb252f0f4d6bab30c8
D="$(cd "$(dirname "$0")/../.." && pwd)/source/GMAdMediation_gml/extensions/GMAdMediation/source/third_party/adm_ios"
[ -d "$D/AppLovinSDK.xcframework" ] && { echo "already there"; exit 0; }
T=$(mktemp -d); trap 'rm -rf "$T"' EXIT
curl -fsSL -o "$T/al.zip" "https://artifacts.applovin.com/ios/com/applovin/applovin-sdk/AppLovinSDK-$V.xcframework.zip"
echo "$SHA  $T/al.zip" | shasum -a 256 -c -
mkdir -p "$D"; (cd "$T" && unzip -q al.zip); cp -R "$(find "$T" -maxdepth 4 -name AppLovinSDK.xcframework | head -1)" "$D/"
ls "$D/AppLovinSDK.xcframework"
