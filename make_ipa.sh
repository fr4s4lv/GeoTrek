#!/bin/bash
# Crea GeoTrek.ipa non firmato (LiveContainer lo firma da solo).
set -e
cd "$(dirname "$0")"
rm -rf build Payload GeoTrek.ipa
xcodebuild -project GeoTrek.xcodeproj -target GeoTrek -configuration Release -sdk iphoneos \
  SYMROOT="$PWD/build" CODE_SIGNING_ALLOWED=NO CODE_SIGNING_REQUIRED=NO CODE_SIGN_IDENTITY="" build
mkdir Payload
cp -R build/Release-iphoneos/GeoTrek.app Payload/
zip -qr GeoTrek.ipa Payload
rm -rf Payload
echo "Creato: $PWD/GeoTrek.ipa"
