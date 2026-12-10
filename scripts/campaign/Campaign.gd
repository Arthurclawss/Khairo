class_name Campaign
extends Node

@export var data: CampaignData
@export var save_path: String = CampaignProgress.SAVE_PATH

@onready var _preparation: Control = %Preparation
@onready var _encounter_label: Label = %Encounter
@onready var _story_track: GridContainer = %StoryTrack
@onready var _stats_label: Label = %Stats
@onready var _notice: Label = %Notice
@onready var _loadout: VBoxContainer = %Loadout
@onready var _train_move: OptionButton = %TrainMove
@onready var _train_health: Button = %TrainHealth
@onready var _train_stamina: Button = %TrainStamina
@onready var _train_cost: Button = %TrainCost
@onready var _start_button: Button = %Start
@onready var _reset_button: Button = %ResetProgress
@onready var _reset_dialog: ConfirmationDialog = %ResetConfirmDialog
@onready var _result: Control = %Result
@onready var _reward_label: Label = %Reward
@onready var _retry_button: Button = %Retry
@onready var _continue_button: Button = %Continue
@onready var _academy: Control = %Academy
@onready var _lesson_picker: OptionButton = %LessonPicker
@onready var _arena_academy: Button = %ArenaAcademy
@onready var _free_match_panel: Control = %FreeMatchPanel
@onready var _player_picker: OptionButton = %PlayerPicker
@onready var _opponent_picker: OptionButton = %OpponentPicker
@onready var _player_portrait: TextureRect = %PlayerPortrait
@onready var _opponent_portrait: TextureRect = %OpponentPortrait
@onready var _player_info: Label = %PlayerInfo
@onready var _opponent_info: Label = %OpponentInfo
@onready var _stage_picker: OptionButton = %StagePicker
@onready var _free_mode_picker: OptionButton = %FreeModePicker
@onready var _free_mode_hint: Label = %FreeModeHint

const ROSTER_PATHS := [
	"res://data/characters/khairo.tres",
	"res://data/characters/zairen.tres",
	"res://data/characters/varkai.tres",
	"res://data/characters/tazume.tres",
	"res://data/characters/nazuri.tres",
	"res://data/characters/odrak.tres",
	"res://data/characters/treinador.tres",
]

const CampaignCutscenesScript := preload("res://scripts/campaign/CampaignCutscenes.gd")
const AudioManagerScript := preload("res://scripts/audio/AudioManager.gd")

var progress: CampaignProgress
var arena: CombatArena
var cutscenes_enabled: bool = DisplayServer.get_name() != "headless"
var _active_index: int = -1
var _last_bout_won: bool = false
var _save_error: String
var _with_trainer: bool = false
var _is_free_match: bool = false
var _suspended_bout: CombatArena
var _suspended_process_mode: ProcessMode
@onready var _cutscene: Control = %CutsceneOverlay
@onready var _commands_overlay: ColorRect = %CommandsOverlay
@onready var _hero_player_portrait: TextureRect = %HeroPlayerPortrait
@onready var _hero_rival_portrait: TextureRect = %HeroRivalPortrait
@onready var _winner_label: Label = %Winner
var _cutscene_callback: Callable
var _audio: Node

func _ready() -> void:
	progress = CampaignProgress.new(data)
	var load_error := progress.load_save(save_path)
	if load_error != OK and load_error != ERR_FILE_NOT_FOUND:
		_save_error = "Não foi possível carregar o progresso salvo."
	_audio = AudioManagerScript.new()
	add_child(_audio)
	var music_picker := %MusicPicker as OptionButton
	music_picker.clear()
	for i in _audio.track_count():
		music_picker.add_item(_audio.track_label(i), i)
	music_picker.select(0)
	music_picker.item_selected.connect(func(idx: int) -> void: _audio.select_music(idx))
	var music_vol := %MusicVolumeSlider as HSlider
	music_vol.value = AudioManagerScript.music_volume
	music_vol.value_changed.connect(func(v: float) -> void: _audio.set_music_volume(v))
	var sfx_vol := %SfxVolumeSlider as HSlider
	sfx_vol.value = AudioManagerScript.sfx_volume
	sfx_vol.value_changed.connect(func(v: float) -> void: _audio.set_sfx_volume(v))
	_cutscene.finished.connect(_on_cutscene_finished)
	%CommandsBtn.pressed.connect(_toggle_commands_overlay)
	%CloseCommandsOverlay.pressed.connect(_close_commands_overlay)
	_apply_menu_styles()
	_start_button.pressed.connect(_start_encounter)
	_reset_button.pressed.connect(func() -> void: _reset_dialog.popup_centered())
	_reset_dialog.confirmed.connect(_confirm_reset_progress)
	%FreeMatch.pressed.connect(_show_free_match)
	%StartFreeMatch.pressed.connect(_start_free_match)
	%SwapFreeMatch.pressed.connect(_swap_free_match)
	%CloseFreeMatch.pressed.connect(_show_preparation)
	_player_picker.item_selected.connect(func(_idx: int) -> void: _refresh_free_match_cards())
	_opponent_picker.item_selected.connect(func(_idx: int) -> void: _refresh_free_match_cards())
	_stage_picker.item_selected.connect(func(_idx: int) -> void: _refresh_free_match_backdrop())
	_free_mode_picker.item_selected.connect(func(_idx: int) -> void: _refresh_free_match_mode())
	%Practice.pressed.connect(_visit_academy)
	%StartLesson.pressed.connect(_start_lesson)
	%Sparring.pressed.connect(_start_training.bind(false, null))
	%CloseAcademy.pressed.connect(_close_academy)
	_arena_academy.pressed.connect(_toggle_pause_menu)
	%PauseResume.pressed.connect(_close_pause_menu)
	%PauseRestart.pressed.connect(_pause_restart)
	%PauseCommands.pressed.connect(_toggle_commands_overlay)
	%PauseFullscreen.pressed.connect(_toggle_fullscreen)
	%PauseExit.pressed.connect(_pause_exit)
	(%PauseMusicSlider as HSlider).value_changed.connect(func(v: float) -> void:
		_audio.set_music_volume(v)
		(%MusicVolumeSlider as HSlider).value = v
	)
	(%PauseSfxSlider as HSlider).value_changed.connect(func(v: float) -> void:
		_audio.set_sfx_volume(v)
		(%SfxVolumeSlider as HSlider).value = v
	)
	_retry_button.pressed.connect(_retry_bout)
	_continue_button.pressed.connect(_return_to_preparation)
	_train_health.pressed.connect(_train.bind(&"health"))
	_train_stamina.pressed.connect(_train.bind(&"stamina"))
	_train_cost.pressed.connect(_train.bind(&"technique"))
	_train_move.item_selected.connect(func(_index: int) -> void: _update_training_buttons())
	_show_preparation()
	_start_button.grab_focus()

