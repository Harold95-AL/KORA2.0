extends SceneTree

const SHOOTER_CLIPS := {
	"idle": 13, "patrol": 13, "warning": 13, "attack": 5,
	"rest": 5, "hurt": 5, "defeat": 9,
}
var failures := 0

func _initialize() -> void:
	run.call_deferred()

func check(condition: bool, description: String) -> void:
	if not condition:
		failures += 1
		push_error(description)

func run() -> void:
	var game := root.get_node("GameManager")
	var ui := root.get_node("GameUI")
	game.instant_transitions = true
	var count := 0
	var checked_palettes := {}
	for index in game.sections.size():
		game.goto_section(index, true)
		await process_frame
		await process_frame
		ui.clear_dialogues()
		var section: int = int(index) / 3 + 1
		for actor in current_scene.get_node("Entities").get_children():
			if "attack_style" not in actor or actor.attack_style != "ranged":
				continue
			count += 1
			var sprite := actor.get_node_or_null("CombatSprite") as AnimatedSprite2D
			check(is_instance_valid(sprite), "Tirador sin sprite en %s" % game.sections[index]["id"])
			if not is_instance_valid(sprite):
				continue
			var base_path := "res://assets/sprites/enemies/section_%d/ranged/" % section
			var untested: bool = not checked_palettes.has(section)
			for clip in SHOOTER_CLIPS:
				var frames := sprite.sprite_frames
				check(frames.get_frame_count(clip) == SHOOTER_CLIPS[clip], "Cantidad de fotogramas de %s en sección %d" % [clip, section])
				check(frames.get_animation_loop(clip) == (clip in ["idle", "patrol"]), "Bucle de %s en sección %d" % [clip, section])
				var first := frames.get_frame_texture(clip, 0) as AtlasTexture
				check(first.atlas.resource_path == base_path + clip + ".png", "Paleta de %s en sección %d" % [clip, section])
				if untested:
					var sheet := first.atlas.get_image()
					for frame_index in frames.get_frame_count(clip):
						var frame := frames.get_frame_texture(clip, frame_index) as AtlasTexture
						var region := Rect2i(frame.region)
						check(Rect2i(Vector2i.ZERO, sheet.get_size()).encloses(region) and region.size == Vector2i(64, 64),
							"Celda 64 × 64 de %s en sección %d" % [clip, section])
						check(sheet.get_region(region).get_used_rect().has_area(), "Celda con arte en %s de sección %d" % [clip, section])
			checked_palettes[section] = true

	game.goto_section(0, true)
	await process_frame
	await process_frame
	ui.clear_dialogues()
	var level := current_scene
	var shooter = level.get_node("Entities/BaseEnemy7")
	var sprite: AnimatedSprite2D = shooter.get_node("CombatSprite")
	shooter.set_physics_process(false)
	shooter.player = level.get_node("Player")
	shooter.mode = "patrol"
	shooter.take_hit(1)
	check(sprite.animation == &"hurt", "El daño activa la reacción del Tirador")
	shooter._warn()
	check(sprite.animation == &"warning" and is_equal_approx(shooter.timer, 0.55),
		"La puntería conserva el aviso de 0,55 s")
	shooter._attack()
	check(sprite.animation == &"attack" and is_equal_approx(shooter.timer, 0.22),
		"El disparo conserva su ventana de 0,22 s")
	var shots := 0
	var projectile_script := load("res://scripts/entities/projectile.gd")
	for entity in level.get_children():
		if entity.get_script() == projectile_script:
			shots += 1
			check(entity.damage == 2 and is_equal_approx(entity.velocity.length(), 300.0),
				"El pulso conserva el daño y la velocidad")
			var flight := entity.get_node_or_null("Flight") as AnimatedSprite2D
			check(is_instance_valid(flight) and flight.animation == &"flight",
				"El Tirador usa la hoja de vuelo al disparar")
			if is_instance_valid(flight):
				check(flight.sprite_frames.get_frame_count("flight") == 9 and flight.sprite_frames.get_animation_loop("flight"),
					"El vuelo usa nueve fotogramas en bucle")
				check(Vector2.LEFT.rotated(flight.rotation).dot(entity.velocity.normalized()) > 0.99,
					"El núcleo apunta en la dirección del disparo")
			entity.queue_free()
	check(shots == 1, "El fotograma de disparo no duplica el proyectil")
	var patrols: int = level.remaining_patrols()
	shooter.take_hit(1000)
	check(sprite.animation == &"defeat" and level.remaining_patrols() == patrols - 1,
		"La derrota se registra al empezar la animación")
	await create_timer(0.62).timeout
	check(not is_instance_valid(shooter), "El Tirador se libera al terminar la animación de derrota")
	await check_projectile_impacts(level, projectile_script, game)

	print("TIRADOR: %d instancias, %d paletas, vuelo e impactos, %d fallos" % [count, checked_palettes.size(), failures])
	quit(1 if failures else 0)

func check_projectile_impacts(level: Node2D, projectile_script: Script, game: Node) -> void:
	var player := level.get_node("Player") as Node2D
	player.set_physics_process(false)
	player.invulnerability = 0
	game.health = game.MAX_HEALTH
	var center := player.global_position + Vector2(0, -19)
	var shot := Node2D.new()
	shot.set_script(projectile_script)
	shot.use_shooter_art = true
	shot.velocity = Vector2(-300, 0)
	shot.position = center + Vector2(42, 0)
	level.add_child(shot)
	await create_timer(0.13).timeout
	var impact := level.get_node_or_null("Impact") as AnimatedSprite2D
	check(not is_instance_valid(shot) and game.health == game.MAX_HEALTH - 2, "El pulso hace daño una vez y desaparece")
	check(is_instance_valid(impact) and is_equal_approx(impact.global_position.y, center.y), "Impacto en el punto de contacto con el jugador")
	if is_instance_valid(impact):
		check(impact.sprite_frames.get_frame_count("impact") == 5 and not impact.sprite_frames.get_animation_loop("impact"),
			"El impacto dura cinco fotogramas y se reproduce una vez")
	await create_timer(0.25).timeout
	check(not is_instance_valid(impact), "El efecto de impacto desaparece al terminar")

	var wall := StaticBody2D.new()
	wall.position = center + Vector2(105, 0)
	var body_shape := CollisionShape2D.new()
	var wall_bounds := RectangleShape2D.new()
	wall_bounds.size = Vector2(8, 42)
	body_shape.shape = wall_bounds
	wall.add_child(body_shape)
	level.add_child(wall)
	await physics_frame
	shot = Node2D.new()
	shot.set_script(projectile_script)
	shot.use_shooter_art = true
	shot.velocity = Vector2(300, 0)
	shot.position = center + Vector2(65, 0)
	level.add_child(shot)
	await create_timer(0.15).timeout
	impact = level.get_node_or_null("Impact") as AnimatedSprite2D
	check(not is_instance_valid(shot) and is_instance_valid(impact)
		and is_equal_approx(impact.global_position.x, wall.global_position.x - 4), "El impacto se queda en la cara del muro")
	check(game.health == game.MAX_HEALTH - 2, "El destello en el muro es un efecto visual")
