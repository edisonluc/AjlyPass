#!/bin/bash
# 乐寓钥匙（LeYu Key）一键归档并上传 TestFlight / App Store Connect 脚本
# 用法：./scripts/upload_testflight.sh
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT_DIR"

ARCHIVE_PATH="$ROOT_DIR/build/ios/archive/Runner.xcarchive"
EXPORT_DIR="$ROOT_DIR/build/ios/ipa_upload"

echo "1/3 同步 Flutter Release 配置..."
flutter pub get
DART_DEFINE_ARGS=()
if [ -n "${WX_MINI_APP_ID:-}" ]; then
  DART_DEFINE_ARGS+=(--dart-define="WX_MINI_APP_ID=${WX_MINI_APP_ID}")
fi
if [ -n "${APP_ICP_NUMBER:-}" ]; then
  DART_DEFINE_ARGS+=(--dart-define="APP_ICP_NUMBER=${APP_ICP_NUMBER}")
fi
if [ -n "${APP_ICP_URL:-}" ]; then
  DART_DEFINE_ARGS+=(--dart-define="APP_ICP_URL=${APP_ICP_URL}")
fi
if [ -n "${OFFICIAL_SITE_BASE_URL:-}" ]; then
  DART_DEFINE_ARGS+=(--dart-define="OFFICIAL_SITE_BASE_URL=${OFFICIAL_SITE_BASE_URL}")
fi
if [ ${#DART_DEFINE_ARGS[@]} -gt 0 ]; then
  flutter build ios --config-only --release "${DART_DEFINE_ARGS[@]}"
else
  flutter build ios --config-only --release
fi

echo "2/3 执行 Xcode Release 归档（含自动签名更新）..."
rm -rf "$ARCHIVE_PATH" "$EXPORT_DIR"
xcodebuild \
  -workspace ios/Runner.xcworkspace \
  -scheme Runner \
  -configuration Release \
  -sdk iphoneos \
  -destination 'generic/platform=iOS' \
  -archivePath "$ARCHIVE_PATH" \
  -allowProvisioningUpdates \
  archive

echo "3/3 导出并上传构建至 App Store Connect / TestFlight..."
xcodebuild \
  -exportArchive \
  -archivePath "$ARCHIVE_PATH" \
  -exportOptionsPlist ios/ExportOptions.plist \
  -exportPath "$EXPORT_DIR" \
  -allowProvisioningUpdates

echo ""
echo "上传完成！请前往 App Store Connect -> TestFlight 查看构建处理进度。"
