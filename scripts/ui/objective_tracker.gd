extends Control

const CYAN := Color("00f0ff")
const VIOLET := Color("bd90ff")
const GOLD := Color("ffd066")
const TRACKER_POSITION := Vector2(122, 9)
const TRACKER_SIZE := Vector2(255, 16)
const ANNOUNCEMENT_SIZE := Vector2(330, 32)
const HINT_INTERVAL := 22.0
const TextStyle := preload("res://scripts/ui/gameplay_text.gd")
const FRAME := preload("res://resources/ui/astral_thin_frame.tres")

var current_step: Dictionary = {}
var _section_index := -1
var _refresh_in := 0.0
var _guide_for := 0.0
var _idle_for := 0.0
var _pulse := 0.0
var _signal_length := 1.0
var _completed := false
var _announcing := false
var _announcement_suspended := false
var _transition: Tween
var _pulse_tween: Tween
var _tracker: Control
var _step_label: Label
var _counter: Label
var _announcement: Control
var _kind: Label
var _zone: Label
var _action: Label
var _chime: AudioStreamPlayer
var _marker := preload("res://scripts/ui/objective_marker.gd").new()

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tracker = _surface("Tracker", TRACKER_POSITION, TRACKER_SIZE)
	_tracker.draw.connect(_draw_tracker)
	_step_label = _label(_tracker, "Acción", Rect2(15, 0, 160, 16), 8)
	_step_label.autowrap_mode = TextServer.AUTOWRAP_OFF
	_step_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_counter = _label(_tracker, "Progreso", Rect2(185, 0, 24, 16), 8)
	_counter.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_counter.add_theme_color_override("font_color", VIOLET)
	_marker.name = "Marcador"
	_marker.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_marker.hide()
	add_child(_marker)
	_announcement = _surface("Anuncio", Vector2.ZERO, ANNOUNCEMENT_SIZE)
	_announcement.draw.connect(_draw_announcement)
	_kind = _label(_announcement, "Tipo", Rect2(19, 3, 140, 11), 8)
	_zone = _label(_announcement, "Zona", Rect2(146, 3, 174, 11), 8)
	_zone.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_zone.add_theme_color_override("font_color", VIOLET)
	_action = _label(_announcement, "Acción", Rect2(19, 13, 302, 16), 8)
	_announcement.hide()
	_chime = AudioStreamPlayer.new()
	_chime.stream = preload("res://assets/audio/player/jump.wav")
	_chime.volume_db = -33.0
	_chime.pitch_scale = 2.2
	add_child(_chime)
	hide()

func _surface(node_name: String, origin: Vector2, extent: Vector2) -> Control:
	var surface := Control.new()
	surface.name = node_name
	surface.mouse_filter = Control.MOUSE_FILTER_IGNORE
	surface.position = origin
	surface.size = extent
	add_child(surface)
	return surface

func _label(parent: Control, node_name: String, rect: Rect2, font_size: int) -> Label:
	var label := Label.new()
	label.name = node_name
	label.position = rect.position
	label.size = rect.size
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", Color("ecf6ff"))
	TextStyle.outline(label)
	parent.add_child(label)
	return label

func reset() -> void:
	if _section_index == -1:
		return
	_section_index = -1
	current_step = {}
	if _transition:
		_transition.kill()
	if _pulse_tween:
		_pulse_tween.kill()
	_pulse = 0.0
	_chime.stop()
	_announcing = false
	_announcement.hide()
	_marker.hide()
	hide()

func update_objective(level: Node, player: Node2D, safe_top: float, safe_bottom: float, delta: float) -> void:
	show()
	var entering: bool = _section_index != level.section_index
	_refresh_in -= delta
	if entering or _refresh_in <= 0.0:
		_refresh_in = 0.09
		_refresh_step(level, entering)
	_guide_for = maxf(0.0, _guide_for - delta)
	_idle_for += delta
	if _idle_for >= HINT_INTERVAL:
		remind()

	var target: Node2D = level.objective_target(current_step["key"])
	if current_step["key"] == "patrols" and is_instance_valid(player):
		target = level.nearest_patrol(player.global_position)
	var viewport_width := get_viewport_rect().size.x
	var safe := Rect2(16, safe_top, viewport_width - 32, safe_bottom - safe_top)
	_marker.follow(target, player, current_step["lift"], current_step["accent"], safe, _guide_for > 0.0, delta)