func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		var key := event as InputEventKey
		if key.keycode == KEY_F10 or ((key.keycode == KEY_ENTER or key.keycode == KEY_KP_ENTER) and key.alt_pressed):
			_toggle_fullscreen()
			get_viewport().set_input_as_handled()
			return
		if key.keycode == KEY_F11 and arena == null:
			_toggle_commands_overlay()
			get_viewport().set_input_as_handled()
			return
		if key.keycode == KEY_ESCAPE and _commands_overlay.visible:
			_close_commands_overlay()
			get_viewport().set_input_as_handled()
			return
	if _commands_overlay.visible:
		return
	if _cutscene != null and _cutscene.visible:
		return
	if event.is_action_pressed(&"ui_cancel"):
		var focused := get_viewport().gui_get_focus_owner()
		if focused is OptionButton and focused.get_popup().visible:
			return
		if _academy.visible and _lesson_picker.get_popup().visible:
			return
		if _free_match_panel.visible:
			if _player_picker.get_popup().visible or _opponent_picker.get_popup().visible:
				return
			_show_preparation()
			%FreeMatch.grab_focus()
			get_viewport().set_input_as_handled()
			return
		if arena != null and not _result.visible:
			_toggle_pause_menu()
			get_viewport().set_input_as_handled()
			return
		_visit_academy()
		get_viewport().set_input_as_handled()

func _show_preparation() -> void:
	_result.hide()
	_academy.hide()
	_free_match_panel.hide()
	_arena_academy.hide()
	_preparation.show()
	var next := progress.next_encounter()
	var selected := data.encounters[next if next >= 0 else data.encounters.size() - 1]
	%Introduction.text = selected.introduction
	%Introduction.visible = not selected.introduction.is_empty()
	if _hero_player_portrait != null:
		_hero_player_portrait.texture = _portrait_for_character(data.player)
	if _hero_rival_portrait != null:
		_hero_rival_portrait.texture = _portrait_for_character(selected.rival)
	if selected.backdrop != null:
		_preparation.get_node("Backdrop").texture = selected.backdrop
	if next < 0:
		_encounter_label.text = "Campanha concluída"
		_start_button.text = "▶  Repetir revanche"
	else:
		var encounter := data.encounters[next]
		var style_name := encounter.rival.ai_profile.style_name if encounter.rival.ai_profile != null else ""
		_encounter_label.text = "%s  ·  %s  (%s)" % [encounter.title, encounter.rival.display_name, style_name]
		_start_button.text = "▶  Modo História · Lutar"

	var player := progress.player_for_bout()
	_stats_label.text = "Nível %d   ·   %d XP   ·   Vida %d   ·   Mana %d   ·   Força %d%%   ·   Vel. %d   ·   %d ponto(s)" % [
		progress.level(), (progress.level() - 1) * CampaignProgress.XP_PER_LEVEL,
		int(player.max_health), int(player.max_stamina),
		int(roundf(player.power_multiplier * 100.0)), int(roundf(player.movement_speed)),
		progress.available_points(),
	]
	_notice.text = _save_error
	_notice.visible = not _save_error.is_empty()
	_rebuild_story_track(next)
	_rebuild_loadout()

