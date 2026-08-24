#!/bin/sh
set -eu

addon_dir=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
godot_bin=${GODOT_BIN:-$(command -v godot 2>/dev/null || echo /Applications/Godot.app/Contents/MacOS/Godot)}
work_dir=$(mktemp -d)
trap 'rm -rf "$work_dir"' EXIT

mkdir -p "$work_dir/addons/gmorn_audio"
cp "$addon_dir"/*.gd "$addon_dir"/plugin.cfg "$work_dir/addons/gmorn_audio/"
cp -R "$addon_dir"/parts "$work_dir/addons/gmorn_audio/parts"
cp "$addon_dir"/verify.gd "$work_dir/verify.gd"

printf '%s\n' 'config_version=5' '' '[application]' '' \
  'config/name="GMornAudio Verify"' \
  'config/features=PackedStringArray("4.7")' > "$work_dir/project.godot"

"$godot_bin" --headless --path "$work_dir" --script verify.gd
