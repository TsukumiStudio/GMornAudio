#!/bin/sh
set -eu

addon_dir=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
godot_bin=${GODOT_BIN:-$(command -v godot 2>/dev/null || echo /Applications/Godot.app/Contents/MacOS/Godot)}
work_dir=$(mktemp -d)
trap 'rm -rf "$work_dir"' EXIT

mkdir -p "$work_dir/addons/gmorn_audio"
cp "$addon_dir"/*.gd "$addon_dir"/*.tscn "$addon_dir"/plugin.cfg "$work_dir/addons/gmorn_audio/"
cp -R "$addon_dir"/parts "$work_dir/addons/gmorn_audio/parts"
cp "$addon_dir"/verify.gd "$work_dir/verify.gd"

printf '%s\n' 'config_version=5' '' '[application]' '' \
  'config/name="GMornAudio Verify"' \
  'config/features=PackedStringArray("4.7")' > "$work_dir/project.godot"

printf '%s\n' '' '[editor_plugins]' \
  'enabled=PackedStringArray("res://addons/gmorn_audio/plugin.cfg")' >> "$work_dir/project.godot"

editor_log="$work_dir/editor.log"
"$godot_bin" --headless --editor --path "$work_dir" --quit > "$editor_log" 2>&1
if grep -E 'ERROR:|WARNING:|Failed to load' "$editor_log"; then
	exit 1
fi
"$godot_bin" --headless --path "$work_dir" --script verify.gd
