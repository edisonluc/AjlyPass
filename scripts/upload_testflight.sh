#!/bin/bash
# 乐寓钥匙（LeYu Key）一键归档并上传 TestFlight / App Store Connect 脚本
# 用法：
#   常规/海外/TestFlight 构建：./scripts/upload_testflight.sh
#   中国大陆正式上架强校验构建：./scripts/upload_testflight.sh --cn （或设置 CN_RELEASE=1）
set -euo pipefail

CN_MODE="${CN_RELEASE:-0}"
for arg in "$@"; do
  case "$arg" in
    --cn)
      CN_MODE="1"
      ;;
    -h|--help)
      echo "用法: $0 [--cn]"
      echo "  --cn  启用中国大陆上架合规门禁（强制校验 APP_ICP_NUMBER 与 OFFICIAL_SITE_BASE_URL）"
      exit 0
      ;;
    *)
      echo "错误：未知参数 $arg（支持 --cn）" >&2
      exit 1
      ;;
  esac
done

validate_cn_release_env() {
  local icp="${APP_ICP_NUMBER:-}"
  local site="${OFFICIAL_SITE_BASE_URL:-}"

  if [ -z "$icp" ]; then
    echo "错误（大陆上架门禁）：未设置 APP_ICP_NUMBER，禁止打包空备案号构建上传中国大陆区。" >&2
    exit 1
  fi
  if [[ "$icp" != *ICP备* || "$icp" != *A ]]; then
    echo "错误（大陆上架门禁）：APP_ICP_NUMBER（$icp）格式不合法，必须包含 'ICP备' 且以移动应用标识 'A' 结尾（如 粤ICP备2026000000号-1A）。" >&2
    exit 1
  fi
  if [[ "$icp" == *XXXX* || "$icp" == *xxxx* ]]; then
    echo "错误（大陆上架门禁）：APP_ICP_NUMBER（$icp）仍包含占位符 X，请填入管局正式批复编号。" >&2
    exit 1
  fi

  if [ -z "$site" ]; then
    echo "错误（大陆上架门禁）：未设置 OFFICIAL_SITE_BASE_URL，必须注入已备案的官方 HTTPS 站点域名。" >&2
    exit 1
  fi
  local site_lower
  site_lower="$(printf '%s' "$site" | tr '[:upper:]' '[:lower:]')"
  if [[ ! "$site_lower" =~ ^https://[a-z0-9.-]+(:[0-9]+)?/?$ ]]; then
    echo "错误（大陆上架门禁）：OFFICIAL_SITE_BASE_URL（$site）必须为纯 https:// 域名 Origin（无多余路径或参数）。" >&2
    exit 1
  fi
  if [[ "$site_lower" == *example.com* || "$site_lower" == *localhost* ]]; then
    echo "错误（大陆上架门禁）：OFFICIAL_SITE_BASE_URL（$site）包含占位或本地测试域名，请替换为本人实名备案域名。" >&2
    exit 1
  fi
}

if [ "$CN_MODE" = "1" ]; then
  echo "已启用中国大陆上架强制合规校验（--cn / CN_RELEASE=1）..."
  validate_cn_release_env
fi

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
