#!/bin/bash
# 将已签名的 Runner.app 或 IPA 安装至连接的 iPhone 真机
# 用法：DEVICE_ID=<UDID> ./scripts/install_ios.sh [ipa_or_app_path]
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
TARGET="${1:-$ROOT_DIR/build/signed_work/Payload/Runner.app}"
DEVICE_ID="${DEVICE_ID:-}"

if [ -z "$DEVICE_ID" ]; then
  echo "未指定 DEVICE_ID 环境变量，请先查询已连接设备："
  xcrun devicectl list devices || true
  echo ""
  echo "用法示例: DEVICE_ID=<你的设备UDID> ./scripts/install_ios.sh /path/to/signed.ipa"
  exit 1
fi

if [ ! -e "$TARGET" ]; then
  echo "未找到待安装产物: $TARGET"
  exit 1
fi

echo "正在向设备 ($DEVICE_ID) 安装应用..."
xcrun devicectl device install app --device "$DEVICE_ID" "$TARGET"
echo "安装成功！"
