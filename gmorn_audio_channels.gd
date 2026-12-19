extends Node
## Scene-owned channels. No autoload, bus creation, settings, or volume persistence.
var music_bus: StringName = &"BGM"
var voice_bus: StringName = &"Voice"
var effect_bus: StringName = &"SE"
var effect_limit := 6
var bgm_gain := 1.0
var native_loop := false
var _source: AudioStream
var _sequence: AudioStreamPlayer
var _tracks: Array[AudioStream] = []
var _gap := 0.0
var _delay: Tween
var _effects: Array[AudioStreamPlayer] = []
var _cursor := 0
var _music: AudioStreamPlayer
var _speech: AudioStreamPlayer
var _fade: Tween
var _stopping := false

func _channel(label: String, bus: StringName) -> AudioStreamPlayer:
	var channel := AudioStreamPlayer.new()
	channel.name = label
	channel.bus = bus
	add_child(channel)
	return channel

func effect(stream: AudioStream, gain := 1.0) -> AudioStreamPlayer:
	if stream == null:
		return null
	var limit := maxi(1, effect_limit)
	_cursor %= limit
	if _cursor == _effects.size():
		_effects.append(_channel("Se%d" % _cursor, effect_bus))
	var channel := _effects[_cursor]
	_cursor = (_cursor + 1) % limit
	channel.stream = stream
	channel.volume_linear = gain
	channel.play()
	return channel

## A new sequence replaces the previous one, including any pending gap.
func play_sequence(streams: Array[AudioStream], gap := 0.0) -> void:
	stop_sequence()
	for stream in streams:
		if stream != null:
			_tracks.append(stream)
	if _tracks.is_empty():
		return
	if _sequence == null:
		_sequence = _channel("Sequence", effect_bus)
		_sequence.finished.connect(_advance_sequence)
	_gap = gap
	_next_track()

func _next_track() -> void:
	_sequence.stream = _tracks.pop_front()
	_sequence.play()

func _advance_sequence() -> void:
	_sequence.stream = null
	if _tracks.is_empty():
		return
	if _gap <= 0.0:
		_next_track()
		return
	_delay = create_tween()
	_delay.tween_interval(_gap)
	_delay.tween_callback(_next_track)

func stop_sequence() -> void:
	_tracks.clear()
	if _delay != null:
		_delay.kill()
		_delay = null
	if _sequence != null:
		_sequence.stop()
		_sequence.stream = null

func speak(stream: AudioStream) -> float:
	if stream == null:
		return 0.0
	if _speech == null:
		_speech = _channel("Voice", voice_bus)
	_speech.stream = stream
	_speech.play()
	return stream.get_length()

func stop_voice() -> void:
	if _speech != null:
		_speech.stop()
		_speech.stream = null

## Preserve authored loop points. A preview must never change the imported stream.
static func looping(stream: AudioStream) -> AudioStream:
	if stream is AudioStreamWAV and stream.loop_mode == AudioStreamWAV.LOOP_DISABLED:
		var wav := stream.duplicate() as AudioStreamWAV
		wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
		wav.loop_begin = 0
		wav.loop_end = roundi(wav.get_length() * wav.mix_rate)
		return wav
	if stream is AudioStreamMP3 and stream.data.is_empty():
		return stream
	if (stream is AudioStreamOggVorbis or stream is AudioStreamMP3) and not stream.get(&"loop"):
		var copy := stream.duplicate() as AudioStream
		copy.set(&"loop", true)
		return copy
	return stream

func music_playing() -> bool:
	return _music != null and _music.playing

func loop_music(stream: AudioStream, seconds := 0.0) -> void:
	if stream == null:
		stop_bgm()
		return
	if _music == null:
		_music = _channel("Bgm", music_bus)
		_music.finished.connect(_repeat)
	if _source == stream and music_playing():
		if _stopping:
			_cancel_fade()
			_music.volume_linear = bgm_gain
		return
	_cancel_fade()
	_source = stream
	_music.stream = looping(stream) if native_loop else stream
	_music.volume_linear = bgm_gain if seconds <= 0.0 else 0.0
	_music.play()
	if seconds > 0.0:
		_fade = create_tween()
		_fade.tween_property(_music, "volume_linear", bgm_gain, seconds)

func _repeat() -> void:
	if _music.stream != null:
		_music.play()

func _cancel_fade() -> void:
	_stopping = false
	if _fade != null:
		_fade.kill()
		_fade = null

func stop_bgm(seconds := 0.0) -> void:
	_cancel_fade()
	if _music == null:
		return
	if seconds > 0.0 and _music.playing:
		_stopping = true
		_fade = create_tween()
		_fade.tween_property(_music, "volume_linear", 0.0, seconds)
		_fade.tween_callback(_clear_music)
	else:
		_clear_music()

func _clear_music() -> void:
	_music.stop()
	_music.stream = null
	_source = null

func release() -> void:
	stop_sequence()
	stop_bgm()
	stop_voice()
	for channel in _effects:
		channel.stop()
		channel.stream = null
	_cursor = 0