func _rebuild_story_track(next: int) -> void:
	if _story_track == null:
		return
	for child in _story_track.get_children():
		_story_track.remove_child(child)
		child.queue_free()
	for i in data.encounters.size():
		var encounter := data.encounters[i]
		var cleared := progress.is_cleared(i)
		var available := (i == next)
		var status_text := "BLOQUEADA"
		var border := Color(0.28, 0.30, 0.36, 0.85)
		var text_color := Color(0.58, 0.62, 0.68)
		if cleared:
			status_text = "CONCLUÍDA"
			border = Color(0.25, 0.72, 0.44, 0.9)
			text_color = Color(0.70, 0.94, 0.76)
		elif available:
			status_text = "DISPONÍVEL"
			border = Color(0.95, 0.72, 0.34, 0.95)
			text_color = Color(0.99, 0.86, 0.58)
		var card := Button.new()
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card.alignment = HORIZONTAL_ALIGNMENT_LEFT
		card.focus_mode = Control.FOCUS_NONE
		card.disabled = not (cleared or available)
		card.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if (cleared or available) else Control.CURSOR_ARROW
		card.text = "%d. %s\n%s" % [i + 1, encounter.title, "CONCLUÍDA · Rejogar" if cleared else status_text]
		card.add_theme_font_size_override("font_size", 12)
		card.add_theme_color_override("font_color", text_color)
		card.add_theme_color_override("font_hover_color", Color(1.0, 0.96, 0.82))
		card.add_theme_color_override("font_disabled_color", text_color)
		var style := StyleBoxFlat.new()
		style.bg_color = Color(0.08, 0.09, 0.12, 0.85)
		style.border_color = border
		style.set_border_width_all(1)
		style.set_corner_radius_all(5)
		style.content_margin_left = 8
		style.content_margin_right = 8
		style.content_margin_top = 4
		style.content_margin_bottom = 4
		var hover_style := style.duplicate() as StyleBoxFlat
		hover_style.bg_color = Color(0.14, 0.16, 0.22, 0.95)
		hover_style.border_color = Color(0.98, 0.82, 0.42, 0.95)
		card.add_theme_stylebox_override("normal", style)
		card.add_theme_stylebox_override("hover", hover_style)
		card.add_theme_stylebox_override("pressed", hover_style)
		card.add_theme_stylebox_override("disabled", style)
		if cleared or available:
			card.pressed.connect(_play_stage.bind(i))
		_story_track.add_child(card)

func _confirm_reset_progress() -> void:
	progress.reset(save_path)
	_save_error = ""
	_show_preparation()
	_start_button.grab_focus()

func _rebuild_loadout() -> void:
	for child in _loadout.get_children():
		_loadout.remove_child(child)
		child.queue_free()

	var known := progress.known_techniques()
	var selected_training: Variant = _train_move.get_selected_metadata() if _train_move.selected >= 0 else ""
	_train_move.clear()
	for slot in progress.slot_count():
		var choices := OptionButton.new()
		choices.clip_text = true
		choices.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		choices.add_item("%d  ·  Vazio" % (slot + 1))
		choices.set_item_metadata(0, "")
		for move in known:
			var id := String(move.move_id)
			var spent := progress.technique_upgrades.get(id, 0) as int
			var cost := maxf(1.0, move.stamina_cost - spent)
			choices.add_item("%d  ·  %s  ·  %s de estamina" % [slot + 1, move.display_name, String.num(cost, 1)])
			var index := choices.item_count - 1
			choices.set_item_metadata(index, id)
			if progress.equipped[slot] == id:
				choices.select(index)
				if move.stamina_cost - spent > 1.0:
					_train_move.add_item(move.display_name)
					_train_move.set_item_metadata(_train_move.item_count - 1, id)
					if id == selected_training:
						_train_move.select(_train_move.item_count - 1)
		choices.item_selected.connect(_equip.bind(choices, slot))
		_loadout.add_child(choices)
	if _train_move.selected < 0 and _train_move.item_count > 0:
		_train_move.select(0)
	_update_training_buttons()

func _update_training_buttons() -> void:
	var can_train := progress.available_points() > 0
	_train_health.disabled = not can_train
	_train_stamina.disabled = not can_train
	_train_move.disabled = not can_train or _train_move.item_count == 0
	_train_cost.disabled = _train_move.disabled

func _equip(index: int, choices: OptionButton, slot: int) -> void:
	if progress.equip(slot, String(choices.get_item_metadata(index))):
		_save()
		_show_preparation()

func _train(kind: StringName) -> void:
	var id := String(_train_move.get_selected_metadata()) if _train_move.selected >= 0 else ""
	if progress.train(kind, id):
		_save()
		_show_preparation()

func _start_encounter() -> void:
	var next := progress.next_encounter()
	var idx := next if next >= 0 else data.encounters.size() - 1
	_play_stage(idx)

func _play_stage(idx: int) -> void:
	if idx < 0 or idx >= data.encounters.size():
		return
	var encounter := data.encounters[idx]
	if _audio != null:
		_audio.play_stage_ambience(encounter.encounter_id)
	if cutscenes_enabled:
		var lines: Array[Dictionary] = CampaignCutscenesScript.pre_fight_lines(encounter, data.player)
		if not lines.is_empty():
			_play_cutscene(encounter.title, encounter.backdrop, lines, func() -> void: _start_bout(idx))
			return
	_start_bout(idx)

