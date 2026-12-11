extends SceneTree
## Comprueba que el arte y el cuerpo físico coincidan y que la base sea sólida.

const TILED_GROUND := preload("res://scripts/world/tiled_platform_visual.gd")
const BASE_SPRITES := [&"muro_jardin", &"muro_santuario", &"muro_camara", &"Estrato",
	&"Fractura", &"FracturaInferior", &"repisa", &"Repisa", &"Pared"]

var moving_platform: Script
var checked := 0
var failures := 0

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var manager := root.get_node("GameManager")
	moving_platform = load("res://scripts/entities/moving_platform.gd")
	manager.instant_transitions = true
	for index in range(12):
		manager.goto_section(index, true)
		for frame in range(5):
			await physics_frame
			await process_frame
		root.get_node("GameUI").clear_dialogues()
		var bodies: Array[PhysicsBody2D] = []
		_collect_bodies(current_scene, bodies)
		for body in bodies:
			body.set_physics_process(false)
		await physics_frame
		await process_frame
		for body in bodies:
			if body.get_parent().name == &"Geometry" or body.get_script() == moving_platform:
				_check_platform(body, bodies)
	print("COLISIONES DE PLATAFORMA: %d cuerpos revisados, %d fallos" % [checked, failures])
	quit(0 if failures == 0 else 1)

func _collect_bodies(node: Node, bodies: Array[PhysicsBody2D]) -> void:
	if node is PhysicsBody2D:
		bodies.append(node)
	for child in node.get_children():
		_collect_bodies(child, bodies)

func _check_platform(body: PhysicsBody2D, bodies: Array[PhysicsBody2D]) -> void:
	checked += 1
	var collision := body.get_node("CollisionShape2D") as CollisionShape2D
	var shape := collision.shape as RectangleShape2D
	var area := Rect2(collision.position - shape.size * 0.5, shape.size)
	var art := _art_bounds(body)
	if art.has_area() and not area.is_equal_approx(art):
		_fail(body, "la colisión %s no coincide con el arte %s" % [area, art])
	if collision.one_way_collision:
		_fail(body, "la base funciona en una sola dirección")
	var excluded: Array[RID] = []
	for other in bodies:
		if other != body:
			excluded.append(other.get_rid())
	for fraction in [0.15, 0.50, 0.85]:
		var bottom := Vector2(area.position.x + area.size.x * fraction, area.end.y)
		_check_ray(body, bottom, Vector2.UP, excluded)
	var lower_y := area.end.y - minf(5.0, area.size.y * 0.25)
	_check_ray(body, Vector2(area.position.x, lower_y), Vector2.RIGHT, excluded)
	_check_ray(body, Vector2(area.end.x, lower_y), Vector2.LEFT, excluded)

func _art_bounds(body: PhysicsBody2D) -> Rect2:
	if body.get_script() == moving_platform:
		return Rect2(0, 0, body.width, moving_platform.PLATFORM_DEPTH)
	var area := Rect2()
	if body.get_script() == TILED_GROUND:
		for point in body.get_node("Blockout").polygon:
			area = area.expand(point)
		if area.size.y >= 48.0:
			area.size.y = TILED_GROUND.CLIFF_BOTTOM - body.position.y
		return area
	for child in body.get_children():
		if child is Sprite2D and child.name in BASE_SPRITES:
			var rect: Rect2 = child.transform * child.get_rect()
			area = area.merge(rect) if area.has_area() else rect
			# La base texturizada comienza debajo de la cornisa, en y = 0.
			area = area.expand(Vector2(area.position.x, 0))
	return area

func _check_ray(body: PhysicsBody2D, edge: Vector2, direction: Vector2, excluded: Array[RID]) -> void:
	var target := body.to_global(edge)
	var query := PhysicsRayQueryParameters2D.create(target - direction * 6, target + direction * 3, 1, excluded)
	var hit := body.get_world_2d().direct_space_state.intersect_ray(query)
	if hit.is_empty() or hit.collider != body or not hit.normal.is_equal_approx(-direction):
		_fail(body, "se puede entrar desde %s en %s" % [-direction, edge])

func _fail(body: PhysicsBody2D, message: String) -> void:
	failures += 1
	push_error("%s/%s: %s" % [current_scene.name, body.name, message])
