#!/usr/bin/env bash
# 构建本下游分支的 WhateverXe（上游 0.8.6 + 补丁 A/B）
# 仅支持 macOS + Xcode Command Line Tools
set -euo pipefail
cd "$(dirname "$0")"

LILU_TAG="v1.7.3"

if ! command -v xcrun >/dev/null 2>&1; then
    echo "错误：需要 macOS 与 Xcode Command Line Tools（xcrun 不可用）" >&2
    exit 1
fi

if [ ! -d MacKernelSDK ]; then
    echo "缺少 MacKernelSDK/，正在获取…"
    git clone --depth 1 https://github.com/acidanthera/MacKernelSDK.git
fi

if [ ! -d Lilu.kext ]; then
    echo "缺少 Lilu.kext/，正在获取 ${LILU_TAG}…"
    tmp="$(mktemp -d)"
    git clone --depth 1 --branch "${LILU_TAG}" https://github.com/acidanthera/Lilu.git "${tmp}/Lilu"
    cp -RL "${tmp}/Lilu/Lilu.kext" .
    rm -rf "${tmp}"
fi

python3 tools/build.py --release
echo
echo "产物：build/WhateverXe.kext"