func _play_cutscene(title: String, backdrop: Texture2D, lines: Array[Dictionary], on_done: Callable) -> void:
	_preparation.hide()
	_academy.hide()
	_free_match_panel.hide()
	_result.hide()
	_arena_academy.hide()
	_cutscene_callback = on_done
	_cutscene.play(title, backdrop, lines, _portrait_for_character)

func _on_cutscene_finished() -> void:
	var cb := _cutscene_callback
	_cutscene_callback = Callable()
	if cb.is_valid():
		cb.call()

func _start_bout(index: int) -> void:
	if arena != null or _suspended_bout != null:
		return
	_active_index = index
	_with_trainer = false
	_is_free_match = false
	var encounter := data.encounters[index]
	var arena_scene := encounter.arena if encounter.arena != null else data.default_arena
	arena = arena_scene.instantiate() as CombatArena
	if encounter.backdrop != null:
		arena.set_backdrop(encounter.backdrop)
	var rival := encounter.rival
	if encounter.ai_override != null:
		rival = rival.duplicate() as FighterCharacterData
		rival.ai_profile = encounter.ai_override
	if rival != null and rival.ai_profile != null:
		rival = rival.duplicate() as FighterCharacterData
		var scaled_ai := rival.ai_profile.duplicate() as RivalAIProfile
		var tier := clampi(index + 1, 1, 6)
		var step := float(tier - 1)
		scaled_ai.difficulty_tier = maxi(scaled_ai.difficulty_tier, tier)
		scaled_ai.reaction_delay = maxf(0.08, scaled_ai.reaction_delay * (1.0 - 0.12 * step))
		scaled_ai.decision_interval = maxf(0.09, scaled_ai.decision_interval * (1.0 - 0.10 * step))
		scaled_ai.sequence_pause = maxf(0.08, scaled_ai.sequence_pause * (1.0 - 0.11 * step))
		scaled_ai.dodge_chance = minf(0.68, scaled_ai.dodge_chance + 0.07 * step)
		scaled_ai.sequence_limit = clampi(scaled_ai.sequence_limit + (1 if tier >= 3 else 0) + (1 if tier >= 5 else 0), 1, 4)
		rival.ai_profile = scaled_ai
		rival.max_health = roundf(rival.max_health * (1.0 + 0.06 * step))
		rival.power_multiplier *= (1.0 + 0.04 * step)
		rival.stamina_recovery_rate *= (1.0 + 0.05 * step)
	arena.configure_match(progress.player_for_bout(), rival, progress.loadout_for_bout(), encounter.visual_scale)
	if _audio != null:
		_audio.play_stage_ambience(encounter.encounter_id)
	_enter_arena(encounter.title)

func _enter_arena(title: String, best_of_three: bool = true) -> void:
	_reset_engine_state()
	arena.best_of_three = best_of_three
	arena.bout_finished.connect(_on_bout_finished)
	add_child(arena)
	arena.hud.show_encounter(title, arena.fighter)
	_preparation.hide()
	_academy.hide()
	_free_match_panel.hide()
	_result.hide()
	%PauseMenu.hide()
	var hud_cmds := arena.hud.get_node_or_null("CommandsButton") as Control
	if hud_cmds != null:
		hud_cmds.hide()
	_arena_academy.text = "Configurações [Esc]"
	_arena_academy.show()

func _toggle_pause_menu() -> void:
	if arena == null or _result.visible:
		return
	if (%PauseMenu as Control).visible:
		_close_pause_menu()
	else:
		_open_pause_menu()

func _open_pause_menu() -> void:
	if arena == null:
		return
	get_tree().paused = true
	(%PauseRestart as Button).visible = not _with_trainer
	(%PauseMusicSlider as HSlider).value = AudioManagerScript.music_volume
	(%PauseSfxSlider as HSlider).value = AudioManagerScript.sfx_volume
	_refresh_fullscreen_button()
	(%PauseMenu as Control).show()
	(%PauseResume as Button).grab_focus()

func _is_fullscreen() -> bool:
	var mode := DisplayServer.window_get_mode()
	return mode == DisplayServer.WINDOW_MODE_FULLSCREEN or mode == DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN

func _toggle_fullscreen() -> void:
	if DisplayServer.get_name() != "headless":
		DisplayServer.window_set_mode(
			DisplayServer.WINDOW_MODE_WINDOWED if _is_fullscreen() else DisplayServer.WINDOW_MODE_FULLSCREEN
		)
	_refresh_fullscreen_button()

func _refresh_fullscreen_button() -> void:
	var btn := get_node_or_null("%PauseFullscreen") as Button
	if btn != null:
		btn.text = "Tela Cheia: %s (F10)" % ("Ligada" if _is_fullscreen() else "Desligada")

func _close_pause_menu() -> void:
	(%PauseMenu as Control).hide()
	if get_tree() != null:
		get_tree().paused = false

func _pause_restart() -> void:
	_close_pause_menu()
	_retry_bout()

