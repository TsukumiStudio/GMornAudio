extends Node
## IntroとLoopを連結した一枚のOGGを、同一ストリーム内のloop_offsetで循環させる。
## BGM・SEの再生口、音量保存、フェード、ジングルもまとめて管理する。

const DEFAULT_SOUND_ROOT := "res://sound"
const DEFAULT_LOOP_INFO_PATH := "res://sound/loops.json"
const DEFAULT_SETTINGS_PATH := "user://settings.json"
const DEFAULT_BGM_BUS := "BGM"
const DEFAULT_SE_BUS := "SE"
const DEFAULT_VOICES := 4
const DEFAULT_BGM_DB := -8.0
const DEFAULT_FADE_OUT := 0.8
const DEFAULT_FADE_IN := 1.2
const PROJECT_PREFIX := "gmorn_audio/"
const ENV_PREFIX := "GMORN_AUDIO_"

var muted := false
var bgm_volume := 0.8
var se_volume := 0.8

var _sound_root := DEFAULT_SOUND_ROOT
var _loop_info_path := DEFAULT_LOOP_INFO_PATH
var _settings_path := DEFAULT_SETTINGS_PATH
var _bgm_bus := DEFAULT_BGM_BUS
var _se_bus := DEFAULT_SE_BUS
var _voices := DEFAULT_VOICES
var _bgm_db := DEFAULT_BGM_DB
var _fade_out := DEFAULT_FADE_OUT
var _fade_in := DEFAULT_FADE_IN

var _players: Array[AudioStreamPlayer] = []
var _next := 0
var _bgm: AudioStreamPlayer
var _jingle: AudioStreamPlayer
var _bgm_key := ""
var _last_jingle_key := ""
var _played_sfx: Dictionary = {}
var _fade: Tween = null
var _loop_offsets: Dictionary = {}

func _ready() -> void:
	muted = DisplayServer.get_name() == "headless"
	_load_configuration()
	_create_players()
	_load_loop_offsets()
	_load_settings()
	_apply_volumes()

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

func _ensure_bus(bus_name: String) -> void:
	if bus_name == "" or AudioServer.get_bus_index(bus_name) >= 0:
		return
	AudioServer.add_bus()
	AudioServer.set_bus_name(AudioServer.bus_count - 1, bus_name)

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

func reload_loop_info() -> void:
	_load_loop_offsets()

func set_volumes(bgm_value: float, se_value: float) -> void:
	bgm_volume = clampf(bgm_value, 0.0, 1.0)
	se_volume = clampf(se_value, 0.0, 1.0)
	_apply_volumes()
	_save_settings()

func _apply_volumes() -> void:
	_apply_bus(_bgm_bus, bgm_volume)
	_apply_bus(_se_bus, se_volume)

func _apply_bus(bus_name: String, volume: float) -> void:
	var index := AudioServer.get_bus_index(bus_name)
	if index < 0:
		return
	AudioServer.set_bus_mute(index, volume <= 0.0)
	AudioServer.set_bus_volume_db(index, linear_to_db(maxf(volume, 0.0001)))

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

func _save_settings() -> void:
	var file := FileAccess.open(_settings_path, FileAccess.WRITE)
	if file == null:
		return
	file.store_string(JSON.stringify({"bgm": bgm_volume, "se": se_volume}))
	file.close()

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
	player.volume_db = volume_db
	player.play()

func has_played(sound_name: String) -> bool:
	return _played_sfx.has(sound_name)

func forget_played() -> void:
	_played_sfx.clear()

func bgm_key() -> String:
	return _bgm_key

func last_jingle_key() -> String:
	return _last_jingle_key

func bgm(key: String, fade_in: bool = false) -> void:
	if muted:
		_bgm_key = key
		return
	if key == _bgm_key and _bgm.playing:
		return
	_stop_fade()
	_bgm_key = key
	_bgm.stop()
	if key == "":
		return
	var stream := _gapless_bgm_stream(key)
	if stream == null:
		_bgm_key = ""
		return
	_bgm.stream = stream
	_bgm.volume_db = -60.0 if fade_in else _bgm_db
	_bgm.play()
	if fade_in:
		_fade = create_tween()
		_fade.tween_property(_bgm, "volume_db", _bgm_db, _fade_in)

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

func bgm_fade_out(seconds: float = -1.0) -> void:
	if muted:
		_bgm_key = ""
		return
	if _bgm_key == "":
		return
	_stop_fade()
	_bgm_key = ""
	var duration := _fade_out if seconds < 0.0 else seconds
	_fade = create_tween()
	_fade.tween_property(_bgm, "volume_db", -60.0, duration)
	_fade.chain().tween_callback(_bgm.stop)

func fade_out_all(seconds: float = -1.0) -> void:
	if muted:
		_bgm_key = ""
		return
	_stop_fade()
	_bgm_key = ""
	var duration := _fade_out if seconds < 0.0 else seconds
	_fade = create_tween().set_parallel(true)
	for player in [_bgm, _jingle]:
		_fade.tween_property(player, "volume_db", -60.0, duration)
	for player in _players:
		_fade.tween_property(player, "volume_db", -60.0, duration)
	_fade.chain().tween_callback(_stop_players)

func _stop_players() -> void:
	for player in [_bgm, _jingle]:
		player.stop()
	for player in _players:
		player.stop()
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

func play_loop_now() -> void:
	if _bgm.stream is AudioStreamOggVorbis:
		_bgm.play((_bgm.stream as AudioStreamOggVorbis).loop_offset)

func bgm_stream() -> AudioStream:
	return _bgm.stream

func bgm_uses_stream_playback() -> bool:
	return _bgm.playback_type == AudioServer.PLAYBACK_TYPE_STREAM

func _stop_fade() -> void:
	if _fade != null and _fade.is_valid():
		_fade.kill()
	_fade = null

func jingle(key: String) -> void:
	_last_jingle_key = key
	if muted:
		return
	var stream := _find(key)
	if stream == null:
		return
	_jingle.stream = stream
	_jingle.volume_db = _bgm_db
	_jingle.play()

func jingle_length(key: String) -> float:
	var stream := _find(key)
	return stream.get_length() if stream != null else 0.0

func jingle_and_wait(key: String, lead: float = 0.0) -> void:
	jingle(key)
	if muted or not _jingle.playing:
		await get_tree().process_frame
		return
	if lead <= 0.0:
		await _jingle.finished
		return
	var wait := maxf(jingle_length(key) - lead, 0.0)
	if wait <= 0.0:
		await get_tree().process_frame
		return
	await get_tree().create_timer(wait).timeout

func jingle_fade_out(seconds: float = 0.4) -> void:
	if muted or not _jingle.playing:
		return
	var tween := create_tween()
	tween.tween_property(_jingle, "volume_db", -60.0, seconds)
	tween.tween_callback(_jingle.stop)
