extends SceneTree

const AUDIO_SCRIPT := preload("res://addons/gmorn_audio/gmorn_audio.gd")

const SOURCE_VOLUME = preload("res://addons/gmorn_audio/gmorn_source_volume.gd")
const VOLUME_TEST_PATH := "res://verify_source_volume.cfg"
const SOURCE_TEST_PATH := "res://sound/kick test.ogg"

var _fails: Array[String] = []

func _initialize() -> void:
	call_deferred("_run")

func _check(ok: bool, message: String) -> void:
	if not ok:
		_fails.append(message)

func _run() -> void:
	var table := SOURCE_VOLUME.new()
	_check(table.volume_db(SOURCE_TEST_PATH) == 0.0, "未調整の音源で補正が掛かる")
	_check(table.save_volume(VOLUME_TEST_PATH, SOURCE_TEST_PATH, -4.5) == OK, "補正を保存できない")
	ProjectSettings.set_setting("gmorn_audio/source_volume_path", VOLUME_TEST_PATH)
	var audio := AUDIO_SCRIPT.new()
	root.add_child(audio)
	await process_frame
	_check(audio.source_volume_db(SOURCE_TEST_PATH) == -4.5, "起動時に音源別補正を読み込まない")
	_check(table.save_volume(VOLUME_TEST_PATH, SOURCE_TEST_PATH, 0.0) == OK, "補正を解除できない")
	_check(table.load_from(VOLUME_TEST_PATH) == OK and table.volume_db(SOURCE_TEST_PATH) == 0.0,
		"解除した補正が再読み込み後も残る")
	_check(table.save_volume("res://missing/volume.cfg", SOURCE_TEST_PATH, 6.0) != OK
		and table.volume_db(SOURCE_TEST_PATH) == 0.0, "保存失敗でメモリ上の補正が変わる")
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
