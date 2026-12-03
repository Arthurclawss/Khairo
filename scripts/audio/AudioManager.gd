class_name AudioManager
extends Node

const MUSIC_TRACKS := [
	{"label": "Espírito do Corvo (Principal)", "path": "res://audio/music/theme_crow_spirit.wav", "loop_start_sec": 6.857143},
	{"label": "Sede de Vitória (Templo da Chuva)", "path": "res://audio/music/theme_muay_thai_clash.wav", "loop_start_sec": 7.058824},
	{"label": "Crepúsculo dos Irmãos (Prólogo)", "path": "res://audio/music/theme_brothers_twilight.wav", "loop_start_sec": 7.741935},
	{"label": "Brasa da Feira (Fase 2)", "path": "res://audio/music/stage2_feira_brasa.wav", "loop_start_sec": 6.956522},
	{"label": "Neblina do Cais (Fase 3)", "path": "res://audio/music/stage3_cais_neblina.wav", "loop_start_sec": 8.571429},
	{"label": "Estádio Dourado (Final)", "path": "res://audio/music/stage5_estadio_ouro.wav", "loop_start_sec": 10.0},
	{"label": "Sem música", "path": ""},
]

const STAGE_MUSIC := {
	&"prologo": "res://audio/music/theme_brothers_twilight.wav",
	&"primeiro_duelo": "res://audio/music/stage2_feira_brasa.wav",
	&"segundo_duelo": "res://audio/music/stage3_cais_neblina.wav",
	&"semifinal": "res://audio/music/theme_muay_thai_clash.wav",
	&"final": "res://audio/music/stage5_estadio_ouro.wav",
	&"revanche": "res://audio/music/theme_crow_spirit.wav",
}

const STAGE_MUSIC_ORDER := [
	&"prologo",
	&"primeiro_duelo",
	&"segundo_duelo",
	&"semifinal",
	&"final",
	&"revanche",
]

static var music_volume: float = 0.85
static var sfx_volume: float = 0.85

var selected_track: int = 0
var active_ambience_id: StringName = &""
var active_track_path: String = ""
var _music_player: AudioStreamPlayer
var _loop_starts: Dictionary = {}

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for entry in MUSIC_TRACKS:
		var p := String(entry["path"])
		if not p.is_empty():
			_loop_starts[p] = float(entry.get("loop_start_sec", 0.0))
	_music_player = AudioStreamPlayer.new()
	add_child(_music_player)
	set_music_volume(music_volume)
	select_music(0)

func set_music_volume(linear: float) -> void:
	music_volume = clampf(linear, 0.0, 1.0)
	if _music_player == null:
		return
	if music_volume <= 0.01:
		_music_player.volume_db = -80.0
	else:
		_music_player.volume_db = linear_to_db(music_volume) - 6.0

func set_sfx_volume(linear: float) -> void:
	sfx_volume = clampf(linear, 0.0, 1.0)

func track_count() -> int:
	return MUSIC_TRACKS.size()

func track_label(index: int) -> String:
	if index < 0 or index >= MUSIC_TRACKS.size():
		return ""
	return String(MUSIC_TRACKS[index]["label"])

func select_music(index: int) -> void:
	if index < 0 or index >= MUSIC_TRACKS.size():
		return
	selected_track = index
	if active_ambience_id == &"":
		_play_music_path(String(MUSIC_TRACKS[index]["path"]))

func play_stage_ambience(encounter_id: StringName) -> void:
	active_ambience_id = encounter_id
	var stage_path := String(STAGE_MUSIC.get(encounter_id, ""))
	if not stage_path.is_empty():
		_play_music_path(stage_path)

func play_stage_ambience_by_index(stage_index: int) -> void:
	if stage_index >= 0 and stage_index < STAGE_MUSIC_ORDER.size():
		play_stage_ambience(STAGE_MUSIC_ORDER[stage_index])
	else:
		play_stage_ambience(&"prologo")

func play_free_match_track(index: int) -> void:
	if index < 0 or index >= MUSIC_TRACKS.size():
		return
	active_ambience_id = &"free_match"
	_play_music_path(String(MUSIC_TRACKS[index]["path"]))

func stop_ambience() -> void:
	active_ambience_id = &""
	if selected_track >= 0 and selected_track < MUSIC_TRACKS.size():
		_play_music_path(String(MUSIC_TRACKS[selected_track]["path"]))

func _play_music_path(path: String) -> void:
	if path == active_track_path and not path.is_empty():
		if DisplayServer.get_name() != "headless" and not _music_player.playing:
			_music_player.play()
		return
	active_track_path = path
	if path.is_empty():
		_music_player.stop()
		_music_player.stream = null
		return
	var stream := _load_looping_wav(path)
	if stream == null:
		return
	_music_player.stream = stream
	if DisplayServer.get_name() != "headless":
		_music_player.play()

func _load_looping_wav(path: String) -> AudioStream:
	var res := load(path)
	if res is AudioStreamWAV:
		var wav := (res as AudioStreamWAV).duplicate() as AudioStreamWAV
		wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
		var total_frames := int(round(wav.get_length() * float(wav.mix_rate)))
		var loop_sec := float(_loop_starts.get(path, 0.0))
		var start_frame := int(round(loop_sec * float(wav.mix_rate)))
		wav.loop_begin = clampi(start_frame, 0, maxi(total_frames - 1, 0))
		wav.loop_end = maxi(total_frames, 1)
		return wav
	return res as AudioStream
