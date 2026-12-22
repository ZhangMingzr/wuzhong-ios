#!/bin/bash
# 模拟器排查用：编译模拟器切片 → 装到 iPhone 模拟器 → 直接进经典四人对局 → 截图
set -euo pipefail
cd "$(dirname "$0")"

APP_NAME="五中装备牌"
EXEC_NAME="Wuzhong"
BUNDLE_ID="com.wuzhong.zhuangbeipai"
BUILD_DIR="build-sim"
APP_DIR="$BUILD_DIR/$APP_NAME.app"

echo "== 清理 =="
rm -rf "$BUILD_DIR"
mkdir -p "$APP_DIR"

SDK=$(xcrun --sdk iphonesimulator --show-sdk-path)
echo "== SDK: $SDK =="

echo "== 编译模拟器切片 =="
swiftc \
  -sdk "$SDK" \
  -target arm64-apple-ios13.0-simulator \
  -parse-as-library \
  -module-name Wuzhong \
  -O \
  -o "$APP_DIR/$EXEC_NAME" \
  Sources/*.swift

echo "== 组装 app =="
cp Resources/cards.json "$APP_DIR/"
cp Resources/Icon-60@2x.png "$APP_DIR/" 2>/dev/null || true
cp Resources/Icon-60@3x.png "$APP_DIR/" 2>/dev/null || true
cp Resources/Icon-1024.png "$APP_DIR/" 2>/dev/null || true
cp Resources/Images/*.jpg "$APP_DIR/"
cp Resources/Images/*.png "$APP_DIR/" 2>/dev/null || true
if [ -d Resources/Audio ]; then cp Resources/Audio/*.mp3 "$APP_DIR/" 2>/dev/null || true; fi
cp Resources/*.jpg "$APP_DIR/" 2>/dev/null || true
cp Resources/Info.plist "$APP_DIR/Info.plist"
xcrun ibtool --compile "$APP_DIR/LaunchScreen.storyboardc" Resources/LaunchScreen.storyboard
printf 'APPL????' > "$APP_DIR/PkgInfo"

echo "== 选模拟器 =="
DEVICE_UID=$(xcrun simctl list devices available | grep -E "iPhone" | head -1 | grep -oE '[0-9A-F]{8}-[0-9A-F]{4}-[0-9A-F]{4}-[0-9A-F]{4}-[0-9A-F]{12}')
echo "DEVICE_UID=$DEVICE_UID"
xcrun simctl boot "$DEVICE_UID" || true
xcrun simctl bootstatus "$DEVICE_UID" -b || true
xcrun simctl terminate booted "$BUNDLE_ID" 2>/dev/null || true
xcrun simctl uninstall booted "$BUNDLE_ID" 2>/dev/null || true
xcrun simctl install booted "$APP_DIR"
xcrun simctl spawn booted defaults write "$BUNDLE_ID" wz_sim_battle -string 1
xcrun simctl spawn booted defaults write "$BUNDLE_ID" wz_sim_hand -string 1
xcrun simctl launch --console booted "$BUNDLE_ID" > /tmp/console.log 2>&1 &
LAUNCH_PID=$!
sleep 7
xcrun simctl io booted screenshot /tmp/battle.png
kill $LAUNCH_PID 2>/dev/null || true
echo "== 截图完成 /tmp/battle.png =="
cat /tmp/console.log