func _pause_exit() -> void:
	_close_pause_menu()
	_clear_arena()
	if _suspended_bout != null:
		remove_child(_suspended_bout)
		_suspended_bout.queue_free()
		_suspended_bout = null
	_reset_engine_state()
	if _audio != null:
		_audio.stop_ambience()
	_with_trainer = false
	_is_free_match = false
	_active_index = -1
	_show_preparation()
	_start_button.grab_focus()

func _visit_academy() -> void:
	if _result.visible:
		_return_to_preparation()
		return
	if _academy.visible:
		_close_academy()
		return
	if arena != null:
		if _with_trainer:
			_return_to_preparation()
			return
		_suspended_bout = arena
		_suspended_process_mode = arena.process_mode
		arena.process_mode = Node.PROCESS_MODE_DISABLED
		arena.hide()
		arena.hud.hide()
		arena = null
	_show_academy()

func _show_academy() -> void:
	_preparation.hide()
	_free_match_panel.hide()
	_result.hide()
	_arena_academy.hide()
	_lesson_picker.clear()
	_lesson_picker.add_item("Fundamentos de combate")
	var known := progress.known_techniques()
	var available := data.starting_techniques.duplicate()
	available.append_array(progress.reward_techniques())
	for move in available:
		var verb := "Praticar" if move in known else "Aprender"
		_lesson_picker.add_item("%s · %s" % [verb, move.display_name])
		_lesson_picker.set_item_metadata(_lesson_picker.item_count - 1, move)
	_lesson_picker.add_item("Clinch · Agarrar e disputar a joelhada")
	_lesson_picker.set_item_metadata(_lesson_picker.item_count - 1, FighterBase.CLINCH_ENTRY)
	_lesson_picker.select(0)
	%CloseAcademy.text = "Retomar luta" if _suspended_bout != null else "Voltar à preparação"
	%AcademyNotice.text = _save_error
	%AcademyNotice.visible = not _save_error.is_empty()
	_academy.show()
	%StartLesson.grab_focus()

func _close_academy() -> void:
	_academy.hide()
	if _suspended_bout == null:
		_show_preparation()
		%Practice.grab_focus()
		return
	arena = _suspended_bout
	_suspended_bout = null
	arena.process_mode = _suspended_process_mode
	arena.show()
	arena.hud.show()
	_with_trainer = false
	_arena_academy.text = "Academia [Esc]"
	_arena_academy.show()

func _start_lesson() -> void:
	_start_training(true, _lesson_picker.get_selected_metadata() as FighterMoveData)

func _start_training(lesson: bool, technique: FighterMoveData) -> void:
	if arena != null:
		return
	_with_trainer = true
	arena = data.default_arena.instantiate() as CombatArena
	var loadout := progress.loadout_for_bout()
	if technique != null and technique != FighterBase.CLINCH_ENTRY:
		var practice_move := technique.duplicate() as FighterMoveData
		if practice_move.cooldown_duration <= 0.0:
			practice_move.cooldown_duration = data.default_technique_cooldown
		loadout.assign([practice_move])
	arena.configure_match(progress.player_for_bout(), data.trainer, loadout, 1.28)
	if _audio != null:
		_audio.play_stage_ambience(&"prologo")
	if lesson:
		(arena.get_node("Fighter") as FighterBase).position.x = 484.0
		(arena.get_node("Opponent") as FighterBase).position.x = 652.0
	_enter_arena("Aula de golpes" if lesson else "Mano a mano com o Treinador", not lesson)
	if lesson:
		var drill := TrainerLesson.new()
		drill.completed.connect(_on_lesson_completed)
		arena.add_child(drill)
		drill.start(arena, technique)

func _show_free_match() -> void:
	_preparation.hide()
	_academy.hide()
	_free_match_panel.hide()
	_result.hide()
	_arena_academy.hide()
	if _player_picker.item_count == 0:
		for path in ROSTER_PATHS:
			var fighter_res := load(path) as FighterCharacterData
			if fighter_res == null:
				continue
			_player_picker.add_item(fighter_res.display_name)
			_player_picker.set_item_metadata(_player_picker.item_count - 1, fighter_res)
			_opponent_picker.add_item(fighter_res.display_name)
			_opponent_picker.set_item_metadata(_opponent_picker.item_count - 1, fighter_res)
		if _player_picker.item_count > 0:
			_player_picker.select(0)
		if _opponent_picker.item_count > 1:
			_opponent_picker.select(1)
	if _stage_picker.item_count == 0:
		_stage_picker.add_item("Arena padrão")
		_stage_picker.set_item_metadata(0, null)
		for encounter in data.encounters:
			if encounter.backdrop != null:
				_stage_picker.add_item(encounter.title)
				_stage_picker.set_item_metadata(_stage_picker.item_count - 1, encounter.backdrop)
		_stage_picker.select(0)
	var free_music := %FreeMusicPicker as OptionButton
	if free_music != null and free_music.item_count == 0 and _audio != null:
		free_music.add_item("Padrão do cenário")
		free_music.set_item_metadata(0, -1)
		for i in _audio.track_count():
			free_music.add_item(_audio.track_label(i))
			free_music.set_item_metadata(free_music.item_count - 1, i)
		free_music.select(0)
	if _free_mode_picker.item_count == 0:
		_free_mode_picker.add_item("1 Jogador (vs IA)")
		_free_mode_picker.set_item_metadata(0, false)
		_free_mode_picker.add_item("2 Jogadores (Player 2)")
		_free_mode_picker.set_item_metadata(1, true)
		_free_mode_picker.select(0)
	_refresh_free_match_mode()
	_refresh_free_match_cards()
	_refresh_free_match_backdrop()
	_free_match_panel.show()
	%StartFreeMatch.grab_focus()

