extends CanvasLayer
## Interfaz compartida. Funciona durante pausa, transición y diálogos manuales.
var prompt_pad := false
var return_focus: Control
var prompt_row: HBoxContainer
var prompt_key: Label
var prompt_target: Node2D
var prompt_tween: Tween
var hud: Control
const TextStyle := preload("res://scripts/ui/gameplay_text.gd")
const EchoDialogue := preload("res://scripts/ui/echo_dialogue.gd")
var objectives := preload("res://scripts/ui/objective_tracker.gd").new()
var energy_status: Label
var prompt: Label
var notice: Label
var checkpoint_label: Label
var checkpoint_anchor: Node2D
var checkpoint_time := 0.0
const CHECKPOINT_DURATION := 1.9
var boss_bar := preload("res://scripts/ui/boss_health.gd").new()
var overlay: Control
var overlay_list: VBoxContainer
var dialogue_panel: EchoDialogue
var dialogue_tween: Tween
var veil: ColorRect
var pending: Array[Dictionary] = []
var current: Dictionary = {}
var line_index := 0
var line_time: float = 0.0
var notice_time: float = 0.0
var notices: Array[Dictionary] = []
var nearest: Node2D
var dash_status: Label
var suit := preload("res://scripts/ui/suit_meter.gd").new()
var notice_duration := 0.0
var result_open := false

func _ready() -> void:
	get_tree().node_added.connect(_decorate_button)
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 50
	hud = Control.new()
	add_child(hud)
	var top := _panel(hud, Rect2(6, 6, 108, 34), Color("0c1525"))
	top.add_theme_stylebox_override("panel", preload("res://resources/ui/astral_thin_frame.tres"))
	objectives.name = "Objetivos"
	hud.add_child(objectives)
	top.add_child(suit)
	suit.position = Vector2(7,3)
	energy_status = _label(top, Rect2(4, 21, 48, 11), 9, Color("8ce5dc"))
	energy_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	dash_status = _label(top,Rect2(48,21,54,11),8,Color("8ce5dc"))
	dash_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	prompt_row = HBoxContainer.new()
	prompt_row.name = "InteracciónCercana"
	prompt_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	prompt_row.add_theme_constant_override("separation", 5)
	prompt_row.modulate.a = 0
	prompt_row.hide()
	hud.add_child(prompt_row)
	var keycap := TextStyle.keycap("F")
	prompt_key = keycap.get_child(0) as Label
	prompt_row.add_child(keycap)
	prompt = TextStyle.label("")
	prompt.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	prompt_row.add_child(prompt)
	notice = TextStyle.label("", 8, Color("b4e8e2"))
	notice.name = "AvisoBreve"
	notice.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	notice.hide()
	hud.add_child(notice)
	checkpoint_label = TextStyle.label("ENERGÍA RESTAURADA", 8, Color("baffea"))
	checkpoint_label.name = "PulsoDeBaliza"
	checkpoint_label.hide()
	hud.add_child(checkpoint_label)
	hud.add_child(boss_bar)
	dialogue_panel = EchoDialogue.new()
	add_child(dialogue_panel)
	overlay = Control.new()
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(overlay)
	var backdrop := ColorRect.new()
	backdrop.color = Color("060817ca")
	backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay.add_child(backdrop)
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var frame := Panel.new()
	overlay.add_child(frame)
	frame.anchor_left = 0.08
	frame.anchor_right = 0.92
	frame.anchor_top = 0.07
	frame.anchor_bottom = 0.93
	var scroll := ScrollContainer.new()
	scroll.follow_focus = true
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	frame.add_child(scroll)
	scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	scroll.offset_left = 15
	scroll.offset_right = -15
	scroll.offset_top = 12
	scroll.offset_bottom = -12
	overlay_list = VBoxContainer.new()
	overlay_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	overlay_list.add_theme_constant_override("separation", 8)
	scroll.add_child(overlay_list)
	overlay.hide()
	veil = ColorRect.new()
	veil.size = Vector2(640, 360)
	veil.color = Color(0, 0, 0, 0)
	veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(veil)
	preload("res://scripts/ui/display_layout.gd").apply(self)

func _decorate_button(node: Node) -> void:
	if node is Button:
		_attach_spark.call_deferred(node)

func _attach_spark(button: Button) -> void:
	if is_instance_valid(button) and button.is_inside_tree() and not button.has_node("SelectionSpark"):
		var spark := preload("res://scripts/ui/button_spark.gd").new()
		spark.name = "SelectionSpark"
		button.add_child(spark)

