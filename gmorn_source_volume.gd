extends RefCounted

const DEFAULT_PATH := "res://gmorn_audio_source_volumes.cfg"
const SECTION := "volume_db"

var _config := ConfigFile.new()


static func settings_path() -> String:
	return configured_path("source_volume_path", DEFAULT_PATH)


static func configured_path(key: String, fallback: String) -> String:
	var override := OS.get_environment("GMORN_AUDIO_" + key.to_upper())
	return override if not override.is_empty() else String(ProjectSettings.get_setting("gmorn_audio/" + key, fallback))


func load_from(path: String) -> Error:
	_config.clear()
	if not FileAccess.file_exists(path):
		return OK
	var config := ConfigFile.new()
	var error := config.load(path)
	if error == OK:
		_config = config
	return error


func volume_db(source_path: String) -> float:
	var value: Variant = _config.get_value(SECTION, source_path.uri_encode(), 0.0)
	if value is float or value is int:
		if is_finite(float(value)):
			return float(value)
	return 0.0


func save_volume(path: String, source_path: String, db: float) -> Error:
	if not is_finite(db):
		return ERR_INVALID_PARAMETER
	var previous := _config.encode_to_text()
	if is_zero_approx(db):
		if _config.has_section_key(SECTION, source_path.uri_encode()):
			_config.erase_section_key(SECTION, source_path.uri_encode())
	else:
		_config.set_value(SECTION, source_path.uri_encode(), db)
	var temporary := path + ".tmp"
	var error := _config.save(temporary)
	if error == OK:
		error = DirAccess.rename_absolute(temporary, path)
	if error != OK:
		_config.clear()
		_config.parse(previous)
		DirAccess.remove_absolute(temporary)
	return error