func remind() -> void:
	if current_step.is_empty():
		return
	_idle_for = 0.0
	_guide_for = 5.0
	_pulse_tracker()

func is_announcing() -> bool:
	return _announcing and not _announcement_suspended and visible

func suspend_announcement(suspended: bool) -> void:
	if _announcement_suspended == suspended:
		return
	_announcement_suspended = suspended
	if not _announcing:
		return
	_announcement.visible = not suspended
	if suspended:
		_transition.pause()
	else:
		_transition.play()

func _refresh_step(level: Node, entering: bool) -> void:
	var section: Dictionary = GameManager.sections[level.section_index]
	var next := _describe_step(level, section["tasks"])
	var previous := current_step
	current_step = next
	_section_index = level.section_index
	if entering or previous.get("label") != next["label"] or previous.get("counter") != next["counter"]:
		_set_tracker(next["label"], next["counter"])
	if entering:
		_announce("NUEVO OBJETIVO", "", "%s · %s" % [section["id"], section["title"]])
	elif previous.get("label") != next["label"] or previous.get("key") != next["key"]:
		var forward: bool = next["index"] > previous["index"] or (next["index"] == previous["index"] and next["substep"] > previous["substep"])
		_announce("OBJETIVO ACTUALIZADO", previous["label"] if forward else "")
	elif previous["counter"] != next["counter"]:
		remind()

func _set_tracker(action: String, count: String) -> void:
	_step_label.text = action
	_counter.text = count
	var font := _step_label.get_theme_font("font")
	var font_size := _step_label.get_theme_font_size("font_size")
	var action_width := ceilf(font.get_string_size(action, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x) + 5.0
	var counter_width := 29.0 if not count.is_empty() else 0.0
	var width := maxf(98.0, 15.0 + action_width + counter_width + 4.0)
	width = minf(width, get_viewport_rect().size.x - TRACKER_POSITION.x - 10.0)
	_tracker.size.x = width
	_step_label.size.x = width - counter_width - 15.0
	_counter.position.x = width - 24.0
	_tracker.queue_redraw()

func _describe_step(level: Node, tasks: Array) -> Dictionary:
	for index in range(tasks.size()):
		var task: Dictionary = tasks[index]
		var key: String = task["key"]
		if GameManager.has_key(key):
			continue
		var label: String = task["label"]
		var counter := "%d/%d" % [index + 1, tasks.size()] if tasks.size() > 1 else ""
		var lift := 51.0 if key == "sil" else 43.0
		var substep := 0
		var accent := CYAN
		if key == "sequence":
			substep = level.puzzle_progress
			counter = "%d/%d" % [substep + 1, level.PUZZLE_ORDER.size()]
			var resonator: Node2D = level.objective_target(key)
			if is_instance_valid(resonator):
				label = "Sintoniza el resonador " + str(resonator.title).get_slice(" / ", 0)
			accent = VIOLET
		elif key.begins_with("stabilizer_"):
			var stabilizers := 0
			var restored := 0
			for stage: Dictionary in tasks:
				if str(stage["key"]).begins_with("stabilizer_"):
					stabilizers += 1
					restored += int(GameManager.has_key(stage["key"]))
			counter = "%d/%d" % [restored + 1, stabilizers]
			accent = VIOLET
		elif key == "boss":
			accent = GOLD
			lift = 101.0 if level.section_index == 11 else 79.0
		return {"key": key, "label": label, "counter": counter, "index": index, "substep": substep, "accent": accent, "lift": lift}
	var remaining: int = level.remaining_patrols()
	if remaining > 0:
		return {"key": "patrols", "label": "Derrota a las patrullas", "counter": "%d/%d" % [level.patrol_total - remaining, level.patrol_total],
			"index": tasks.size(), "substep": 0, "accent": GOLD, "lift": 50.0}
	return {"key": "exit", "label": "Cruza la salida", "counter": "", "index": tasks.size() + 1, "substep": 0, "accent": CYAN, "lift": 80.0}

func _announce(kind: String, completed_label: String, zone := "") -> void:
	if _transition:
		_transition.kill()
	_guide_for = 5.0
	_idle_for = 0.0
	var anchor := TRACKER_POSITION + Vector2(10, -3)
	_announcement.position = anchor - Vector2(0, 4)
	_announcement.modulate.a = 0.0
	_announcing = true
	_announcement.visible = not _announcement_suspended
	_tracker.hide()
	_tracker.modulate.a = 0.0
	_transition = create_tween().set_pause_mode(Tween.TWEEN_PAUSE_STOP)
	if not completed_label.is_empty():
		var result := "OBJETIVO CUMPLIDO" if current_step["key"] == "exit" else "PASO COMPLETADO"
		_set_announcement(result, completed_label, "", true)
		_transition.tween_property(_announcement, "modulate:a", 1.0, 0.13)
		_transition.parallel().tween_property(_announcement, "position", anchor, 0.17)
		_transition.parallel().tween_method(_set_signal_length, 0.04, 1.0, 0.27)
		_transition.tween_interval(0.38)
		_transition.tween_property(_announcement, "modulate:a", 0.0, 0.12)
		_transition.tween_callback(_set_announcement.bind(kind, current_step["label"], zone, false))
	else:
		_set_announcement(kind, current_step["label"], zone, false)
	_transition.tween_property(_announcement, "modulate:a", 1.0, 0.20)
	_transition.parallel().tween_property(_announcement, "position", anchor, 0.22).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_transition.parallel().tween_method(_set_signal_length, 0.04, 1.0, 0.26)
	_transition.tween_interval(1.65)
	_transition.tween_property(_announcement, "position", TRACKER_POSITION, 0.26).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)
	_transition.parallel().tween_property(_announcement, "modulate:a", 0.0, 0.26)
	_transition.tween_callback(_finish_announcement)
	_transition.tween_callback(_tracker.show)
	_transition.tween_property(_tracker, "modulate:a", 1.0, 0.16)
	_transition.tween_callback(_pulse_tracker)
	if _announcement_suspended:
		_transition.pause()
	elif DisplayServer.get_name() != "headless":
		_chime.pitch_scale = 2.35 if not completed_label.is_empty() else 2.0
		_chime.play()