func _panel(parent: Node, rect: Rect2, _color: Color) -> Panel:
	var panel := Panel.new()
	panel.position = rect.position
	panel.size = rect.size
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(panel)
	return panel

func _label(parent: Node, rect: Rect2, font_size: int, color: Color = Color("e3eaf5")) -> Label:
	var label := Label.new()
	label.position = rect.position
	label.size = rect.size
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_constant_override("line_spacing", -2)
	label.add_theme_color_override("font_color", color)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(label)
	return label

func _process(delta: float) -> void:
	hud.visible = GameManager.campaign_active
	if GameManager.campaign_active:
		var explorer = get_tree().get_first_node_in_group("player")
		if is_instance_valid(explorer):
			dash_status.text = "ATERRIZA" if explorer.air_dash_spent else ("%.1f s" % maxf(0,explorer.motion.dash_cooldown) if explorer.motion.dash_cooldown>0 else "LISTO")
			suit.update_meter(0.0 if get_tree().paused else delta, 1.0-explorer.motion.dash_cooldown/0.4, explorer.air_dash_spent)
	if not current.is_empty() and not bool(current["blocking"]) and not overlay.visible:
		line_time -= delta
		if line_time <= 0.0:
			_advance_reading()
	dialogue_panel.visible = not current.is_empty() and not overlay.visible and not GameManager.transitioning
	_update_checkpoint_feedback(delta)
	var boss := get_tree().get_first_node_in_group("active_boss") if hud.visible and not GameManager.transitioning and not overlay.visible else null
	boss_bar.update_boss(boss, delta)
	objectives.suspend_announcement(boss_bar.visible or dialogue_panel.visible or overlay.visible or GameManager.transitioning)
	if not GameManager.campaign_active or GameManager.section_index < 0:
		objectives.reset()
		_update_notices(false, delta)
		return
	energy_status.text = "PV %d/%d" % [GameManager.health, GameManager.MAX_HEALTH]
	nearest = null
	var player := get_tree().get_first_node_in_group("player") as Node2D
	var distance := INF
	if is_instance_valid(player):
		for candidate in get_tree().get_nodes_in_group("interactables"):
			if candidate.can_interact():
				var value: float = player.global_position.distance_squared_to(candidate.global_position)
				if value < distance:
					distance = value
					nearest = candidate
	_update_prompt()
	var level := get_tree().current_scene
	if boss_bar.visible or get_tree().paused or GameManager.transitioning or not is_instance_valid(level) or not level.has_method("objective_target"):
		objectives.hide()
	else:
		var safe_bottom := dialogue_panel.position.y - 12.0 if dialogue_panel.visible else get_viewport().get_visible_rect().size.y - 16.0
		objectives.update_objective(level, player, 49.0, safe_bottom, delta)
	_update_notices(not boss_bar.visible and not dialogue_panel.visible and not objectives.is_announcing() and not overlay.visible and not GameManager.transitioning, delta)

func _update_prompt() -> void:
	var target := nearest if current.is_empty() and not overlay.visible and not GameManager.transitioning else null
	if target != prompt_target or (not is_instance_valid(target) and prompt_row.visible and not (prompt_tween and prompt_tween.is_running())):
		prompt_target = target
		if prompt_tween:
			prompt_tween.kill()
		prompt_row.show()
		prompt_tween = create_tween()
		prompt_tween.tween_property(prompt_row, "modulate:a", 1.0 if is_instance_valid(target) else 0.0, 0.16)
		if not is_instance_valid(target):
			prompt_tween.tween_callback(prompt_row.hide)
	if not is_instance_valid(target):
		return
	var key := "Y" if prompt_pad else "F"
	if prompt.text != target.title or prompt_key.text != key:
		prompt.text = target.title
		prompt_key.text = key
		prompt_row.reset_size()
	var lift: float = target.interaction_prompt_height() if target.has_method("interaction_prompt_height") else 51.0
	var point := target.get_global_transform_with_canvas() * Vector2(0, -lift)
	var view := get_viewport().get_visible_rect().size
	var offset := Vector2(prompt_row.size.x * 0.5, prompt_row.size.y + 3.0 * prompt_row.modulate.a)
	prompt_row.position = (point - offset).clamp(Vector2(6, 62), view - prompt_row.size - Vector2(6, 12)).round()

func world_hints_allowed() -> bool:
	return hud.visible and current.is_empty() and not overlay.visible and not GameManager.transitioning and not prompt_row.visible

