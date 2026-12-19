extends RefCounted

signal changed(previous: AudioStreamPlayer, current: AudioStreamPlayer)

var current: AudioStreamPlayer
var fading: AudioStreamPlayer
var standby: AudioStreamPlayer
var _silent_db: float
var _name: StringName

func _init(player: AudioStreamPlayer, silent_db: float) -> void:
	current = player
	_name = player.name
	_silent_db = silent_db

static func set_loop(stream: AudioStream, enabled: bool) -> void:
	if stream is AudioStreamOggVorbis:
		stream.loop = enabled
	elif stream is AudioStreamWAV:
		# WAV は繰り返す終わりが 0 のままだと、鳴らした瞬間に止まる。
		stream.loop_mode = AudioStreamWAV.LOOP_FORWARD if enabled else AudioStreamWAV.LOOP_DISABLED
		stream.loop_begin = 0
		stream.loop_end = int(stream.get_length() * float(stream.mix_rate))

func _new_player(volume_db: float) -> AudioStreamPlayer:
	var player := AudioStreamPlayer.new()
	player.bus = current.bus
	player.volume_db = volume_db
	current.get_parent().add_child(player)
	return player

func prepare(stream: AudioStream) -> void:
	discard_standby()
	if stream == null:
		return
	standby = _new_player(_silent_db)
	standby.name = "StandbyBgmPlayer"
	standby.stream = stream
	standby.play()
	# play() は一時停止を解く。seek() も再生を作り直すので頭出しはしない。
	standby.stream_paused = true

func discard_standby() -> void:
	_dispose(standby)
	standby = null

## 別の曲を挟む場合、復帰用に用意した再生はそのまま残す。
func take_standby(stream: AudioStream, from_position: float) -> AudioStreamPlayer:
	if not is_instance_valid(standby) or standby.stream != stream:
		return null
	if not is_zero_approx(from_position) or not current.playing:
		discard_standby()
		return null
	var next := standby
	standby = null
	return next

## 鳴らし直すと Playlist の全曲ぶんの再生を作り直すので、鳴っているノードを淡出役へ回す。
func hand_off(next: AudioStreamPlayer = null) -> AudioStreamPlayer:
	var previous := current
	previous.name = "FadingBgmPlayer"
	if next == null:
		next = _new_player(previous.volume_db)
	next.name = _name
	previous.get_parent().move_child(next, previous.get_index())
	current = next
	fading = previous
	changed.emit(previous, next)
	return previous

func fade_out(duration: float, next: AudioStreamPlayer, enabled: bool) -> void:
	_dispose(fading)
	fading = null
	if not enabled or not current.playing:
		current.stop()
		return
	var previous := hand_off(next)
	var tween := previous.create_tween()
	tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tween.tween_property(previous, "volume_db", _silent_db, duration)
	tween.tween_callback(_finish_fade.bind(previous))

func _finish_fade(player: AudioStreamPlayer) -> void:
	if player == fading:
		fading = null
	_dispose(player)

func stop_all() -> void:
	discard_standby()
	if is_instance_valid(current):
		current.stop()
	_dispose(fading)
	fading = null

static func _dispose(player: AudioStreamPlayer) -> void:
	if is_instance_valid(player):
		player.stop()
		player.queue_free()
