extends SceneTree

var failures := 0
var game: Node
var ui: Node
var tracker: Control

func _initialize() -> void:
	run.call_deferred()

func check(condition: bool, description: String) -> void:
	if not condition:
		failures += 1
		push_error(description)

func settle() -> void:
	await create_timer(0.18).timeout

func open_level(index: int) -> void:
	game.goto_section(index, true)
	await settle()
	ui.clear_dialogues()
	await settle()

func run() -> void:
	game = root.get_node("GameManager")
	ui = root.get_node("GameUI")
	tracker = ui.objectives
	game.instant_transitions = true

	for index in range(game.sections.size()):
		await open_level(index)
		var section: Dictionary = game.sections[index]
		var first_key: String = section["tasks"][0]["key"]
		var tracker_label := tracker.get_node("Tracker/Acción") as Label
		var banner_label := tracker.get_node("Anuncio/Acción") as Label
		var zone_label := tracker.get_node("Anuncio/Zona") as Label
		check(tracker.current_step.get("key") == first_key, "El primer objetivo de %s está activo" % section["id"])
		check(tracker.get_node("Anuncio/Tipo").text == "NUEVO OBJETIVO", "Anuncio inicial de %s" % section["id"])
		check(not zone_label.text.is_empty(), "El anuncio inicial muestra la zona %s" % section["id"])
		for label: Label in [tracker_label, banner_label, zone_label]:
			var line_count := label.get_line_count()
			var visible_count := label.get_visible_line_count()
			check(visible_count == line_count, "Texto visible en %s: %s (%d de %d líneas)"
				% [section["id"], label.text, visible_count, line_count])
		check(not tracker.get_node("Tracker").visible, "Durante el anuncio solo aparece una versión del objetivo")
		for task: Dictionary in section["tasks"]:
			check(is_instance_valid(current_scene.objective_target(task["key"])), "Destino %s en %s" % [task["key"], section["id"]])
		check(is_instance_valid(current_scene.objective_target("exit")), "Salida en %s" % section["id"])

	await open_level(0)
	var announcement := tracker.get_node("Anuncio") as Control
	var banner_kind := announcement.get_node("Tipo") as Label
	check(tracker.current_step.get("counter") == "1/3", "1.1 empieza en el primer paso")
	await create_timer(2.8).timeout
	check(not announcement.visible and is_equal_approx(tracker.get_node("Tracker").modulate.a, 1.0),
		"El anuncio se recoge en la esquina")
	current_scene.objective_target("telemetry").interact()
	ui.clear_dialogues()
	await settle()
	check(tracker.current_step.get("counter") == "2/3", "Activar la terminal avanza el contador")
	check(banner_kind.text == "PASO COMPLETADO", "El aviso de éxito precede al siguiente objetivo")
	await create_timer(0.85).timeout
	check(banner_kind.text == "OBJETIVO ACTUALIZADO", "El anuncio muestra el paso actualizado")

	await open_level(4)
	game.set_key("clue")
	await settle()
	check(tracker.current_step.get("counter") == "1/3" and current_scene.objective_target("sequence").order == 1,
		"2.2 guía al resonador I")
	current_scene.resonate(1)
	await settle()
	check(tracker.current_step.get("counter") == "2/3" and current_scene.objective_target("sequence").order == 3,
		"2.2 guía del resonador I al III")
	current_scene.resonate(2)
	await settle()
	check(tracker.current_step.get("counter") == "1/3" and current_scene.objective_target("sequence").order == 1,
		"El error del puzle devuelve la guía al resonador I")

	await open_level(9)
	game.set_key("conduit")
	await settle()
	check(tracker.current_step.get("counter") == "1/3" and tracker.current_step.get("key") == "stabilizer_a",
		"4.1 agrupa los estabilizadores después del conducto")
	game.set_key("stabilizer_a")
	await settle()
	check(tracker.current_step.get("counter") == "2/3" and tracker.current_step.get("key") == "stabilizer_b",
		"El estabilizador B pasa a ser el destino")
	game.set_key("stabilizer_b")
	game.set_key("stabilizer_c")
	await settle()
	check(tracker.current_step.get("key") == "patrols", "La guía informa del sello de patrullas")
	var survivors: Array = current_scene.patrol_remaining.keys()
	check(current_scene.nearest_patrol(survivors[0].global_position) == survivors[0], "La guía elige al patrullero más cercano")
	var patrol_total: int = current_scene.patrol_total
	survivors[0].take_hit(1000)
	await settle()
	check(tracker.current_step.get("counter") == "1/%d" % patrol_total, "Las derrotas actualizan el contador del sello")
	for survivor in survivors.slice(1):
		survivor.take_hit(1000)
	await settle()
	check(tracker.current_step.get("key") == "exit", "Con el sello liberado, la guía señala la salida")
	var reminder := InputEventKey.new()
	reminder.physical_keycode = KEY_M
	reminder.pressed = true
	ui._unhandled_input(reminder)
	check(tracker._guide_for >= 4.9, "M vuelve a destacar el objetivo")

	check_marker_directions()
	game.menu()
	await settle()
	check(not tracker.visible, "El rastreador se oculta al volver al menú")
	print("OBJETIVOS: %d niveles, %d fallos" % [game.sections.size(), failures])
	quit(1 if failures else 0)

func check_marker_directions() -> void:
	var marker := tracker.get_node("Marcador")
	var player := Node2D.new()
	var target := Node2D.new()
	ui.add_child(player)
	ui.add_child(target)
	player.position = Vector2(320, 190)
	var safe := Rect2(16, 54, 608, 282)
	for direction in [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]:
		target.position = safe.get_center() + direction * 1000
		marker.follow(target, player, 0.0, Color.CYAN, safe, true, 0.2)
		check(marker.bearing.dot(direction) > 0.99 and safe.grow(1).has_point(marker.position),
			"Flecha en el margen seguro hacia %s" % direction)
	target.position = player.position + Vector2(155, 0)
	marker.follow(target, player, 0.0, Color.CYAN, safe, true, 0.2)
	check(marker.visible and marker.bearing == Vector2.ZERO, "Un objetivo en cámara usa un rombo")
	target.position = player.position + Vector2(10, 0)
	marker.follow(target, player, 0.0, Color.CYAN, safe, true, 0.2)
	check(not marker.visible, "El rombo se atenúa a corta distancia")
	player.queue_free()
	target.queue_free()