func checkpoint_feedback(anchor: Node2D) -> void:
	checkpoint_anchor = anchor
	checkpoint_time = CHECKPOINT_DURATION

func _update_checkpoint_feedback(delta: float) -> void:
	checkpoint_label.hide()
	if not is_instance_valid(checkpoint_anchor) or checkpoint_time <= 0.0 or GameManager.transitioning or overlay.visible:
		return
	if not get_tree().paused:
		checkpoint_time = maxf(0.0, checkpoint_time - delta)
	var progress := 1.0 - checkpoint_time / CHECKPOINT_DURATION
	var point := checkpoint_anchor.get_global_transform_with_canvas() * Vector2(0, -73 - 7.0 * progress)
	var viewport := get_viewport().get_visible_rect().size
	checkpoint_label.position = (point - Vector2(checkpoint_label.size.x * 0.5, 8)).round()
	checkpoint_label.modulate.a = minf(smoothstep(0.0, 0.1, progress), 1.0 - smoothstep(0.62, 1.0, progress))
	checkpoint_label.visible = current.is_empty() and Rect2(Vector2(16, 52), viewport - Vector2(32, 72)).has_point(point)

func _update_notices(allowed: bool, delta: float) -> void:
	notice.hide()
	if not allowed or get_tree().paused:
		return
	if notice_time <= 0.0:
		if notices.is_empty():
			return
		var next: Dictionary = notices.pop_front()
		notice.text = next.text
		notice_duration = next.duration
		notice_time = notice_duration
	var width := get_viewport().get_visible_rect().size.x
	notice.position = Vector2(maxf(120.0, width - 297.0), 38.0)
	notice.size = Vector2(width - notice.position.x - 12.0, 0.0)
	notice.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	notice_time = maxf(0.0, notice_time - delta)
	notice.modulate.a = clampf(minf(notice_duration - notice_time, notice_time) / 0.16, 0.0, 1.0)
	notice.show()

func toast(text: String, seconds: float = 3.5) -> void:
	if (notice_time > 0.0 and notice.text == text) or notices.any(func(entry: Dictionary): return entry.text == text):
		return
	notices.append({"text": text, "duration": seconds})

func interact_nearest() -> void:
	if is_instance_valid(nearest) and nearest.can_interact() and not overlay.visible and current.is_empty() and not GameManager.transitioning:
		nearest.interact()

func dialogue(title: String, lines: Array, blocking: bool, reading_record := false) -> void:
	var pages := dialogue_panel.paginate(lines)
	if pages.is_empty():
		return
	var dialogue_entry := {"title": title, "lines": pages, "blocking": blocking}
	var interrupt := blocking and not current.is_empty() and not bool(current["blocking"])
	if interrupt:
		current["lines"] = current["lines"].slice(line_index)
		pending.push_front(current)
	if reading_record:
		pending.push_front(dialogue_entry)
	elif blocking:
		var position_in_queue := 0
		while position_in_queue < pending.size() and bool(pending[position_in_queue]["blocking"]):
			position_in_queue += 1
		pending.insert(position_in_queue, dialogue_entry)
	else:
		pending.append(dialogue_entry)
	if current.is_empty() or interrupt:
		_next_dialogue()

func _next_dialogue() -> void:
	if pending.is_empty():
		current = {}
		dialogue_panel.hide()
		_sync_pause()
		return
	current = pending.pop_front()
	line_index = 0
	_show_line()
	_sync_pause()

func _show_line() -> void:
	if dialogue_tween:
		dialogue_tween.kill()
	dialogue_panel.modulate.a = 0
	dialogue_tween = create_tween()
	dialogue_tween.tween_property(dialogue_panel, "modulate:a", 1.0, 0.14)
	dialogue_panel.visible = not overlay.visible and not GameManager.transitioning
	line_time = dialogue_panel.set_page(current["title"], current["lines"][line_index], line_index, current["lines"].size(), current["blocking"])

func _advance_reading() -> void:
	if dialogue_panel.scroll_or_advance():
		advance_dialogue()
	else:
		line_time = 4.5

func advance_dialogue() -> void:
	if current.is_empty():
		return
	line_index += 1
	if line_index >= current["lines"].size():
		current = {}
		_next_dialogue()
	else:
		_show_line()

func clear_dialogues() -> void:
	pending.clear()
	notices.clear()
	current = {}
	notice_time = 0.0
	checkpoint_anchor = null
	checkpoint_time = 0.0
	dialogue_panel.hide()
	notice.hide()
	_sync_pause()

