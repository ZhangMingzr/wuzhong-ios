#!/bin/bash
# 在装有完整 Xcode 的 macOS 上跑：bash build.sh
# 产物：build/wuzhong-ios-0.1.0-unsigned.ipa
set -euo pipefail
cd "$(dirname "$0")"

APP_NAME="五中装备牌"
EXEC_NAME="Wuzhong"
VERSION=1.0
BUNDLE_ID="com.wuzhong.zhuangbeipai"

BUILD_DIR="build"
APP_DIR="$BUILD_DIR/Payload/$APP_NAME.app"

echo "== 清理 =="
rm -rf "$BUILD_DIR"
mkdir -p "$APP_DIR"

SDK_PATH=$(xcrun --sdk iphoneos --show-sdk-path)
SWIFTC=$(xcrun -f swiftc)
echo "== SDK: $SDK_PATH =="
echo "== swiftc: $SWIFTC =="

echo "== 编译 Swift =="
"$SWIFTC" \
  -sdk "$SDK_PATH" \
  -target arm64-apple-ios13.0 \
  -parse-as-library \
  -module-name Wuzhong \
  -O \
  -o "$BUILD_DIR/$EXEC_NAME" \
  Sources/*.swift

echo "== 组装 app =="
cp "$BUILD_DIR/$EXEC_NAME" "$APP_DIR/$EXEC_NAME"
chmod +x "$APP_DIR/$EXEC_NAME"

cp Resources/cards.json "$APP_DIR/cards.json"
cp Resources/Icon-60@2x.png "$APP_DIR/"
cp Resources/Icon-60@3x.png "$APP_DIR/"
cp Resources/Icon-1024.png "$APP_DIR/"
cp Resources/Info.plist "$APP_DIR/Info.plist"

# 启动屏必须编译进包，否则 iOS 会把 App 按 320×480 兼容模式放大（缺失启动屏 = 整屏内容被暴力拉大）
xcrun ibtool --compile "$APP_DIR/LaunchScreen.storyboardc" Resources/LaunchScreen.storyboard
printf 'APPL????' > "$APP_DIR/PkgInfo"

# 牌面贴图放 bundle 根目录，UIImage(named:) 才能直接按 id 取到
cp Resources/Images/*.jpg "$APP_DIR/"
cp Resources/Images/*.png "$APP_DIR/" 2>/dev/null || true
if [ -d Resources/Audio ]; then cp Resources/Audio/*.mp3 "$APP_DIR/"; fi
cp Resources/*.webp "$APP_DIR/" 2>/dev/null || true

echo "== 临时签名 =="
codesign --force --sign - --timestamp=none "$APP_DIR" >/dev/null 2>&1 || codesign --force --sign - "$APP_DIR"

echo "== 打包 ipa =="
cd "$BUILD_DIR"
zip -qry "wuzhong-ios-$VERSION-unsigned.ipa" Payload
cd ..

SIZE=$(du -h "$BUILD_DIR/wuzhong-ios-$VERSION-unsigned.ipa" | cut -f1)
echo "== 完成: build/wuzhong-ios-$VERSION-unsigned.ipa ($SIZE) =="
