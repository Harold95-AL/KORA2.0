extends SceneTree

var failures := 0

func _initialize() -> void:
	run.call_deferred()

func settle() -> void:
	for frame in range(4):
		await physics_frame
		await process_frame
	root.get_node("GameUI").clear_dialogues()

func verify(condition: bool, message: String) -> void:
	if not condition:
		failures += 1
		push_error(message)

func run() -> void:
	var game := root.get_node("GameManager")
	game.instant_transitions = true
	var patrol_count := 0
	for index in range(game.sections.size()):
		game.goto_section(index, true)
		await settle()
		var level := current_scene
		var exit := level.get_node("Entities/Exit")
		var original_count: int = level.remaining_patrols()
		patrol_count += original_count
		verify(original_count > 0, "El nivel %d registra sus patrullas" % index)
		for key in exit.required_keys:
			game.set_key(key)
		exit.interact()
		verify(not game.transitioning, "El sello bloquea el nivel %d incluso con su misión cumplida" % index)
		var enemy: Node2D = level.patrol_remaining.keys().front()
		enemy.take_hit(1000)
		verify(level.remaining_patrols() == original_count - 1, "La primera derrota cuenta una vez")
		var return_position: Vector2 = level.combat_return_position()
		exit.interact()
		await settle()
		level = current_scene
		verify(game.section_index == index, "El retorno al combate conserva el nivel")
		verify(game.checkpoints[str(index)] == return_position, "El retorno activa la baliza anterior")
		verify(level.remaining_patrols() == original_count - 1, "La primera derrota persiste al regresar")
		for survivor in level.patrol_remaining.keys():
			survivor.take_hit(1000)
		verify(level.remaining_patrols() == 0, "La última derrota abre el sello")
		game.respawn()
		await settle()
		verify(current_scene.remaining_patrols() == 0, "El sello abierto persiste al reaparecer")
		current_scene.get_node("Entities/Exit").interact()
		await settle()
		verify(current_scene.scene_file_path == ("res://levels/Epilogue.tscn" if index == game.sections.size() - 1 else game.sections[index + 1]["scene"]), "La salida habilitada avanza desde el nivel %d" % index)
	print("SELLOS: %d encuentros en %d niveles, %d fallos" % [patrol_count, game.sections.size(), failures])
	quit(1 if failures > 0 else 0)