func _is_free_match_player_two() -> bool:
	return _free_mode_picker != null and _free_mode_picker.selected >= 0 and bool(_free_mode_picker.get_selected_metadata())

func _refresh_free_match_mode() -> void:
	var is_p2 := _is_free_match_player_two()
	if _free_mode_hint != null:
		_free_mode_hint.visible = is_p2
	var p_label := _free_match_panel.get_node_or_null("Center/Panel/Content/Fighters/PlayerSide/PlayerLabel") as Label
	var o_label := _free_match_panel.get_node_or_null("Center/Panel/Content/Fighters/OpponentSide/OpponentLabel") as Label
	if p_label != null:
		p_label.text = "Player 1" if is_p2 else "Seu lutador"
	if o_label != null:
		o_label.text = "Player 2" if is_p2 else "Adversário"

func _swap_free_match() -> void:
	var p_idx := _player_picker.selected
	var o_idx := _opponent_picker.selected
	if p_idx >= 0 and o_idx >= 0:
		_player_picker.select(o_idx)
		_opponent_picker.select(p_idx)
		_refresh_free_match_cards()

func _refresh_free_match_backdrop() -> void:
	var backdrop := _stage_picker.get_selected_metadata() as Texture2D
	if backdrop != null:
		_free_match_panel.get_node("Backdrop").texture = backdrop
	else:
		_free_match_panel.get_node("Backdrop").texture = _preparation.get_node("Backdrop").texture

func _refresh_free_match_cards() -> void:
	var p_char := _player_picker.get_selected_metadata() as FighterCharacterData
	var o_char := _opponent_picker.get_selected_metadata() as FighterCharacterData
	_player_portrait.texture = _portrait_for_character(p_char)
	_opponent_portrait.texture = _portrait_for_character(o_char)
	_player_info.text = _summary_for_character(p_char)
	_opponent_info.text = _summary_for_character(o_char)

func _portrait_for_character(character: FighterCharacterData) -> Texture2D:
	if character == null:
		return null
	if character.character_id == &"khairo":
		var atlas := AtlasTexture.new()
		atlas.atlas = preload("res://img khairo/tecnicas/khairo_jab.png")
		atlas.region = Rect2(120, 10, 270, 290)
		atlas.filter_clip = true
		return atlas
	if character.character_id == &"treinador":
		var atlas := AtlasTexture.new()
		atlas.atlas = preload("res://img khairo/trainer/treinador_atlas.png")
		atlas.region = Rect2(48, 0, 410, 460)
		atlas.filter_clip = true
		return atlas
	if character.presentation_scene != null:
		var node := character.presentation_scene.instantiate()
		var sheet := node.get("sheet") as Texture2D
		var regions: Variant = node.get("regions")
		node.free()
		if sheet != null and regions is Array and not (regions as Array).is_empty():
			var rect: Rect2i = regions[0]
			var atlas := AtlasTexture.new()
			atlas.atlas = sheet
			atlas.region = Rect2(rect.position.x, rect.position.y, rect.size.x, rect.size.y)
			atlas.filter_clip = true
			return atlas
	return null

func _free_match_loadout(character: FighterCharacterData) -> Array[FighterMoveData]:
	if character.character_id == &"khairo":
		return progress.loadout_for_bout()
	var moves: Array[FighterMoveData] = []
	if character.technique != null:
		moves.append(character.technique)
	moves.append_array(character.rival_techniques)
	var signature := character.signature_move
	if signature != null and not moves.has(signature):
		if moves.size() == 3:
			# Reserve a slot for the special while keeping Zairen's teep and intercept.
			moves.pop_front()
			moves.push_front(signature)
		else:
			moves.append(signature)
	return moves

func _summary_for_character(character: FighterCharacterData) -> String:
	if character == null:
		return ""
	var style := "Muay Thai" if character.character_id == &"khairo" else (character.ai_profile.style_name if character.ai_profile != null else "Lutador")
	var moves := PackedStringArray()
	for move in _free_match_loadout(character):
		if move != null:
			moves.append(move.display_name)
	var tech_line := "Técnicas: " + (", ".join(moves) if not moves.is_empty() else "Golpes básicos")
	return "%s  ·  Vida %d  ·  Mana %d\n%s" % [style, int(character.max_health), int(character.max_stamina), tech_line]

func _scale_for_character(character: FighterCharacterData) -> float:
	if character == null:
		return 1.55
	if character.character_id == &"khairo":
		return 2.35
	if character.character_id == &"treinador":
		return 1.28
	return 1.55

