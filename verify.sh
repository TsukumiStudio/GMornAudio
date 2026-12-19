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

mkdir "$work_dir/addons/check"
cat > "$work_dir/addons/check/plugin.cfg" <<'CFG'
[plugin]
name="AudioCheck"
author="test"
version="1"
script="plugin.gd"
CFG
cat > "$work_dir/addons/check/plugin.gd" <<'GD'
@tool
extends EditorPlugin

func _enter_tree() -> void:
	var registered := ProjectSettings.has_setting("autoload/GMornAudio")
	var volume: Node = EditorInterface.get_base_control().find_child("SourceVolume", true, false)
	if volume == null or not volume.get_parent() is EditorDock:
		push_error("音源別音量のドックが登録されていない")
	print("GMORN AUDIO AUTOLOAD: ", registered)
GD
printf '%s\n' '' '[editor_plugins]' \
  'enabled=PackedStringArray("res://addons/gmorn_audio/plugin.cfg", "res://addons/check/plugin.cfg")' >> "$work_dir/project.godot"

check_editor() {
  editor_log="$work_dir/editor.log"
  "$godot_bin" --headless --editor --path "$work_dir" --quit > "$editor_log" 2>&1
  if grep -E 'ERROR:|WARNING:|Failed to load' "$editor_log" || ! grep -F "GMORN AUDIO AUTOLOAD: $1" "$editor_log"; then
    tail -30 "$editor_log"
    exit 1
  fi
}

cp "$work_dir/project.godot" "$work_dir/base"
check_editor true
cp "$work_dir/base" "$work_dir/project.godot"
printf '%s\n' '' '[gmorn_audio]' 'autoload_enabled=false' >> "$work_dir/project.godot"
check_editor false
"$godot_bin" --headless --path "$work_dir" --script verify.gd
