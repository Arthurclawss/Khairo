class_name CutsceneOverlay
extends Control

signal finished

var _lines: Array[Dictionary] = []
var _index: int = 0
var _portrait_resolver: Callable
var _default_backdrop: Texture2D
var _char_progress: float = 0.0
var _full_text: String = ""
var _typing: bool = false
var _tween: Tween

var _backdrop: TextureRect
var _scrim: ColorRect
var _flash: ColorRect
var _stage_label: Label
var _skip_button: Button
var _speaker_portrait: TextureRect
var _bottom_panel: PanelContainer
var _speaker_label: Label
var _dialogue_label: Label
var _hint_label: Label

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	hide()
	_build_ui()

func _build_ui() -> void:
	_backdrop = TextureRect.new()
	_backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_backdrop.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_backdrop.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_backdrop)

	_scrim = ColorRect.new()
	_scrim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_scrim.color = Color(0.05, 0.06, 0.09, 0.45)
	_scrim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_scrim)

	_flash = ColorRect.new()
	_flash.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_flash.color = Color(1.0, 0.96, 0.88, 0.0)
	_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_flash)

	var layout := VBoxContainer.new()
	layout.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layout.add_theme_constant_override("separation", 0)
	layout.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(layout)

	var top_margin := MarginContainer.new()
	top_margin.add_theme_constant_override("margin_left", 28)
	top_margin.add_theme_constant_override("margin_top", 20)
	top_margin.add_theme_constant_override("margin_right", 28)
	top_margin.add_theme_constant_override("margin_bottom", 8)
	top_margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layout.add_child(top_margin)

	var top_bar := HBoxContainer.new()
	top_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_margin.add_child(top_bar)

	_stage_label = Label.new()
	_stage_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_stage_label.add_theme_font_size_override("font_size", 22)
	_stage_label.add_theme_color_override("font_color", Color(0.96, 0.95, 0.9, 1.0))
	_stage_label.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.8))
	_stage_label.add_theme_constant_override("shadow_offset_x", 2)
	_stage_label.add_theme_constant_override("shadow_offset_y", 2)
	top_bar.add_child(_stage_label)

	_skip_button = Button.new()
	_skip_button.text = "Pular [Esc]"
	_skip_button.custom_minimum_size = Vector2(130, 38)
	_skip_button.focus_mode = Control.FOCUS_NONE
	_skip_button.pressed.connect(skip)
	top_bar.add_child(_skip_button)

	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layout.add_child(spacer)

	# Full-width white bottom panel ("fundo branco pegando a parte inferior completa")
	_bottom_panel = PanelContainer.new()
	_bottom_panel.custom_minimum_size = Vector2(0, 192)
	_bottom_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_bottom_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.98, 0.98, 0.99, 0.97)
	style.border_color = Color(0.12, 0.14, 0.18, 1.0)
	style.border_width_top = 4
	style.content_margin_left = 36
	style.content_margin_right = 320
	style.content_margin_top = 20
	style.content_margin_bottom = 18
	_bottom_panel.add_theme_stylebox_override("panel", style)
	layout.add_child(_bottom_panel)

	var text_col := VBoxContainer.new()
	text_col.add_theme_constant_override("separation", 10)
	text_col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bottom_panel.add_child(text_col)

	_speaker_label = Label.new()
	_speaker_label.add_theme_font_size_override("font_size", 24)
	_speaker_label.add_theme_color_override("font_color", Color(0.75, 0.15, 0.12, 1.0))
	text_col.add_child(_speaker_label)

	_dialogue_label = Label.new()
	_dialogue_label.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_dialogue_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_dialogue_label.add_theme_font_size_override("font_size", 22)
	_dialogue_label.add_theme_color_override("font_color", Color(0.09, 0.11, 0.14, 1.0))
	text_col.add_child(_dialogue_label)

	_hint_label = Label.new()
	_hint_label.text = "Clique ou pressione Enter / Espaço para continuar"
	_hint_label.add_theme_font_size_override("font_size", 14)
	_hint_label.add_theme_color_override("font_color", Color(0.38, 0.42, 0.48, 1.0))
	text_col.add_child(_hint_label)

	# Active speaker portrait in the bottom-right corner
	_speaker_portrait = TextureRect.new()
	_speaker_portrait.anchor_left = 1.0
	_speaker_portrait.anchor_top = 1.0
	_speaker_portrait.anchor_right = 1.0
	_speaker_portrait.anchor_bottom = 1.0
	_speaker_portrait.offset_left = -300.0
	_speaker_portrait.offset_top = -350.0
	_speaker_portrait.offset_right = -24.0
	_speaker_portrait.offset_bottom = -8.0
	_speaker_portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_speaker_portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_speaker_portrait.flip_h = true
	_speaker_portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_speaker_portrait)

