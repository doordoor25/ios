#!/bin/bash
# 在 macOS 上编译 JingweiTV 空壳版并导出 IPA。
# 用法：
#   bash build-ipa.sh                 -> 生成未签名 IPA（配合 Sideloadly / AltStore 侧载）
#   TEAM_ID=XXXXXXXXXX bash build-ipa.sh -> 使用自动签名导出 Ad Hoc IPA（需 Xcode 登录 Apple ID）
set -e
cd "$(dirname "$0")"

xcodebuild -resolvePackageDependencies -project JingweiTV.xcodeproj -scheme JingweiTV

xcodebuild -project JingweiTV.xcodeproj \
  -scheme JingweiTV \
  -sdk iphoneos \
  -configuration Release \
  -derivedDataPath build/DerivedData \
  CODE_SIGNING_ALLOWED=NO \
  archive -archivePath build/JingweiTV.xcarchive

mkdir -p build/Payload
rm -rf build/Payload/JingweiTV.app
cp -R build/JingweiTV.xcarchive/Products/Applications/JingweiTV.app build/Payload/
cd build && zip -qry JingweiTV-unsigned.ipa Payload && cd ..
echo "UNSIGNED_IPA=$(pwd)/build/JingweiTV-unsigned.ipa"

if [ -n "$TEAM_ID" ]; then
  cat > build/ExportOptions.plist <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
  <key>method</key><string>ad-hoc</string>
  <key>signingStyle</key><string>automatic</string>
  <key>teamID</key><string>${TEAM_ID}</string>
</dict></plist>
EOF
  xcodebuild -exportArchive \
    -archivePath build/JingweiTV.xcarchive \
    -exportPath build/signed \
    -exportOptionsPlist build/ExportOptions.plist
  echo "SIGNED_IPA=$(pwd)/build/signed/JingweiTV.ipa"
fi
