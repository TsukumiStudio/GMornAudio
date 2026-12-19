extends RefCounted

const PLAYBACK_ID := &"one_shot_playback_id"

var _parent: Node
var _scene: PackedScene
var _bus: StringName
var _capacity: int
var _idle: Array[AudioStreamPlayer] = []
var _playback_id := 0

func _init(parent: Node, scene: PackedScene, bus: StringName, capacity: int) -> void:
	_parent = parent
	_scene = scene
	_bus = bus
	_capacity = capacity

func play(stream: AudioStream, volume_db: float, pitch_scale := 1.0, from_position := 0.0) -> void:
	var player := take()
	player.volume_db = volume_db
	player.pitch_scale = pitch_scale
	player.stream = stream
	_playback_id += 1
	player.set_meta(PLAYBACK_ID, _playback_id)
	player.play(from_position)

func take() -> AudioStreamPlayer:
	if not _idle.is_empty():
		return _idle.pop_back()
	var player := _scene.instantiate() as AudioStreamPlayer
	player.bus = _bus
	_parent.add_child(player)
	player.finished.connect(_recycle.bind(player))
	return player

func _recycle(player: AudioStreamPlayer) -> void:
	player.stream = null
	# 同時発音は切らず、静かになった後に残す分だけを制限する。
	if _idle.size() < _capacity:
		_idle.append(player)
	else:
		player.queue_free()
