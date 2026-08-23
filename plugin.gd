@tool
extends EditorPlugin

const AUTOLOAD_NAME := "GMornAudio"

func _script_path() -> String:
	return get_script().resource_path.get_base_dir().path_join("gmorn_audio.gd")

func _enter_tree() -> void:
	add_autoload_singleton(AUTOLOAD_NAME, _script_path())

func _exit_tree() -> void:
	remove_autoload_singleton(AUTOLOAD_NAME)
