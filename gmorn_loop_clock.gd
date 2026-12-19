extends RefCounted

var _previous := 0.0
var _elapsed := 0.0

func reset(position := 0.0) -> void:
	_previous = position
	_elapsed = 0.0

func advance(stream: AudioStream, position: float) -> float:
	_elapsed = _loop_offset(stream, position)
	_previous = position
	return _elapsed + position

## 入力と更新が同じ折り返しを見ても、更新だけが周回を確定する。
func peek(stream: AudioStream, position: float) -> float:
	return _loop_offset(stream, position) + position

func _loop_offset(stream: AudioStream, position: float) -> float:
	# 混ぜ込み時刻の揺れによる小さな逆行は周回に数えない。
	if position + 0.1 >= _previous:
		return _elapsed
	var length := stream.get_length()
	return _elapsed + (length if length > 0.0 else _previous)
