extends "res://addons/gmorn_audio/parts/gmorn_audio/gmorn_audio_00.gd"


const SourceVolume = preload("../../gmorn_source_volume.gd")

var _source_volume := SourceVolume.new()


func source_volume_db(path: String) -> float:
	return _source_volume.volume_db(path)


func _configured_value(key: String, fallback: Variant) -> Variant:
	var value := fallback
	var project_key := PROJECT_PREFIX + key
	if ProjectSettings.has_setting(project_key):
		value = ProjectSettings.get_setting(project_key)
	var env_key := ENV_PREFIX + key.to_upper()
	if OS.has_environment(env_key) and OS.get_environment(env_key) != "":
		value = OS.get_environment(env_key)
	return value

func _string_setting(key: String, fallback: String) -> String:
	return String(_configured_value(key, fallback))

func _int_setting(key: String, fallback: int) -> int:
	return int(_configured_value(key, fallback))

func _float_setting(key: String, fallback: float) -> float:
	return float(_configured_value(key, fallback))

func _load_configuration() -> void:
	_sound_root = _string_setting("sound_root", DEFAULT_SOUND_ROOT)
	_loop_info_path = _string_setting("loop_info_path", DEFAULT_LOOP_INFO_PATH)
	_settings_path = _string_setting("settings_path", DEFAULT_SETTINGS_PATH)
	_bgm_bus = _string_setting("bgm_bus", DEFAULT_BGM_BUS)
	_se_bus = _string_setting("se_bus", DEFAULT_SE_BUS)
	_voices = maxi(1, _int_setting("voices", DEFAULT_VOICES))
	_bgm_db = _float_setting("bgm_db", DEFAULT_BGM_DB)
	_fade_out = maxf(0.0, _float_setting("fade_out", DEFAULT_FADE_OUT))
	_fade_in = maxf(0.0, _float_setting("fade_in", DEFAULT_FADE_IN))

func _ensure_bus(bus_name: String) -> void:
	if bus_name == "" or AudioServer.get_bus_index(bus_name) >= 0:
		return
	AudioServer.add_bus()
	AudioServer.set_bus_name(AudioServer.bus_count - 1, bus_name)

func _create_players() -> void:
	_ensure_bus(_bgm_bus)
	_ensure_bus(_se_bus)
	for _i in range(_voices):
		var player := AudioStreamPlayer.new()
		player.bus = _se_bus
		add_child(player)
		_players.append(player)
	_bgm = AudioStreamPlayer.new()
	_jingle = AudioStreamPlayer.new()
	for player in [_bgm, _jingle]:
		player.bus = _bgm_bus
		add_child(player)
	## WebのSample再生はloop_offsetを無視するため、Stream再生へ固定する。
	_bgm.playback_type = AudioServer.PLAYBACK_TYPE_STREAM

func _load_loop_offsets() -> void:
	_loop_offsets.clear()
	if not FileAccess.file_exists(_loop_info_path):
		return
	var file := FileAccess.open(_loop_info_path, FileAccess.READ)
	if file == null:
		push_error("BGMのループ情報を読めない: " + _loop_info_path)
		return
	var value: Variant = JSON.parse_string(file.get_as_text())
	file.close()
	if not (value is Dictionary):
		push_error("BGMのループ情報が辞書でない: " + _loop_info_path)
		return
	for key_v in (value as Dictionary):
		var info_v: Variant = (value as Dictionary)[key_v]
		if info_v is Dictionary and (info_v as Dictionary).has("loop_offset"):
			_loop_offsets[String(key_v)] = float((info_v as Dictionary)["loop_offset"])

func _apply_bus(bus_name: String, volume: float) -> void:
	var index := AudioServer.get_bus_index(bus_name)
	if index < 0:
		return
	AudioServer.set_bus_mute(index, volume <= 0.0)
	AudioServer.set_bus_volume_db(index, linear_to_db(maxf(volume, 0.0001)))

