#!/bin/bash
# 在 Finder 中双击，或在项目根目录运行 bash OpenXcode.command。
set -u

fail() {
  printf '\n错误：%s\n' "$1" >&2
  if [[ -t 0 ]]; then
    read -r -p "按回车键退出…" _ || true
  fi
  exit 1
}

[[ "$(uname -s)" == Darwin ]] || fail "请在安装了 Xcode 的 Mac 上运行此脚本。"
unset CDPATH
cd -P "$(dirname "$0")" || fail "无法进入脚本所在目录。"
workspace="$PWD/ios/Runner.xcworkspace"
printf '项目目录：%s\n' "$PWD"
for required in pubspec.yaml lib/main.dart ios/Runner.xcodeproj/project.pbxproj \
                ios/Runner.xcodeproj/xcshareddata/xcschemes/Runner.xcscheme \
                ios/Runner.xcworkspace/contents.xcworkspacedata ios/Runner/Info.plist; do
  [[ -s "$required" ]] ||
    fail "缺少文件或文件为空：$PWD/$required。请将完整工程解压到新目录，运行其中的 OpenXcode.command。请勿用局部更新包替换整个 ios 或 Runner.xcodeproj。"
done

echo "[1/4] 检查 Xcode 和 Flutter…"
# Finder 启动的终端可能没有加载 Homebrew 或 Flutter 的 PATH。
export PATH="$PATH:/opt/homebrew/bin:/usr/local/bin"
if ! command -v flutter >/dev/null 2>&1; then
  for bin in "$PWD/.fvm/flutter_sdk/bin" "${FLUTTER_ROOT:-$HOME/flutter}/bin" \
             "$HOME/development/flutter/bin" "$HOME/Developer/flutter/bin" \
             "$HOME/src/flutter/bin" "$HOME/fvm/default/bin"; do
    if [[ -x "$bin/flutter" ]]; then
      export PATH="$bin:$PATH"
      break
    fi
  done
fi
command -v flutter >/dev/null 2>&1 ||
  fail "找不到 Flutter。请安装 Flutter SDK 并将其 bin 目录加入 PATH，再重新运行。"

# 仅对本次运行选择 Xcode，不修改系统的 xcode-select 设置。
developer="${DEVELOPER_DIR:-$(xcode-select -p 2>/dev/null)}"
developer="${developer%/}"
case "$developer" in
  *.app) developer="$developer/Contents/Developer" ;;
esac
if [[ "$developer" != *.app/Contents/Developer || ! -x "$developer/usr/bin/xcodebuild" ]]; then
  developer="/Applications/Xcode.app/Contents/Developer"
fi
[[ -x "$developer/usr/bin/xcodebuild" ]] ||
  fail "找不到完整版 Xcode。请先安装并打开 Xcode 完成首次设置。"
export DEVELOPER_DIR="$developer"
xcrun --sdk iphoneos --show-sdk-path >/dev/null ||
  fail "iOS SDK 不可用。请打开 Xcode 完成首次设置并安装 iOS 平台组件。"

echo "[2/4] 获取 Flutter 依赖…"
flutter pub get || fail "获取依赖失败，请检查上方的网络或 Flutter 版本提示。"

echo "[3/4] 生成本机 iOS Release 配置，准备原生依赖…"
echo "此步骤只生成配置，跳过签名。稍后由 Xcode 为真机签名。"
# 由 Flutter 处理 Swift Package Manager 和需要的 CocoaPods 依赖。
# 仅生成配置，无需提前选择签名团队，也不会构建或安装 App。
flutter build ios --release --config-only --no-codesign --no-pub ||
  fail "iOS 配置失败。请查看上方错误，或运行 flutter doctor -v 检查开发环境。"

echo "[4/4] 正在用 Xcode 打开 Runner.xcworkspace…"
open -a "${developer%/Contents/Developer}" "$workspace" ||
  fail "无法启动 Xcode，请手动打开 $workspace。"
echo "准备完成。请在 Xcode 中选择 Runner 和 iPhone 或 iPad 真机，按 ⌘R 运行 Release 版。首次运行需在 Signing & Capabilities 中选择 Team。"
