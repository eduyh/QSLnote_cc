#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
SPEC_PATH="$ROOT_DIR/ios/project.yml"
PROJ_PATH="$ROOT_DIR/ios/QSLnoteiOS.xcodeproj"

if [ ! -d "/Applications/Xcode.app" ]; then
    echo "ERROR: /Applications/Xcode.app が見つかりません。"
    echo "App Store から Xcode をインストールしてから再実行してください。"
    exit 1
fi

DEV_DIR="$(xcode-select -p 2>/dev/null || true)"
if [[ "$DEV_DIR" != *"/Xcode.app/"* ]]; then
    echo "==> xcode-select を Xcode.app に切り替えています（管理者パスワードを求められます）..."
    sudo xcode-select -s /Applications/Xcode.app/Contents/Developer
    sudo xcodebuild -license accept || true
fi

if ! command -v xcodegen >/dev/null 2>&1; then
    if command -v brew >/dev/null 2>&1; then
        echo "==> xcodegen を Homebrew でインストールします..."
        brew install xcodegen
    else
        echo "ERROR: xcodegen が見つかりません。Homebrew を入れてから 'brew install xcodegen' を実行してください。"
        exit 1
    fi
fi

echo "==> Generating $PROJ_PATH ..."
xcodegen generate --spec "$SPEC_PATH"

echo ""
echo "==> 完了しました！"
echo "次の手順で実機またはシミュレータにインストールできます:"
echo "  1. open \"$PROJ_PATH\""
echo "  2. Xcode 左のプロジェクト → QSLnoteiOS → Signing & Capabilities"
echo "  3. Team にご自身の Apple ID (Personal Team / 無料) を選択"
echo "  4. iPhone を選択して ▶︎ (⌘R) でビルド・転送"
echo ""
echo "※ 7日ごとの再ビルド時はアプリを削除せずそのまま ⌘R で上書きすればログは消えません。"
