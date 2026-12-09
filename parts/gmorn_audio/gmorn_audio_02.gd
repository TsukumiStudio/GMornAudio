extends "res://addons/gmorn_audio/parts/gmorn_audio/gmorn_audio_01.gd"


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
	var source_db := _bgm_db + source_volume_db(_sound_root.path_join(key + ".ogg"))
	_bgm.volume_db = -60.0 if fade_in else source_db
	_bgm.play()
	if fade_in:
		_fade = create_tween()
		_fade.tween_property(_bgm, "volume_db", source_db, _fade_in)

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

func _stop_players() -> void:
	for player in [_bgm, _jingle]:
		player.stop()
	for player in _players:
		player.stop()
	_fade = null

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

func play_loop_now() -> void:
	if _bgm.stream is AudioStreamOggVorbis:
		_bgm.play((_bgm.stream as AudioStreamOggVorbis).loop_offset)

func bgm_stream() -> AudioStream:
	return _bgm.stream

func bgm_uses_stream_playback() -> bool:
	return _bgm.playback_type == AudioServer.PLAYBACK_TYPE_STREAM

func jingle(key: String) -> void:
	_last_jingle_key = key
	if muted:
		return
	var stream := _find(key)
	if stream == null:
		return
	_jingle.stream = stream
	_jingle.volume_db = _bgm_db + source_volume_db(stream.resource_path)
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
