extends Node2D
@export var arch_texture: Texture2D
@export var required_keys: PackedStringArray = []
@export var hint: String = "Completa los objetivos indicados arriba."
var player: Node2D
var title := "Continuar →"
var return_offer_until := 0

func _ready() -> void:
	add_to_group("interactables")

func can_interact() -> bool:
	return is_instance_valid(player) and player.global_position.distance_to(global_position) < 64.0

func interact() -> void:
	var section := get_tree().current_scene
	if section.has_method("remaining_patrols") and section.remaining_patrols() > 0:
		if Time.get_ticks_msec() < return_offer_until:
			GameManager.respawn_at(section.combat_return_position())
			return
		return_offer_until = Time.get_ticks_msec() + 5000
		GameUI.toast("Sello activo · Quedan %d. Interactúa otra vez para volver." % section.remaining_patrols(), 5.0)
		return
	if not GameManager.requirements_met(required_keys):
		GameUI.toast(hint, 5.0)
		return
	GameManager.advance()

func _process(_delta: float) -> void:
	player = get_tree().get_first_node_in_group("player")
	var sealed := _combat_sealed()
	title = "Volver al combate" if sealed and Time.get_ticks_msec() < return_offer_until else ("Salida sellada" if sealed else "Continuar →")
	queue_redraw()

func _combat_sealed() -> bool:
	var section := get_tree().current_scene
	return is_instance_valid(section) and section.has_method("remaining_patrols") and section.remaining_patrols() > 0

func _draw() -> void:
	var sealed := _combat_sealed()
	var color := Color("ffbc7d") if sealed else (Color("79eda0") if GameManager.requirements_met(required_keys) else Color("847a9d"))
	if arch_texture:
		draw_texture(arch_texture, Vector2(-arch_texture.get_width() / 2.0, -arch_texture.get_height()), color)
	else:
		draw_rect(Rect2(-20, -68, 40, 68), color, false, 3)
	if sealed:
		draw_rect(Rect2(-8, -36, 16, 12), color, false, 2)
		draw_polyline(PackedVector2Array([Vector2(-5, -36), Vector2(-5, -42), Vector2(5, -42), Vector2(5, -36)]), color, 2)
		return
	draw_line(Vector2(-9, -33), Vector2(10, -33), color, 3)
	draw_line(Vector2(1, -42), Vector2(10, -33), color, 3)
	draw_line(Vector2(1, -24), Vector2(10, -33), color, 3)

