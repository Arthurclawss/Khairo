extends SceneTree

const GUARD_OUTPUT_PATH := "C:/tmp/khairo_combat_preview.png"
const PUNCH_OUTPUT_PATH := "C:/tmp/khairo_punch_preview.png"
const KICK_OUTPUT_PATH := "C:/tmp/khairo_kick_preview.png"

func _initialize() -> void:
	_capture.call_deferred()

func _capture() -> void:
	var packed := load("res://scenes/CombatScene.tscn") as PackedScene
	if packed == null:
		push_error("Preview could not load CombatScene.")
		quit(1)
		return
	var arena := packed.instantiate()
	var fighter := arena.get_node("Fighter") as FighterBase
	fighter.position = Vector2(576.0, 440.0)
	fighter.visual_scale = 3.0
	arena.get_node("Opponent").visible = false
	arena.get_node("UI").visible = false
	root.add_child(arena)
	await process_frame
	await process_frame
	await RenderingServer.frame_post_draw
	var image := root.get_viewport().get_texture().get_image()
	var error := image.save_png(GUARD_OUTPUT_PATH)
	if error != OK:
		push_error("Preview could not be saved: %s" % error_string(error))
		quit(1)
		return

	fighter.set_physics_process(false)
	fighter.presentation.present(
		0.0,
		FighterFSM.State.ATTACK_ACTIVE,
		Vector2.ZERO,
		1.0,
		fighter.character_data.light_attack
	)
	await process_frame
	await RenderingServer.frame_post_draw
	image = root.get_viewport().get_texture().get_image()
	error = image.save_png(PUNCH_OUTPUT_PATH)
	if error != OK:
		push_error("Punch preview could not be saved: %s" % error_string(error))
		quit(1)
		return

	fighter.presentation.present(
		0.0,
		FighterFSM.State.ATTACK_ACTIVE,
		Vector2.ZERO,
		0.0,
		fighter.character_data.heavy_attack
	)
	await process_frame
	await RenderingServer.frame_post_draw
	image = root.get_viewport().get_texture().get_image()
	error = image.save_png(KICK_OUTPUT_PATH)
	if error != OK:
		push_error("Kick preview could not be saved: %s" % error_string(error))
		quit(1)
		return
	print("[PREVIEW] Saved: ", GUARD_OUTPUT_PATH)
	print("[PREVIEW] Saved: ", PUNCH_OUTPUT_PATH)
	print("[PREVIEW] Saved: ", KICK_OUTPUT_PATH)
	quit()
