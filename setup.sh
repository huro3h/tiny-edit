#!/bin/bash
set -euo pipefail

ROOT="$(cd "$(dirname "$0")" && pwd)"
VERSION="1.0.0"
IDENTIFIER="local.tiny-edit"
BUILT="$ROOT/build/TinyEdit.app"
APP="$HOME/Applications/TinyEdit.app"
COMMAND_DIR="${TE_BIN_DIR:-/opt/homebrew/bin}"
COMMAND="$COMMAND_DIR/te"
COMMAND_SOURCE="$ROOT/bin/te.sh"
IDENTITY="${CODESIGN_IDENTITY:-Local Code Signing}"
LSREGISTER="/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister"
XCODE_DEVELOPER="/Applications/Xcode.app/Contents/Developer"

apply=false
build_only=false
uninstall=false
for arg in "$@"; do
  case "$arg" in
    --apply) apply=true ;;
    --build) build_only=true ;;
    --uninstall) uninstall=true ;;
    *) echo "不明な引数: $arg" >&2; exit 2 ;;
  esac
done

has_identity() { security find-identity -p codesigning | grep -F "\"$IDENTITY\"" >/dev/null; }
quit_app() {
  osascript -e "tell application id \"$IDENTIFIER\" to quit" >/dev/null 2>&1 || true
  for _ in {1..50}; do pgrep -f "$APP/Contents/MacOS/TinyEdit" >/dev/null || break; sleep 0.1; done
}

if $uninstall; then
  echo "削除: $APP"
  echo "削除: $COMMAND(このリポジトリの te.sh を指しているときだけ)"
  $apply || { echo "(ドライラン。実行するには --apply を付ける)"; exit 0; }
  quit_app
  [ -d "$APP" ] && "$LSREGISTER" -u "$APP" >/dev/null 2>&1 || true
  rm -rf "$APP"
  if [ -L "$COMMAND" ] && [ "$(readlink "$COMMAND")" = "$COMMAND_SOURCE" ]; then
    rm -f "$COMMAND"
  fi
  echo "削除しました"
  exit 0
fi

build() {
  if [ -z "${DEVELOPER_DIR:-}" ] && [ -d "$XCODE_DEVELOPER" ]; then
    export DEVELOPER_DIR="$XCODE_DEVELOPER"
  fi
  xcrun --find swiftc >/dev/null 2>&1 || { echo "swiftc が見つかりません。Xcode を入れてください" >&2; exit 1; }
  rm -rf "$BUILT"
  mkdir -p "$BUILT/Contents/MacOS" "$BUILT/Contents/Resources"
  xcrun swiftc -O -target arm64-apple-macos14.0 "$ROOT"/Sources/*.swift -o "$BUILT/Contents/MacOS/TinyEdit"
  sed "s|{{VERSION}}|$VERSION|g" "$ROOT/resources/Info.plist" > "$BUILT/Contents/Info.plist"
  plutil -lint "$BUILT/Contents/Info.plist" >/dev/null

  local iconset="$ROOT/build/TinyEdit.iconset"
  rm -rf "$iconset" && mkdir -p "$iconset"
  for s in 16 32 128 256 512; do
    rsvg-convert -w $s -h $s "$ROOT/resources/icon.svg" -o "$iconset/icon_${s}x${s}.png"
    rsvg-convert -w $((s * 2)) -h $((s * 2)) "$ROOT/resources/icon.svg" -o "$iconset/icon_${s}x${s}@2x.png"
  done
  iconutil -c icns "$iconset" -o "$BUILT/Contents/Resources/TinyEdit.icns"

  if has_identity; then
    codesign --force -s "$IDENTITY" -i "$IDENTIFIER" "$BUILT"
  else
    codesign --force -s - -i "$IDENTIFIER" "$BUILT"
  fi
}

echo "ビルド: $ROOT/Sources → $BUILT"
if has_identity; then
  echo "署名:   証明書「${IDENTITY}」(識別子 $IDENTIFIER)"
else
  echo "署名:   証明書「${IDENTITY}」がないため、アドホック署名"
fi
if $build_only; then
  build
  echo "ビルドしました: $BUILT"
  exit 0
fi
echo "配置:   $APP"
echo "コマンド: $COMMAND → $COMMAND_SOURCE"
$apply || { echo "(ドライラン。実行するには --apply を付ける。ビルドだけなら --build)"; exit 0; }

build

quit_app
mkdir -p "$(dirname "$APP")"
rm -rf "$APP"
ditto "$BUILT" "$APP"
"$LSREGISTER" -f "$APP"

if [ -e "$COMMAND" ] && ! { [ -L "$COMMAND" ] && [ "$(readlink "$COMMAND")" = "$COMMAND_SOURCE" ]; }; then
  echo "注意: $COMMAND は別のファイルなので置き換えません" >&2
else
  mkdir -p "$COMMAND_DIR"
  ln -sfn "$COMMAND_SOURCE" "$COMMAND"
fi

echo "インストールしました: $APP"
echo "ターミナルから開く: te <ファイル>"
