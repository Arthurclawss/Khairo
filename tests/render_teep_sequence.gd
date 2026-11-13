extends SceneTree

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	root.size = Vector2i(1400, 520)
	var packed := load("res://scenes/presentation/KhairoPresentation.tscn") as PackedScene
	var move := load("res://data/moves/teep_traseiro.tres") as FighterMoveData
	var phases := [FighterFSM.State.NEUTRAL, FighterFSM.State.ATTACK_STARTUP, FighterFSM.State.ATTACK_STARTUP, FighterFSM.State.ATTACK_ACTIVE, FighterFSM.State.ATTACK_RECOVERY, FighterFSM.State.ATTACK_RECOVERY, FighterFSM.State.ATTACK_RECOVERY]
	var progress := [0.0, 0.22, 0.62, 0.5, 0.42, 0.75, 1.0]
	var names := ["Guarda", "Carga", "Joelho", "Contato", "Recolhe", "Pouso", "Guarda"]
	for i in phases.size():
		var rig := packed.instantiate() as KhairoPresentation
		root.add_child(rig)
		rig.position = Vector2(95 + i * 195, 400)
		rig.scale = Vector2(2.2, 2.2)
		rig.present(0.0, phases[i], Vector2.ZERO, progress[i], move)
		var label := Label.new()
		label.text = names[i]
		label.position = Vector2(55 + i * 195, 435)
		root.add_child(label)
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://tmp/teep_sequence.png")
	quit()