func _sync_pause() -> void:
	get_tree().paused = overlay.visible or (not current.is_empty() and bool(current["blocking"]))

func close_overlay() -> void:
	overlay.hide()
	if is_instance_valid(return_focus) and return_focus.is_visible_in_tree(): return_focus.grab_focus()
	result_open = false
	_sync_pause()

func _begin_overlay(title: String) -> void:
	if not overlay.visible: return_focus = get_viewport().gui_get_focus_owner()
	for child in overlay_list.get_children():
		overlay_list.remove_child(child)
		child.queue_free()
	var label := Label.new()
	label.text = title
	label.add_theme_font_size_override("font_size", 18)
	label.add_theme_color_override("font_color", Color("8ce5dc"))
	overlay_list.add_child(label)
	preload("res://scripts/ui/display_layout.gd").apply(label)
	overlay.show()
	overlay.modulate.a = 0
	create_tween().tween_property(overlay,"modulate:a",1.0,0.15)
	focus_first.call_deferred()
	_sync_pause()

func _button(text: String, action: Callable, parent: Node = null) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size.y = 22
	button.add_theme_font_size_override("font_size", 10)
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.pressed.connect(action)
	(parent if parent != null else overlay_list).add_child(button)
	preload("res://scripts/ui/display_layout.gd").apply(button)
	return button

func focus_first() -> void:
	var first := overlay_list.find_children("*","Button",true,false)
	if overlay.visible and not first.is_empty():
		first[0].grab_focus()

func confirm_new_game() -> void:
	if GameManager.section_index < 0:
		GameManager.new_game()
		return
	_begin_overlay("¿REINICIAR AVENTURA?")
	var description := Label.new()
	description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	description.text = "Si comienzas de nuevo, perderás el progreso de esta partida."
	overlay_list.add_child(description)
	_button("Conservar partida", close_overlay)
	_button("Reiniciar aventura", GameManager.new_game)

func show_options() -> void:
	_begin_overlay("OPCIONES")
	var guide := Label.new()
	guide.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	guide.text = "A/D  Mover     Espacio  Saltar     K  Dash    L  Bloquear\nJ  Ataque     I  Fuerte     F  Usar     Tab  Archivo     M  Objetivo"
	guide.text += "\nMando: cruceta para navegar · A aceptar · B volver · Y usar"
	overlay_list.add_child(guide)
	var volume := roundi(db_to_linear(AudioServer.get_bus_volume_db(0))*10)
	var slider := HSlider.new()
	slider.max_value = 10
	slider.step = 1
	slider.tick_count = 11
	slider.value = volume
	var caption := Label.new()
	caption.text = "VOLUMEN   %d / 10" % volume
	overlay_list.add_child(caption)
	overlay_list.add_child(slider)
	slider.value_changed.connect(func(value: float):
		AudioServer.set_bus_volume_db(0, linear_to_db(maxf(value/10,0.0001)))
		caption.text = "VOLUMEN   %d / 10" % int(value))
	var fullscreen := _button("Pantalla completa",func(): DisplaySettings.toggle_fullscreen())
	fullscreen.toggle_mode = true
	fullscreen.button_pressed = get_window().mode == Window.MODE_FULLSCREEN
	fullscreen.text = "Pantalla completa   ON" if fullscreen.button_pressed else "Pantalla completa   OFF"
	fullscreen.toggled.connect(func(on: bool): fullscreen.text = "Pantalla completa   ON" if on else "Pantalla completa   OFF")
	_button("Volver", show_pause if GameManager.campaign_active else close_overlay)

func show_result(won: bool) -> void:
	_begin_overlay("MISIÓN COMPLETADA" if won else "SEÑAL PERDIDA")
	result_open = true
	if not won:
		_button("Reintentar desde la baliza", func(): close_overlay(); GameManager.respawn())
	_button("Volver al menú", func(): close_overlay(); GameManager.menu())

func show_web_exit_notice() -> void:
	_begin_overlay("PARA SALIR, CIERRA ESTA PESTAÑA")
	var explanation := Label.new()
	explanation.text = "El navegador no puede cerrar una pestaña que abriste manualmente. Cierra esta pestaña o ventana para salir de KORA."
	explanation.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	explanation.add_theme_font_size_override("font_size", 10)
	overlay_list.add_child(explanation)
	preload("res://scripts/ui/display_layout.gd").apply(explanation)
	_button("Volver al juego", close_overlay)