func _finish_announcement() -> void:
	_announcing = false
	_announcement.hide()

func _set_announcement(kind: String, action: String, zone: String, completed: bool) -> void:
	_completed = completed
	_kind.text = kind
	_kind.size.x = 300.0 if zone.is_empty() else 126.0
	_kind.add_theme_color_override("font_color", GOLD if completed else CYAN)
	_zone.text = zone
	_action.text = action
	_set_signal_length(0.04)

func _set_signal_length(value: float) -> void:
	_signal_length = value
	_announcement.queue_redraw()

func _pulse_tracker() -> void:
	if _pulse_tween:
		_pulse_tween.kill()
	_pulse_tween = create_tween().set_pause_mode(Tween.TWEEN_PAUSE_STOP)
	_pulse_tween.tween_method(_set_pulse, 0.0, 1.0, 0.19)
	_pulse_tween.tween_method(_set_pulse, 1.0, 0.0, 0.72)

func _set_pulse(value: float) -> void:
	_pulse = value
	_tracker.queue_redraw()

func _draw_tracker() -> void:
	if current_step.is_empty():
		return
	var accent: Color = current_step["accent"]
	_tracker.draw_line(Vector2(1, 2), Vector2(1, 14), Color("0a1228"), 3)
	_tracker.draw_line(Vector2(1, 2), Vector2(1, 14), Color(accent, 0.56 + _pulse * 0.39), 1)
	_draw_diamond(_tracker, Vector2(8, 8), 3, Color(accent, 0.76 + _pulse * 0.22))

func _draw_announcement() -> void:
	var accent := GOLD if _completed else CYAN
	var width := ANNOUNCEMENT_SIZE.x
	_announcement.draw_style_box(FRAME, Rect2(Vector2.ZERO, ANNOUNCEMENT_SIZE))
	_announcement.draw_line(Vector2(6, 0), Vector2(roundf(6 + (width - 20) * _signal_length), 0), Color(accent, 0.56), 1)
	if _completed:
		_announcement.draw_polyline(PackedVector2Array([Vector2(5, 21), Vector2(9, 25), Vector2(15, 17)]), accent, 1)
	else:
		_draw_diamond(_announcement, Vector2(9, 21), 3, accent)

func _draw_diamond(surface: Control, center: Vector2, radius: float, accent: Color) -> void:
	var diamond := PackedVector2Array([center + Vector2(-radius, 0), center + Vector2(0, -radius),
		center + Vector2(radius, 0), center + Vector2(0, radius), center + Vector2(-radius, 0)])
	surface.draw_polyline(diamond, accent, 1)
	surface.draw_rect(Rect2(center - Vector2.ONE, Vector2(2, 2)), accent)
