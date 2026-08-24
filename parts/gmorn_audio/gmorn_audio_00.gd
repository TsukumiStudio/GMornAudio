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
