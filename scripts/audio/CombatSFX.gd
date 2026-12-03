class_name CombatSFX
extends Node

const CHAR_PITCH := {
	&"khairo": 1.00,
	&"nazuri": 0.94,
	&"varkai": 0.89,
	&"tazume": 1.07,
	&"zairen": 1.03,
	&"odrak": 0.78,
	&"treinador": 0.86,
}

const SFX_PATHS := {
	&"whoosh_light": "res://audio/sfx/sfx_whoosh_light.wav",
	&"whoosh_heavy": "res://audio/sfx/sfx_whoosh_heavy.wav",
	&"whoosh_kick": "res://audio/sfx/sfx_whoosh_kick.wav",
	&"hit_punch": "res://audio/sfx/sfx_hit_punch.wav",
	&"hit_kick": "res://audio/sfx/sfx_hit_kick.wav",
	&"hit_heavy": "res://audio/sfx/sfx_hit_heavy.wav",
	&"block": "res://audio/sfx/sfx_block.wav",
	&"parry": "res://audio/sfx/sfx_parry.wav",
	&"jump": "res://audio/sfx/sfx_jump.wav",
	&"land": "res://audio/sfx/sfx_land.wav",
	&"clinch": "res://audio/sfx/sfx_clinch.wav",
	&"ko": "res://audio/sfx/sfx_ko.wav",
}

var _streams: Dictionary = {}
var _players: Array[AudioStreamPlayer] = []
var _next_player: int = 0

func _ready() -> void:
	for key in SFX_PATHS:
		var res := load(String(SFX_PATHS[key])) as AudioStream
		if res != null:
			_streams[key] = res
	for i in 8:
		var p := AudioStreamPlayer.new()
		p.volume_db = -5.0
		add_child(p)
		_players.append(p)

func bind_fighter(f: FighterBase) -> void:
	if f == null:
		return
	if f.combat != null:
		f.combat.move_started.connect(func(move: FighterMoveData) -> void:
			_on_move_started(f, move)
		)
	if f.fsm != null:
		f.fsm.state_changed.connect(func(prev_state: FighterFSM.State, new_state: FighterFSM.State) -> void:
			_on_state_changed(f, prev_state, new_state)
		)

func play_impact(attacker: FighterBase, result: StringName, move: FighterMoveData) -> void:
	if result == &"evaded":
		return
	if result == &"parried":
		_play(&"parry", attacker, 1.0, -3.0)
		return
	if result == &"blocked":
		_play(&"block", attacker, 1.0, -4.0)
		return
	if move != null and move.impact_kind == FighterMoveData.ImpactKind.KICK:
		_play(&"hit_kick", attacker, 1.0, -2.5)
	elif move != null and move.damage >= 14.0:
		_play(&"hit_heavy", attacker, 1.0, -2.0)
	else:
		_play(&"hit_punch", attacker, 1.0, -3.0)

func play_ko(loser: FighterBase) -> void:
	_play(&"ko", loser, 1.0, -1.0)

func _on_move_started(f: FighterBase, move: FighterMoveData) -> void:
	if move == null:
		return
	if move.impact_kind == FighterMoveData.ImpactKind.KICK:
		_play(&"whoosh_kick", f, 1.0, -7.0)
	elif move.damage >= 12.0:
		_play(&"whoosh_heavy", f, 1.0, -6.5)
	else:
		_play(&"whoosh_light", f, 1.0, -8.0)

func _on_state_changed(f: FighterBase, prev_state: FighterFSM.State, new_state: FighterFSM.State) -> void:
	if new_state == FighterFSM.State.JUMP_SQUAT:
		_play(&"jump", f, 1.0, -7.0)
	elif prev_state == FighterFSM.State.AIRBORNE and new_state in [FighterFSM.State.LANDING, FighterFSM.State.NEUTRAL, FighterFSM.State.CROUCHING]:
		_play(&"land", f, 1.0, -7.5)
	elif new_state in [FighterFSM.State.CLINCH_HOLD, FighterFSM.State.CLINCH_HELD] and not (prev_state in [FighterFSM.State.CLINCH_HOLD, FighterFSM.State.CLINCH_HELD]):
		_play(&"clinch", f, 1.0, -5.5)

func _play(key: StringName, f: FighterBase, mult: float = 1.0, db: float = -5.0) -> void:
	if DisplayServer.get_name() == "headless" or AudioManager.sfx_volume <= 0.01:
		return
	var stream := _streams.get(key) as AudioStream
	if stream == null or _players.is_empty():
		return
	var char_id := f.character_data.character_id if (f != null and f.character_data != null) else &"khairo"
	var base_pitch := float(CHAR_PITCH.get(char_id, 1.0))
	var player := _players[_next_player]
	_next_player = (_next_player + 1) % _players.size()
	player.stream = stream
	player.volume_db = db + linear_to_db(AudioManager.sfx_volume)
	player.pitch_scale = base_pitch * mult * randf_range(0.96, 1.04)
	player.play()