func _start_free_match() -> void:
	if arena != null or _suspended_bout != null:
		return
	var selected_player := _player_picker.get_selected_metadata() as FighterCharacterData
	var selected_opponent := _opponent_picker.get_selected_metadata() as FighterCharacterData
	if selected_player == null or selected_opponent == null:
		return
	_is_free_match = true
	_with_trainer = false
	arena = data.default_arena.instantiate() as CombatArena
	var stage_backdrop := _stage_picker.get_selected_metadata() as Texture2D
	if stage_backdrop != null:
		arena.set_backdrop(stage_backdrop)
	var p_data := selected_player.duplicate() as FighterCharacterData
	var r_data := selected_opponent.duplicate() as FighterCharacterData
	if data.basic_jab != null:
		for character in [p_data, r_data]:
			if character.character_id == &"khairo":
				character.light_attack = data.basic_jab
	var is_p2 := _is_free_match_player_two()
	if not is_p2:
		if r_data.ai_profile == null:
			var ai := RivalAIProfile.new()
			ai.style_name = "Muay Thai"
			ai.preferred_distance = Vector2(65, 94)
			ai.reaction_delay = 0.18
			ai.decision_interval = 0.14
			ai.heavy_preference = 0.45
			ai.sequence_limit = 3
			ai.dodge_chance = 0.35
			ai.difficulty_tier = 4
			r_data.ai_profile = ai
		else:
			var balanced_ai := r_data.ai_profile.duplicate() as RivalAIProfile
			balanced_ai.difficulty_tier = 4
			balanced_ai.reaction_delay = clampf(balanced_ai.reaction_delay * 0.80, 0.14, 0.24)
			balanced_ai.decision_interval = clampf(balanced_ai.decision_interval * 0.82, 0.12, 0.20)
			balanced_ai.dodge_chance = clampf(maxf(balanced_ai.dodge_chance, 0.28), 0.28, 0.45)
			balanced_ai.sequence_limit = maxi(balanced_ai.sequence_limit, 2)
			r_data.ai_profile = balanced_ai
	arena.configure_match(
		p_data, r_data, _free_match_loadout(p_data),
		_scale_for_character(r_data), _scale_for_character(p_data), _free_match_loadout(r_data),
		is_p2
	)
	if _audio != null:
		var free_music := %FreeMusicPicker as OptionButton
		var music_idx: int = int(free_music.get_selected_metadata()) if (free_music != null and free_music.selected >= 0) else -1
		if music_idx >= 0:
			_audio.play_free_match_track(music_idx)
		else:
			_audio.play_stage_ambience_by_index(_stage_picker.selected)
	var title := "Luta livre · %s vs %s (P2)" % [p_data.display_name, r_data.display_name] if is_p2 else "Luta livre · %s vs %s" % [p_data.display_name, r_data.display_name]
	_enter_arena(title)

func _on_lesson_completed(technique: FighterMoveData) -> void:
	_winner_label.text = "AULA CONCLUÍDA"
	_winner_label.show()
	var message := "Fundamentos concluídos" if technique == null else "%s praticado" % technique.display_name
	var unlocked_side_kick := progress.complete_first_training()
	var learned := technique != null and progress.learn_technique(String(technique.move_id))
	if unlocked_side_kick or learned:
		_save()
		if learned:
			message = "Técnica aprendida · %s" % technique.display_name
		if unlocked_side_kick:
			message += "\nChute Lateral liberado · Novo golpe especial!"
	_show_result(message, "Voltar à academia")

func _on_bout_finished(winner: FighterBase) -> void:
	if _winner_label != null and winner != null and winner.character_data != null:
		_winner_label.text = "%s VENCEU · %d × %d" % [
			winner.character_data.display_name.to_upper(), arena.player_rounds, arena.opponent_rounds,
		]
		_winner_label.show()
	if _with_trainer:
		var message := ""
		if winner == arena.fighter and not arena.fighter.resources.practice_mode and not progress.trainer_defeated and data.trainer.signature_move != null:
			progress.trainer_defeated = true
			_save()
			message = "%s liberado · Equipe na preparação" % data.trainer.signature_move.display_name
			if not _save_error.is_empty():
				message += "\n" + _save_error
		_show_result(message, "Voltar à academia")
		return
	if _is_free_match:
		_show_result("", "Voltar à preparação")
		return
	var won := winner == arena.fighter
	_last_bout_won = won
	var previous_level := progress.level()
	var resolved := progress.resolve_encounter(_active_index, won)
	_reward_label.text = ""
	if resolved:
		_save()
		var encounter := data.encounters[_active_index]
		if progress.level() > previous_level:
			_reward_label.text = "+%d XP   ·   Nível %d   ·   +1 ponto de treino" % [
				CampaignProgress.XP_PER_LEVEL, progress.level(),
			]
		elif progress.next_encounter() < 0:
			_reward_label.text = "Campanha concluída"
		var signature := encounter.rival.signature_move
		if not encounter.allow_defeat and won and signature != null:
			_reward_label.text += "\n%s liberado · Equipe na preparação" % signature.display_name
		var lessons := PackedStringArray()
		if encounter.reward != null:
			lessons.append(encounter.reward.display_name)
		for move in encounter.extra_lessons:
			lessons.append(move.display_name)
		if not lessons.is_empty():
			_reward_label.text += "\nAulas na academia · " + ", ".join(lessons)
		if not _save_error.is_empty():
			_reward_label.text += "\n" + _save_error

	var next_label := "Próxima preparação" if resolved and progress.next_encounter() >= 0 else "Voltar à preparação"
	_show_result(_reward_label.text, next_label)

