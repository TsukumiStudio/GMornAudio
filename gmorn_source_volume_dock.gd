@tool
extends VBoxContainer

const VolumeTable = preload("gmorn_source_volume.gd")
const FORMATS := ["ogg", "wav", "mp3"]

@onready var _filter: LineEdit = $Filter
@onready var _files: ItemList = $Files
@onready var _gain: SpinBox = $Controls/Gain
@onready var _preview_button: Button = $Controls/Preview
@onready var _save_button: Button = $Controls/Save
@onready var _player: AudioStreamPlayer = $Player

var _table := VolumeTable.new()
var _paths := PackedStringArray()
var _selected := ""
var _table_error := OK


func _ready() -> void:
	_filter.text_changed.connect(_show_files)
	_files.item_selected.connect(_select)
	_preview_button.pressed.connect(_preview)
	_save_button.pressed.connect(_save)
	_gain.value_changed.connect(func(db: float) -> void: _player.volume_db = db)
	visibility_changed.connect(func() -> void:
		if not is_visible_in_tree():
			_player.stop())
	var filesystem := EditorInterface.get_resource_filesystem()
	filesystem.filesystem_changed.connect(_scan)
	_reload_table()
	_scan()


func _reload_table() -> void:
	_table_error = _table.load_from(VolumeTable.settings_path())
	if _table_error != OK:
		push_error("Source volume settings could not be loaded: %s" % error_string(_table_error))


func _scan() -> void:
	var sound_root := VolumeTable.configured_path("sound_root", "res://sound")
	_paths.clear()
	_collect(sound_root)
	_paths.sort()
	_show_files(_filter.text)


func _collect(directory: String) -> void:
	for file in ResourceLoader.list_directory(directory):
		var path := directory.path_join(file)
		if file.ends_with("/"):
			_collect(path.trim_suffix("/"))
		elif file.get_extension().to_lower() in FORMATS:
			_paths.append(path)


func _show_files(query: String) -> void:
	_files.clear()
	var selected_index := -1
	for path in _paths:
		if not path.containsn(query):
			continue
		var index := _files.add_item(path.get_file())
		_files.set_item_tooltip(index, path.trim_prefix("res://"))
		_files.set_item_metadata(index, path)
		if path == _selected:
			selected_index = index
	if selected_index >= 0:
		_files.select(selected_index)
	else:
		_selected = ""
		_update_controls()


func _select(index: int) -> void:
	_selected = String(_files.get_item_metadata(index))
	_gain.set_value_no_signal(_table.volume_db(_selected))
	_update_controls()


func _update_controls() -> void:
	_gain.editable = not _selected.is_empty()
	_preview_button.disabled = _selected.is_empty()
	_save_button.disabled = _selected.is_empty() or _table_error != OK


func _preview() -> void:
	var stream := load(_selected) as AudioStream
	if stream == null:
		return
	_player.stop()
	_player.stream = stream.duplicate() as AudioStream
	if _player.stream is AudioStreamOggVorbis or _player.stream is AudioStreamMP3:
		_player.stream.set("loop", false)
	elif _player.stream is AudioStreamWAV:
		_player.stream.set("loop_mode", AudioStreamWAV.LOOP_DISABLED)
	_player.volume_db = _gain.value
	_player.play()


func _save() -> void:
	if _selected.is_empty():
		return
	var desired := _gain.value
	_reload_table()
	_update_controls()
	if _table_error != OK:
		return
	var error := _table.save_volume(VolumeTable.settings_path(), _selected, desired)
	if error != OK:
		push_error("Source volume could not be saved: %s" % error_string(error))
