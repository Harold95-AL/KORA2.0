extends Node2D
@export var locked_texture: Texture2D
@export var open_texture: Texture2D
@export var required_keys: PackedStringArray = []
@export var hint: String = "Completa los objetivos indicados arriba."
var player: Node2D
var title := "Continuar →"
var return_offer_until := 0
@onready var arch: Sprite2D = $Arch

func _ready() -> void:
	add_to_group("interactables")
	_show_texture(locked_texture)

func can_interact() -> bool:
	if not is_instance_valid(player):
		return false
	var distance := player.global_position - global_position
	return absf(distance.x) <= 84.0 and distance.y >= -112.0 and distance.y <= 42.0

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
	var unlocked := not sealed and GameManager.requirements_met(required_keys)
	title = "Continuar →" if unlocked else "Salida sellada"
	if sealed and Time.get_ticks_msec() < return_offer_until:
		title = "Volver al combate"
	_show_texture(open_texture if unlocked else locked_texture)

func _combat_sealed() -> bool:
	var section := get_tree().current_scene
	return is_instance_valid(section) and section.has_method("remaining_patrols") and section.remaining_patrols() > 0

func interaction_prompt_height() -> float:
	return -arch.position.y + 5.0

func _show_texture(art: Texture2D) -> void:
	if not art or arch.texture == art:
		return
	arch.texture = art
	arch.position = Vector2(-art.get_width() * 0.5, -art.get_height()).round()