func play(title: String, backdrop: Texture2D, lines: Array[Dictionary], portrait_resolver: Callable) -> void:
	if lines.is_empty():
		finished.emit()
		return
	focus_mode = Control.FOCUS_ALL
	_stage_label.text = title
	_default_backdrop = backdrop
	_backdrop.texture = backdrop
	_backdrop.scale = Vector2.ONE
	_lines = lines
	_portrait_resolver = portrait_resolver
	_index = 0
	show()
	_show_line(0)
	grab_focus()

func advance() -> void:
	if not visible:
		return
	if _typing:
		_typing = false
		_dialogue_label.visible_characters = -1
		return
	_index += 1
	if _index >= _lines.size():
		_release_cutscene_inputs()
		hide()
		finished.emit()
		return
	_show_line(_index)

func skip() -> void:
	if not visible:
		return
	_typing = false
	_release_cutscene_inputs()
	hide()
	finished.emit()

func _release_cutscene_inputs() -> void:
	for action in [&"jump", &"ui_accept", &"ui_cancel"]:
		if InputMap.has_action(action):
			Input.action_release(action)

func current_speaker_name() -> String:
	return _speaker_label.text

func current_text() -> String:
	return _full_text

func current_portrait() -> Texture2D:
	return _speaker_portrait.texture

func _process(delta: float) -> void:
	if not visible or not _typing:
		return
	_char_progress += delta * 55.0
	var count := int(_char_progress)
	if count >= _full_text.length():
		_dialogue_label.visible_characters = -1
		_typing = false
	else:
		_dialogue_label.visible_characters = count

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		accept_event()
		advance()

func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if event.is_action_pressed(&"ui_cancel"):
		get_viewport().set_input_as_handled()
		skip()
	elif event.is_action_pressed(&"ui_accept"):
		get_viewport().set_input_as_handled()
		advance()

func _show_line(idx: int) -> void:
	var entry: Dictionary = _lines[idx]
	_speaker_label.text = String(entry.get("name", ""))
	_full_text = String(entry.get("text", ""))
	_dialogue_label.text = _full_text
	_dialogue_label.visible_characters = 0
	_char_progress = 0.0
	_typing = true

	var scene_image := entry.get("scene_image") as Texture2D
	var char_data := entry.get("character") as FighterCharacterData
	var tex: Texture2D = null
	if scene_image == null and char_data != null and _portrait_resolver.is_valid():
		tex = _portrait_resolver.call(char_data) as Texture2D
	_speaker_portrait.texture = tex
	_speaker_portrait.visible = tex != null

	if _tween != null and _tween.is_valid():
		_tween.kill()
	_tween = create_tween()

	if scene_image != null:
		_backdrop.texture = scene_image
		_scrim.color.a = 0.14
		_backdrop.pivot_offset = _backdrop.size * 0.5
		_backdrop.scale = Vector2.ONE
		_tween.parallel().tween_property(_backdrop, "scale", Vector2(1.06, 1.06), 2.4).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	else:
		_backdrop.texture = _default_backdrop
		_backdrop.scale = Vector2.ONE
		_scrim.color.a = 0.45
		_speaker_portrait.modulate.a = 0.0
		_speaker_portrait.offset_left = -260.0
		_speaker_portrait.offset_right = 16.0
		_tween.parallel().tween_property(_speaker_portrait, "modulate:a", 1.0, 0.16)
		_tween.parallel().tween_property(_speaker_portrait, "offset_left", -300.0, 0.18).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		_tween.parallel().tween_property(_speaker_portrait, "offset_right", -24.0, 0.18).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)

	if entry.get("cue", &"") == &"turnaround":
		_flash.color.a = 0.78
		_tween.parallel().tween_property(_flash, "color:a", 0.0, 0.45)
