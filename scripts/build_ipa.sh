#!/bin/bash
# 乐寓钥匙（LeYu Key / AjlyPass）iOS 未签名 IPA 打包脚本（需 macOS + Xcode + Flutter）
# 用法：./scripts/build_ipa.sh
# 产物：build/AjlyPass-unsigned.ipa
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT_DIR"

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
  flutter build ipa --release --no-codesign "${DART_DEFINE_ARGS[@]}"
else
  flutter build ipa --release --no-codesign
fi

rm -rf build/ipa_payload build/AjlyPass-unsigned.ipa
mkdir -p build/ipa_payload/Payload
cp -R build/ios/archive/Runner.xcarchive/Products/Applications/Runner.app \
      build/ipa_payload/Payload/
(
  cd build/ipa_payload
  zip -qry ../AjlyPass-unsigned.ipa Payload
)

echo ""
echo "打包完成: build/AjlyPass-unsigned.ipa"
echo "签名安装: 可使用 Sideloadly / AltStore / Xcode 重签后安装至真机。"
