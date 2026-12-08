extends Node2D
## Cada .tscn contiene su geometría, entidades y capas editables.
@export var section_index: int = 0
@export var bounds := Rect2(0, 0, 4800, 720)
@export var palette := Color("283d59")
@export var entry_story: String = ""
@export var entry_hint: String = ""
@export var show_blockout_backdrop := true
@onready var player: KoraPlayer = $Player
var puzzle_progress: int = 0
var patrol_total := 0
var patrol_remaining: Dictionary[Node2D, Vector2] = {}
var entry_position := Vector2.ZERO
const PUZZLE_ORDER: Array[int] = [1, 3, 2]
var _objective_entities: Dictionary[String, Node2D] = {}
var _resonators: Dictionary[int, Node2D] = {}

func _ready() -> void:
	entry_position = player.global_position
	player.global_position = _validated_spawn(GameManager.enter_section(section_index, entry_position))
	_register_entities()
	player.spawn_position = player.global_position
	player.respawn_y = bounds.end.y + 100.0
	var camera: Camera2D = $Player/Camera2D
	camera.limit_left = int(bounds.position.x)
	camera.limit_right = int(bounds.end.x)
	camera.limit_top = int(bounds.position.y)
	camera.limit_bottom = int(bounds.end.y)
	camera.reset_smoothing()
	queue_redraw()
	if not entry_story.is_empty():
		NarrativeManager.call_deferred("trigger", entry_story)
	if not entry_hint.is_empty():
		GameUI.toast(entry_hint, 7.0)

func _validated_spawn(saved: Vector2) -> Vector2:
	if saved.is_equal_approx(entry_position):
		return entry_position
	for entity in $Entities.get_children():
		if entity.is_in_group("checkpoints") and saved.distance_to(entity.global_position) < 1.0:
			return entity.global_position
	GameManager.checkpoints.erase(str(section_index))
	GameManager.save_progress()
	return entry_position

func _register_entities() -> void:
	for entity in $Entities.get_children():
		if "state_key" in entity and not entity.state_key.is_empty():
			_objective_entities[entity.state_key] = entity
		if "order" in entity and entity.order > 0:
			_resonators[entity.order] = entity
		if not entity.has_signal("defeated") or not entity.is_in_group("enemies"):
			continue
		var enemy := entity as Node2D
		patrol_total += 1
		var key := "patrol_defeated/" + str(get_path_to(enemy))
		if GameManager.has_key(key):
			enemy.remove_from_group("enemies")
			enemy.queue_free()
			continue
		enemy.campaign_spawn = enemy.global_position
		enemy.campaign_fall_limit = bounds.end.y + 100.0
		patrol_remaining[enemy] = enemy.global_position
		enemy.defeated.connect(_patrol_defeated.bind(enemy, key))

func _patrol_defeated(enemy: Node2D, key: String) -> void:
	GameManager.set_key(key)
	patrol_remaining.erase(enemy)
	if patrol_remaining.is_empty():
		GameUI.toast("Sello de combate desactivado", 2.5)

func remaining_patrols() -> int:
	return patrol_remaining.size()

func nearest_patrol(origin: Vector2) -> Node2D:
	var closest: Node2D
	var distance := INF
	for enemy in patrol_remaining:
		if not is_instance_valid(enemy) or enemy.is_queued_for_deletion():
			continue
		var candidate := origin.distance_squared_to(enemy.global_position)
		if candidate < distance:
			distance = candidate
			closest = enemy
	return closest

func objective_target(key: String) -> Node2D:
	if key == "sequence" and puzzle_progress < PUZZLE_ORDER.size():
		return _resonators.get(PUZZLE_ORDER[puzzle_progress])
	if key == "exit":
		return get_node_or_null("Entities/Exit")
	return _objective_entities.get(key)

func combat_return_position() -> Vector2:
	# El descenso 3.3 avanza en vertical; los demás recorridos avanzan hacia la derecha.
	var axis := Vector2.AXIS_Y if section_index == 8 else Vector2.AXIS_X
	var earliest := INF
	for spawn in patrol_remaining.values():
		earliest = minf(earliest, spawn[axis])
	var anchor := entry_position
	for checkpoint in get_tree().get_nodes_in_group("checkpoints"):
		var position_on_route: float = checkpoint.global_position[axis]
		if position_on_route > anchor[axis] and position_on_route < earliest - 48.0:
			anchor = checkpoint.global_position
	return anchor

func resonate(order: int) -> void:
	if GameManager.has_key("sequence"):
		GameUI.toast("Secuencia ya establecida: I → III → II")
		return
	if order == PUZZLE_ORDER[puzzle_progress]:
		puzzle_progress += 1
		if puzzle_progress == 3:
			GameManager.set_key("sequence")
			NarrativeManager.trigger("PUZZLE_DONE")
	else:
		puzzle_progress = 0
		GameUI.toast("La secuencia se reinicia sin daño. Pista: I → III → II", 4.0)

func _draw() -> void:
	if not show_blockout_backdrop:
		return
	for x in range(int(bounds.position.x), int(bounds.end.x), 160):
		var top := 100.0 + sin(float(x) * 0.003) * 70.0
		draw_colored_polygon(PackedVector2Array([
			Vector2(x, bounds.end.y), Vector2(x + 60, top),
			Vector2(x + 145, bounds.end.y)]), Color(palette, 0.22))
	for y in range(160, int(bounds.end.y), 160):
		draw_line(Vector2(bounds.position.x, y), Vector2(bounds.end.x, y), Color(palette, 0.12))