func _apply_volumes() -> void:
	_apply_bus(_bgm_bus, bgm_volume)
	_apply_bus(_se_bus, se_volume)

func _load_settings() -> void:
	if not FileAccess.file_exists(_settings_path):
		return
	var file := FileAccess.open(_settings_path, FileAccess.READ)
	if file == null:
		return
	var value: Variant = JSON.parse_string(file.get_as_text())
	file.close()
	if not (value is Dictionary):
		return
	bgm_volume = clampf(float((value as Dictionary).get("bgm", bgm_volume)), 0.0, 1.0)
	se_volume = clampf(float((value as Dictionary).get("se", se_volume)), 0.0, 1.0)

func _ready() -> void:
	var error := _source_volume.load_from(_string_setting("source_volume_path", SourceVolume.DEFAULT_PATH))
	if error != OK:
		push_warning("Source volume settings could not be loaded: %s" % error_string(error))
	muted = DisplayServer.get_name() == "headless"
	_load_configuration()
	_create_players()
	_load_loop_offsets()
	_load_settings()
	_apply_volumes()

func reload_loop_info() -> void:
	_load_loop_offsets()

func _save_settings() -> void:
	var file := FileAccess.open(_settings_path, FileAccess.WRITE)
	if file == null:
		return
	file.store_string(JSON.stringify({"bgm": bgm_volume, "se": se_volume}))
	file.close()

func set_volumes(bgm_value: float, se_value: float) -> void:
	bgm_volume = clampf(bgm_value, 0.0, 1.0)
	se_volume = clampf(se_value, 0.0, 1.0)
	_apply_volumes()
	_save_settings()

func _stop_fade() -> void:
	if _fade != null and _fade.is_valid():
		_fade.kill()
	_fade = null

func stop_all() -> void:
	_stop_fade()
	_bgm_key = ""
	for player in [_bgm, _jingle]:
		if player != null:
			player.stop()
			player.stream = null
	for player in _players:
		player.stop()
		player.stream = null

func _exit_tree() -> void:
	stop_all()

func _find(sound_name: String) -> AudioStream:
	var path := _sound_root.path_join(sound_name + ".ogg")
	if ResourceLoader.exists(path):
		return load(path) as AudioStream
	return null

func play(sound_name: String, volume_db: float = 0.0) -> void:
	_played_sfx[sound_name] = true
	if muted:
		return
	var stream := _find(sound_name)
	if stream == null:
		return
	var player := _players[_next]
	_next = (_next + 1) % _players.size()
	player.stream = stream
	player.volume_db = volume_db + source_volume_db(stream.resource_path)
	player.play()

func has_played(sound_name: String) -> bool:
	return _played_sfx.has(sound_name)

func forget_played() -> void:
	_played_sfx.clear()

func bgm_key() -> String:
	return _bgm_key

func last_jingle_key() -> String:
	return _last_jingle_key

func prepare_intro_loop_stream(stream: AudioStream, loop_offset: float) -> AudioStreamOggVorbis:
	if not (stream is AudioStreamOggVorbis):
		push_error("Intro-LoopにはAudioStreamOggVorbisが必要")
		return null
	var prepared := stream.duplicate() as AudioStreamOggVorbis
	prepared.loop = true
	prepared.loop_offset = maxf(0.0, loop_offset)
	return prepared

func _gapless_bgm_stream(key: String) -> AudioStream:
	var combined := _find(key)
	if combined != null:
		if not _loop_offsets.has(key):
			push_error("BGMを継ぎ目なく鳴らすloop_offsetが無い: " + key)
			return null
		return prepare_intro_loop_stream(combined, float(_loop_offsets[key]))
	## Intro無しの曲は `<key>_loop.ogg` 一枚を最初から繰り返す。
	if _find(key + "_intro") != null:
		push_error("連結済みBGMが無い: %s/%s.ogg" % [_sound_root, key])
		return null
	var loop := _find(key + "_loop")
	if loop != null:
		return prepare_intro_loop_stream(loop, 0.0)
	return null
