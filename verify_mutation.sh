#!/bin/sh
# 検査がIntro-Loop設定の欠落を実際に拾うことを確かめる。
set -eu

addon_dir=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
work_dir=$(mktemp -d)
trap 'rm -rf "$work_dir"' EXIT

cp -R "$addon_dir"/. "$work_dir/"
awk '
  /prepared\.loop = true/ { sub(/true/, "false"); changed++ }
  { print }
  END { if (changed != 1) exit 2 }
' "$work_dir/parts/gmorn_audio/gmorn_audio_01.gd" \
  > "$work_dir/parts/gmorn_audio/gmorn_audio_01.gd.changed"
mv "$work_dir/parts/gmorn_audio/gmorn_audio_01.gd.changed" \
  "$work_dir/parts/gmorn_audio/gmorn_audio_01.gd"

if "$work_dir/verify.sh" >"$work_dir/output.log" 2>&1; then
  printf '%s\n' 'NG: Intro-Loop設定を壊しても検査が成功した'
  exit 1
fi
if ! grep -q '一枚のOGGでループが有効になっていない' "$work_dir/output.log"; then
  printf '%s\n' 'NG: 検査は失敗したが、Intro-Loop設定の欠落を検出していない'
  sed -n '1,120p' "$work_dir/output.log"
  exit 1
fi
printf '%s\n' 'GMORN AUDIO MUTATION OK'
