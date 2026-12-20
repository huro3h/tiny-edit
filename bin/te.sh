#!/bin/bash
set -euo pipefail

if [ $# -eq 0 ]; then
  echo "使い方: te <ファイル>..." >&2
  exit 2
fi

for path in "$@"; do
  if [ -d "$path" ]; then
    echo "te: フォルダは開けません: $path" >&2
    exit 1
  fi
  [ -e "$path" ] || : > "$path"
done

exec open -b local.tiny-edit "$@"
