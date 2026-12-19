@tool
extends EditorPlugin

const AUTOLOAD_NAME := "GMornAudio"
const AUTOLOAD_SETTING := "gmorn_audio/autoload_enabled"
const SourceVolumeDock = preload("gmorn_source_volume_dock.tscn")

var _volume_dock: EditorDock

func _script_path() -> String:
	return get_script().resource_path.get_base_dir().path_join("gmorn_audio.gd")

func _enter_tree() -> void:
	_register_settings()
	_volume_dock = EditorDock.new()
	_volume_dock.title = "音源別音量"
	_volume_dock.default_slot = EditorDock.DOCK_SLOT_RIGHT_UL
	_volume_dock.add_child(SourceVolumeDock.instantiate())
	_volume_dock.get_child(0).set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_dock(_volume_dock)
	# 既に登録済みなら足さない。毎回足すとエディタの起動ごとに「自動読み込みを追加」の
	# 履歴が（アドオンの数だけ）並ぶ。project.godot に書いてあれば、それで動く。
	if ProjectSettings.get_setting(AUTOLOAD_SETTING, true) and not ProjectSettings.has_setting("autoload/" + AUTOLOAD_NAME):
		add_autoload_singleton(AUTOLOAD_NAME, _script_path())

func _exit_tree() -> void:
	remove_dock(_volume_dock)
	_volume_dock.queue_free()
	if ProjectSettings.has_setting("autoload/" + AUTOLOAD_NAME):
		remove_autoload_singleton(AUTOLOAD_NAME)

## 設定の既定値と型をプロジェクト設定へ登録する。
##
## 登録が無いと「プロジェクト設定」画面で全項目に戻す印（回転の矢印）が付き、
## どれを変えたのか分からない。パスは選択の窓から、列挙は一覧から選べるようにする。
## 値は読む側（既定値）と同じにすること。読む側はここに依らず、無くても動く。
func _register_settings() -> void:
	for row in [
		["autoload_enabled", true, TYPE_BOOL, PROPERTY_HINT_NONE, ""],
		["source_volume_path", "res://gmorn_audio_source_volumes.cfg", TYPE_STRING, PROPERTY_HINT_FILE, "*.cfg"],
		["sound_root", "res://sound", TYPE_STRING, PROPERTY_HINT_DIR, ""],
		["loop_info_path", "res://sound/loops.json", TYPE_STRING, PROPERTY_HINT_FILE, "*.json"],
		["settings_path", "user://settings.json", TYPE_STRING, PROPERTY_HINT_NONE, ""],
		["bgm_bus", "BGM", TYPE_STRING, PROPERTY_HINT_NONE, ""],
		["se_bus", "SE", TYPE_STRING, PROPERTY_HINT_NONE, ""],
		["voices", 4, TYPE_INT, PROPERTY_HINT_RANGE, "1,32,1"],
		["bgm_db", -8.0, TYPE_FLOAT, PROPERTY_HINT_RANGE, "-80,24,0.5"],
		["fade_out", 0.8, TYPE_FLOAT, PROPERTY_HINT_RANGE, "0,10,0.05"],
		["fade_in", 1.2, TYPE_FLOAT, PROPERTY_HINT_RANGE, "0,10,0.05"],
	]:
		var key: String = "gmorn_audio/" + String(row[0])
		if not ProjectSettings.has_setting(key):
			ProjectSettings.set_setting(key, row[1])
		ProjectSettings.set_initial_value(key, row[1])
		ProjectSettings.add_property_info({
			"name": key, "type": row[2], "hint": row[3], "hint_string": row[4],
		})
		ProjectSettings.set_as_basic(key, true)
