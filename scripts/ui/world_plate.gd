extends VBoxContainer

const TextStyle := preload("res://scripts/ui/gameplay_text.gd")
const KEYS := {"K": "B", "ESPACIO": "A", "F": "Y", "J": "X", "I": "Y"}
const MAX_WIDTH := 192.0

var source: Label
var _tween: Tween
var _revealed := false
var _completed := false
var _action := ""
var _last_text := ""
var _last_pad := false

func bind(label: Label) -> void:
	source = label
	source.self_modulate.a = 0
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_theme_constant_override("separation", 0)
	modulate.a = 0.0
	source.tree_exiting.connect(queue_free)
	hide()

func score(player: KoraPlayer) -> float:
	if not is_instance_valid(source) or not source.is_visible_in_tree() or source.text.is_empty():
		return INF
	if source.get_parent().is_in_group("interactables") or source.get_parent().is_in_group("checkpoints"):
		return INF
	var difference := player.global_position - source.global_position
	var in_range := absf(difference.x) <= 148.0 and absf(difference.y - 75.0) <= 167.0
	if not in_range:
		_completed = false
		return INF
	var instruction := source.text.get_slice(" → ", 1)
	_action = instruction if instruction in ["K", "ESPACIO"] else ""
	if _action.is_empty() and GameUI.objectives.is_announcing():
		return INF
	if _revealed:
		if _action == "K" and player.motion.is_dashing:
			_completed = true
		elif _action == "ESPACIO" and player.velocity.y < -100.0 and absf(player.velocity.x) >= 160.0:
			_completed = true
	if _completed:
		return INF
	return absf(difference.x) + 0.4 * absf(difference.y - 83.0) - (40.0 if not _action.is_empty() else 0.0)

func present(selected: bool, using_pad: bool) -> void:
	if not is_instance_valid(source):
		return
	if _revealed != selected:
		_revealed = selected
		if _tween:
			_tween.kill()
		if selected:
			show()
		_tween = create_tween()
		_tween.tween_property(self, "modulate:a", 1.0 if selected else 0.0, 0.16)
		if not selected:
			_tween.tween_callback(hide)
	if not visible:
		return
	if _last_text != source.text or _last_pad != using_pad:
		_last_text = source.text
		_last_pad = using_pad
		_build_caption()
	var point := source.get_global_transform_with_canvas().origin
	if not _action.is_empty():
		point = source.get_global_transform_with_canvas() * Vector2(-8, 44)
		point.x -= size.x
	elif source.horizontal_alignment == HORIZONTAL_ALIGNMENT_CENTER:
		point.x += (source.size.x * source.get_global_transform_with_canvas().get_scale().x - size.x) * 0.5
	position = (point + Vector2(0, (1.0 - modulate.a) * 3)).clamp(Vector2(6, 65), get_viewport_rect().size - size - Vector2(6, 17)).round()

func _build_caption() -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()
	if not _action.is_empty():
		var row := HBoxContainer.new()
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_theme_constant_override("separation", 6)
		add_child(row)
		var hint := TextStyle.label(_last_text.get_slice(" → ", 0))
		hint.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		row.add_child(hint)
		row.add_child(TextStyle.keycap(KEYS[_action] if _last_pad else _action))
	else:
		var lines := _last_text.split("\n", false)
		for index in lines.size():
			var caption := lines[index]
			if caption.get_slice(" / ", 0).is_valid_int():
				caption = caption.get_slice(" / ", 1)
			var row := TextStyle.label(caption, 8, Color("a6e4df") if index == 0 else Color("e6edf8"))
			var width := row.get_theme_font("font").get_string_size(caption, HORIZONTAL_ALIGNMENT_LEFT, -1, 8).x
			row.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			row.custom_minimum_size.x = minf(MAX_WIDTH, ceilf(width) + 2.0)
			add_child(row)
	reset_size()