func show_pause() -> void:
	_begin_overlay("KORA  /  PAUSA")
	_button("Continuar", close_overlay)
	_button("Opciones", show_options)
	_button("Reiniciar desde checkpoint", func() -> void: close_overlay(); GameManager.respawn())
	_button("Registros encontrados", show_records)
	if not GameManager.has_cloud_account():
		_button("Selector de secciones · F1", show_selector)
	_button("Menú principal", func() -> void: close_overlay(); GameManager.menu())

func show_selector() -> void:
	if GameManager.has_cloud_account():
		return
	_begin_overlay("SECCIONES / PRUEBAS")
	var hint := Label.new()
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint.text = "Entrada limpia a la sección elegida. Se reinician sus mecanismos y checkpoint."
	hint.add_theme_font_size_override("font_size", 9)
	overlay_list.add_child(hint)
	preload("res://scripts/ui/display_layout.gd").apply(hint)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 4)
	overlay_list.add_child(grid)
	preload("res://scripts/ui/display_layout.gd").apply(grid)
	for index in range(GameManager.sections.size()):
		var section: Dictionary = GameManager.sections[index]
		_button(section["id"] + " · " + section["title"], func() -> void:
			close_overlay()
			GameManager.goto_section(index, true), grid)
	_button("Prólogo", func() -> void:
		close_overlay()
		GameManager.campaign_active = false
		GameManager.change_scene("res://levels/Prologue.tscn"), grid)
	_button("Epílogo", func() -> void:
		close_overlay()
		GameManager.campaign_active = false
		GameManager.change_scene("res://levels/Epilogue.tscn"), grid)
	_button("Volver", close_overlay)

func show_records() -> void:
	_begin_overlay("MEMORIAS / ARCHIVO")
	if NarrativeManager.records.is_empty():
		_button("Aún no hay registros. Busca los cristales violetas.", close_overlay)
	for id in NarrativeManager.records:
		_button(NarrativeManager.content[id]["title"], func() -> void:
			close_overlay()
			NarrativeManager.read_record(id))
	_button("Volver", close_overlay)

func _input(event: InputEvent) -> void:
	if event is InputEventJoypadButton:
		prompt_pad = true
		if event.pressed and event.button_index == JOY_BUTTON_Y and not overlay.visible and not GameManager.transitioning:
			if not current.is_empty():
				_advance_reading()
				get_viewport().set_input_as_handled()
			elif hud.visible and is_instance_valid(nearest):
				interact_nearest()
				get_viewport().set_input_as_handled()
	elif event is InputEventKey or event is InputEventMouseButton:
		prompt_pad = false

func _unhandled_input(event: InputEvent) -> void:
	if GameManager.transitioning or result_open:
		return
	if GameManager.campaign_active and not get_tree().paused and event is InputEventKey:
		if event.physical_keycode == KEY_M and event.pressed and not event.echo:
			objectives.remind()
			get_viewport().set_input_as_handled()
			return
	if not current.is_empty() and not overlay.visible:
		if event.is_action_pressed("interact") or event.is_action_pressed("ui_accept"):
			_advance_reading()
			get_viewport().set_input_as_handled()
		elif (event.is_action_pressed("pause") or event.is_action_pressed("ui_cancel") or (event is InputEventJoypadButton and event.button_index == JOY_BUTTON_START and event.pressed)):
			current = {}
			_next_dialogue()
			get_viewport().set_input_as_handled()
		return
	if not GameManager.campaign_active:
		if overlay.visible and ((event.is_action_pressed("pause") or event.is_action_pressed("ui_cancel") or (event is InputEventJoypadButton and event.button_index == JOY_BUTTON_START and event.pressed)) or event.is_action_pressed("gallery")):
			close_overlay()
			get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("gallery"):
		if overlay.visible:
			close_overlay()
		else:
			show_selector()
		get_viewport().set_input_as_handled()
	elif (event.is_action_pressed("pause") or event.is_action_pressed("ui_cancel") or (event is InputEventJoypadButton and event.button_index == JOY_BUTTON_START and event.pressed)):
		if overlay.visible:
			close_overlay()
		else:
			show_pause()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("records"):
		if overlay.visible:
			close_overlay()
		else:
			show_records()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("debug_collision"):
		var player := get_tree().get_first_node_in_group("player") as KoraPlayer
		if player:
			player.set_debug_body(not player.show_body)

func fade(alpha: float) -> void:
	var tween := create_tween()
	tween.tween_property(veil, "color:a", alpha, 0.22)
	await tween.finished
