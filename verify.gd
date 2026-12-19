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
	_check_scene_playback()
	var channels := preload("res://addons/gmorn_audio/gmorn_audio_channels.gd").new()
	root.add_child(channels)
	channels.effect_limit = 2
	var clip := AudioStreamWAV.new()
	var data := PackedByteArray()
	data.resize(65536)
	clip.data = data
	assert(channels.get_child_count() == 0)
	var first := channels.effect(clip)
	assert(channels.effect(clip) != first and channels.effect(clip) == first)
	assert(channels.speak(clip) == clip.get_length())
	channels.loop_music(clip, 0.1)
	channels.stop_bgm(0.1)
	var stop := channels._fade
	stop.pause()
	stop.custom_step(0.05)
	channels.loop_music(clip)
	assert(not stop.is_valid() and is_equal_approx(channels._music.volume_linear, 1.0))
	assert(channels._music.playing and channels._music.stream == clip)
	channels.stop_bgm()
	channels.native_loop = true
	channels.loop_music(clip)
	var loop: AudioStreamWAV = channels._music.stream
	assert(channels.music_playing() and loop != clip and loop.loop_end == data.size())
	assert(loop.loop_mode == AudioStreamWAV.LOOP_FORWARD and clip.loop_mode == AudioStreamWAV.LOOP_DISABLED)
	channels.loop_music(clip)
	assert(channels._music.stream == loop and channels.looping(loop) == loop)
	var ogg := AudioStreamOggVorbis.new()
	assert(channels.looping(ogg).get(&"loop") and not ogg.loop)
	var empty := AudioStreamMP3.new()
	assert(channels.looping(empty) == empty)
	channels.play_sequence([clip, null, loop], 0.1)
	assert(channels._sequence.stream == clip)
	channels._sequence.stop()
	channels._sequence.finished.emit()
	var delay := channels._delay
	delay.pause()
	delay.custom_step(0.05)
	assert(channels._sequence.stream == null)
	channels.play_sequence([clip, loop])
	assert(not delay.is_valid() and channels._sequence.stream == clip)
	channels._sequence.stop()
	channels._sequence.finished.emit()
	assert(channels._sequence.stream == loop)
	channels.release()
	assert(not channels.music_playing() and channels._source == null)
	for player in channels.get_children():
		assert(not player.playing and player.stream == null)
	channels.free()
	await create_timer(0.3).timeout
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

func _check_scene_playback() -> void:
	var clip := AudioStreamWAV.new()
	clip.mix_rate = 8000
	clip.format = AudioStreamWAV.FORMAT_8_BITS
	var samples := PackedByteArray()
	samples.resize(8000)
	clip.data = samples
	var clock := preload("res://addons/gmorn_audio/gmorn_loop_clock.gd").new()
	clock.advance(clip, 0.9)
	_check(is_equal_approx(clock.peek(clip, 0.1), 1.1)
		and is_equal_approx(clock.advance(clip, 0.2), 1.2), "入力と更新で周回を二重に数えた")
	var parent := Node.new()
	root.add_child(parent)
	var first := AudioStreamPlayer.new()
	parent.add_child(first)
	var music := preload("res://addons/gmorn_audio/gmorn_bgm_players.gd").new(first, -80.0)
	var swaps := []
	music.changed.connect(func(previous, current): swaps.append([previous, current]))
	music.hand_off()
	_check(music.current != first and music.fading == first and swaps == [[first, music.current]],
		"淡出役と新しい再生先を通知できない")
	music.stop_all()
	var scene := PackedScene.new()
	_check(scene.pack(first) == OK, "単発音の検証用シーンを作成できない")
	var pool := preload("res://addons/gmorn_audio/gmorn_one_shot_pool.gd").new(parent, scene, &"Master", 1)
	var one := pool.take()
	var two := pool.take()
	one.finished.emit()
	two.finished.emit()
	_check(one != two and pool.take() == one and two.is_queued_for_deletion(),
		"同時発音を妨げずに待機数だけを制限できない")
	parent.free()