func _show_result(message: String, next_label: String) -> void:
	arena.fighter.input_enabled = false
	arena.opponent.input_enabled = false
	if arena.hud != null and arena.hud.result_label != null:
		arena.hud.result_label.hide()
	_arena_academy.hide()
	_reward_label.text = message
	_reward_label.visible = not _reward_label.text.is_empty()
	_retry_button.visible = not _with_trainer
	_continue_button.text = next_label
	_result.show()
	_continue_button.grab_focus()

func _retry_bout() -> void:
	var was_free := _is_free_match
	var idx := _active_index
	_clear_arena()
	_reset_engine_state()
	if was_free:
		_start_free_match()
	elif idx >= 0:
		_start_bout(idx)
	else:
		_show_preparation()

func _clear_arena() -> void:
	if arena != null:
		remove_child(arena)
		arena.queue_free()
		arena = null

func _reset_engine_state() -> void:
	Engine.time_scale = 1.0
	if get_tree() != null:
		get_tree().paused = false
	for action in [
		&"move_left", &"move_right", &"jump", &"crouch", &"block",
		&"attack", &"straight", &"hook", &"kick", &"clinch",
		&"technique_1", &"technique_2", &"technique_3", &"technique_next",
		&"p2_move_left", &"p2_move_right", &"p2_jump", &"p2_crouch", &"p2_block",
		&"p2_attack", &"p2_straight", &"p2_hook", &"p2_kick", &"p2_clinch",
		&"p2_technique_1", &"p2_technique_2", &"p2_technique_3",
	]:
		if InputMap.has_action(action):
			Input.action_release(action)

func _return_to_preparation() -> void:
	_clear_arena()
	_reset_engine_state()
	if _with_trainer:
		if _audio != null:
			_audio.stop_ambience()
		_with_trainer = false
		_show_academy()
	else:
		var was_free := _is_free_match
		var idx := _active_index
		var won := _last_bout_won
		_is_free_match = false
		_active_index = -1
		if not was_free and cutscenes_enabled and idx >= 0 and idx < data.encounters.size():
			var encounter := data.encounters[idx]
			var post_lines: Array[Dictionary] = CampaignCutscenesScript.post_fight_lines(encounter, won, data.player)
			if not post_lines.is_empty():
				_play_cutscene(encounter.title, encounter.backdrop, post_lines, func() -> void:
					if _audio != null:
						_audio.stop_ambience()
					_show_preparation()
					_start_button.grab_focus()
				)
				return
		if _audio != null:
			_audio.stop_ambience()
		_show_preparation()
		_start_button.grab_focus()

func _toggle_commands_overlay() -> void:
	_commands_overlay.visible = not _commands_overlay.visible

func _close_commands_overlay() -> void:
	_commands_overlay.hide()

func _apply_menu_styles() -> void:
	var primary := StyleBoxFlat.new()
	primary.bg_color = Color(0.56, 0.16, 0.12, 0.92)
	primary.border_color = Color(0.99, 0.75, 0.34, 1.0)
	primary.border_width_left = 6
	primary.border_width_top = 1
	primary.border_width_right = 1
	primary.border_width_bottom = 1
	primary.set_corner_radius_all(4)
	primary.content_margin_left = 18
	var primary_hover := primary.duplicate() as StyleBoxFlat
	primary_hover.bg_color = Color(0.74, 0.22, 0.15, 1.0)
	_start_button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	_start_button.add_theme_stylebox_override("normal", primary)
	_start_button.add_theme_stylebox_override("hover", primary_hover)
	_start_button.add_theme_stylebox_override("focus", primary_hover)

	var secondary := StyleBoxFlat.new()
	secondary.bg_color = Color(0.08, 0.10, 0.14, 0.88)
	secondary.border_color = Color(0.32, 0.38, 0.48, 0.9)
	secondary.border_width_left = 4
	secondary.border_width_top = 1
	secondary.border_width_right = 1
	secondary.border_width_bottom = 1
	secondary.set_corner_radius_all(4)
	secondary.content_margin_left = 18
	var secondary_hover := secondary.duplicate() as StyleBoxFlat
	secondary_hover.bg_color = Color(0.14, 0.18, 0.24, 0.96)
	secondary_hover.border_color = Color(0.95, 0.72, 0.34, 1.0)
	for btn in [%Practice as Button, %FreeMatch as Button]:
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		btn.add_theme_stylebox_override("normal", secondary)
		btn.add_theme_stylebox_override("hover", secondary_hover)
		btn.add_theme_stylebox_override("focus", secondary_hover)

func _save() -> void:
	var error := progress.save(save_path)
	_save_error = "" if error == OK else "Não foi possível salvar o progresso."
