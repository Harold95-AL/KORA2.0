extends SceneTree

var failures := 0
var ui: Node
var gm: Node

func _initialize() -> void:
	call_deferred("run")

func check(condition: bool, description: String) -> void:
	if not condition:
		failures += 1
		push_error(description)

func wait(seconds: float) -> void:
	await create_timer(seconds).timeout

func aim_camera(player: Node2D, point: Vector2) -> void:
	player.global_position = point
	player.set("camera_initialized", false)
	player.call("_update_camera")
	root.get_camera_2d().force_update_scroll()

func capture(file: String) -> void:
	if not "--capture" in OS.get_cmdline_user_args():
		return
	await RenderingServer.frame_post_draw
	var result := root.get_texture().get_image().save_png("res://.local/interfaz-" + file + ".png")
	check(result == OK, "Se guarda la captura de " + file)

func run() -> void:
	ui = root.get_node("GameUI")
	gm = root.get_node("GameManager")
	gm.instant_transitions = true
	gm.goto_section(3, true)
	await wait(0.2)
	var player = current_scene.get_node("Player")
	player.set_physics_process(false)
	for actor in current_scene.get_node("Entities").get_children():
		if actor.is_in_group("enemies"):
			actor.set_physics_process(false)
	ui.toast("En espera")
	await wait(0.15)
	check(ui.objectives.is_announcing() and not ui.notice.visible and ui.notices.size() == 1,
		"El objetivo reserva el espacio y el aviso secundario espera")
	var beacon := current_scene.get_node("Entities/Checkpoint6") as Area2D
	beacon.call("_entered", player)
	await wait(0.22)
	check(ui.checkpoint_label.visible and ui.notices.size() == 1 and not beacon.has_node("Label"),
		"La baliza usa un pulso y microtexto en el mundo")
	await capture("jardines-entrada")
	await wait(2.15)
	check(not ui.objectives.is_announcing() and ui.notice.visible and not ui.checkpoint_label.visible,
		"El rastreador compacto deja pasar el aviso al terminar el anuncio")
	ui.clear_dialogues()

	# El mismo aviso permanece visible al quedarse quieto, al correr y durante un salto.
	aim_camera(player, Vector2(178, 258))
	await wait(0.24)
	var plates := root.get_node("DisplaySettings").get("plates") as CanvasLayer
	var hint: Control
	for plate in plates.get_children():
		if plate.get("source").name == "Sign5":
			hint = plate
	check(is_instance_valid(hint) and hint.visible, "El salto activa el tutorial desde más arriba")
	await capture("jardines-tutorial")
	await wait(3.0)
	check(hint.visible, "El tutorial sigue visible mientras Kora permanece en su zona")
	player.motion.is_dashing = true
	await wait(0.3)
	check(not hint.visible, "Completar el dash retira la pista")
	player.motion.is_dashing = false

	var terminal := current_scene.get_node("Entities/InteractiveTerminal1") as Node2D
	aim_camera(player, terminal.global_position + Vector2(-53, -78))
	await wait(0.25)
	check(ui.prompt_row.visible and ui.prompt_target == terminal,
		"La interacción permanece disponible al pasar por encima del objeto")
	await capture("jardines-interaccion")
	aim_camera(player, terminal.global_position + Vector2(-120, 0))
	await wait(0.25)
	check(not ui.prompt_row.visible, "El prompt se desvanece al salir del alcance")

	var story_trigger := (load("res://scenes/entities/StoryTrigger.tscn") as PackedScene).instantiate() as Area2D
	story_trigger.set("story_id", "STORY_06")
	story_trigger.position = Vector2(500, 330)
	current_scene.add_child(story_trigger)
	aim_camera(player, Vector2(600, 244))
	await wait(0.3)
	check(ui.dialogue_panel.visible and ui.current.title == "El santuario responde",
		"El salto por el costado del área activa el eco")
	ui.clear_dialogues()
	ui.dialogue("Eco de paso", ["LUMA: Un mensaje que puede esperar."], false)
	var story: Dictionary = root.get_node("NarrativeManager").get("content")["STORY_11"]
	ui.dialogue(story.title, story.lines, true)
	ui.toast("Aviso tras el eco", 2.0)
	await wait(0.25)
	check(ui.current.title == story.title and paused and not ui.notice.visible and not ui.objectives.is_announcing(),
		"El diálogo importante se lee sin solaparse con los anuncios")
	var panel: PanelContainer = ui.dialogue_panel
	var body: Label = panel.get("body")
	var base := root.get_visible_rect()
	check(base.encloses(panel.get_global_rect()) and panel.position.y > 230.0,
		"El eco queda dentro del tercio inferior")
	check(body.get_line_count() == body.get_visible_line_count() and body.get_line_count() <= 4,
		"El bloque largo es visible completo")
	await capture("jardines-eco")
	for page in ui.current.lines:
		ui.advance_dialogue()
	check(ui.current.title == "Eco de paso" and not paused, "Al cerrar se recupera el eco en cola")
	ui.clear_dialogues()

	for entry: Dictionary in root.get_node("NarrativeManager").get("content").values():
		if not entry.has("lines"):
			continue
		var pages: Array[String] = panel.call("paginate", entry.lines)
		var source := " ".join(PackedStringArray(entry.lines))
		check(" ".join(pages) == source, "La paginación conserva el texto de " + entry.title)
		for index in pages.size():
			panel.call("set_page", entry.title, pages[index], index, pages.size(), true)
			await process_frame
			await process_frame
			check(body.get_line_count() <= 4 and body.get_line_count() == body.get_visible_line_count(),
				"Hasta 4 líneas completas para " + entry.title)
	print("UI GAMEPLAY: avisos, proximidad y ecos, %d fallos" % failures)
	quit(1 if failures else 0)
