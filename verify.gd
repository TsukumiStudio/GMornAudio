extends SceneTree

const AUDIO_SCRIPT := preload("res://addons/gmorn_audio/gmorn_audio.gd")

var _fails: Array[String] = []

func _initialize() -> void:
	call_deferred("_run")

func _check(ok: bool, message: String) -> void:
	if not ok:
		_fails.append(message)

func _run() -> void:
	var audio := AUDIO_SCRIPT.new()
	root.add_child(audio)
	await process_frame
	_check(audio.bgm_uses_stream_playback(), "Webでもloop_offsetを保つStream再生になっていない")

	var source := AudioStreamOggVorbis.new()
	var prepared := audio.prepare_intro_loop_stream(source, 1.25)
	_check(prepared != source, "元の音源を直接書き換えている")
	_check(prepared.loop, "一枚のOGGでループが有効になっていない")
	_check(is_equal_approx(prepared.loop_offset, 1.25), "Intro末尾がloop_offsetへ入らない")
	_check(not source.loop, "元の音源へループ設定が漏れた")

	audio.set_volumes(2.0, -1.0)
	_check(is_equal_approx(audio.bgm_volume, 1.0), "BGM音量の上限が効かない")
	_check(is_equal_approx(audio.se_volume, 0.0), "SE音量の下限が効かない")
	_check(AudioServer.get_bus_index("BGM") >= 0, "BGMバスを用意しない")
	_check(AudioServer.get_bus_index("SE") >= 0, "SEバスを用意しない")

	audio.stop_all()
	audio.queue_free()
	await process_frame
	for failure in _fails:
		push_error("NG: " + failure)
	if _fails.is_empty():
		print("GMORN AUDIO VERIFY OK")
	quit(1 if _fails else 0)
