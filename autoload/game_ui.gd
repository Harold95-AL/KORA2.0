extends CanvasLayer
## Interfaz compartida. Funciona durante pausa, transición y diálogos manuales.
var prompt_pad := false
var return_focus: Control
var prompt_card: Panel
var prompt_target: Node2D
var prompt_tween: Tween
var hud: Control
const TransmissionPanel = preload("res://scripts/ui/transmission_panel.gd")
var mission := TransmissionPanel.new()
var heading: Label
var energy_status: Label
var objective: Label
var tasks: Label
var combat_status: Label
var patrol_marker := preload("res://scripts/ui/patrol_marker.gd").new()
var prompt: Label
var controls: Label
var notice: Label
var boss_bar: ProgressBar
var boss_title: Label
var overlay: Control
var overlay_list: VBoxContainer
var dialogue_panel: Panel
var dialogue_title: Label
var dialogue_text: Label
var dialogue_hint: Label
var veil: ColorRect
var pending: Array[Dictionary] = []
var current: Dictionary = {}
var line_index := 0
var line_time: float = 0.0
var notice_time: float = 0.0
var nearest: Node2D
var dash_status: Label
var suit := preload("res://scripts/ui/suit_meter.gd").new()
var banner: Panel
var notice_duration := 0.0
var result_open := false
var last_zone := -1

func _ready() -> void:
	get_tree().node_added.connect(_decorate_button)
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 50
	hud = Control.new()
	add_child(hud)
	var top := _panel(hud, Rect2(6, 6, 108, 34), Color("0c1525"))
	mission.kind = TransmissionPanel.Kind.MISSION
	hud.add_child(mission)
	mission.position = Vector2(120, 6)
	mission.size = Vector2(286, 39)
	top.add_child(suit)
	suit.position = Vector2(7,3)
	heading = _label(mission, Rect2(20, 2, 225, 11), 9, Color("8ce5dc"))
	energy_status = _label(top, Rect2(4, 21, 48, 11), 9, Color("8ce5dc"))
	energy_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	dash_status = _label(top,Rect2(48,21,54,11),8,Color("8ce5dc"))
	dash_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	objective = _label(mission, Rect2(6, 14, 274, 11), 9)
	tasks = _label(mission, Rect2(6, 26, 274, 11), 7, Color("b1bed3"))
	var combat_panel := TransmissionPanel.new()
	hud.add_child(combat_panel)
	combat_panel.position = Vector2(414, 6)
	combat_panel.size = Vector2(132, 18)
	combat_status = _label(combat_panel, Rect2(7, 3, 118, 12), 8, Color("ffcf95"))
	patrol_marker.mouse_filter = Control.MOUSE_FILTER_IGNORE
	patrol_marker.hide()
	hud.add_child(patrol_marker)
	var bottom := _panel(hud, Rect2(0, 342, 640, 18), Color("0c1525"))
	controls = _label(bottom, Rect2(10, 1, 625, 16), 8)
	bottom.hide()
	controls.text = "A/D mover · Espacio salto · J ataque · I fuerte · K dash · L bloqueo · F usar · Tab archivo · Esc pausa · F1 secciones"
	prompt_card = TransmissionPanel.new()
	hud.add_child(prompt_card)
	prompt_card.size = Vector2(140,18)
	prompt_card.modulate.a = 0
	prompt = _label(prompt_card, Rect2(4, 2, 132, 15), 8, Color("fff0bb"))
	prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	banner = TransmissionPanel.new()
	hud.add_child(banner)
	banner.position = Vector2(170,48)
	banner.size = Vector2(300,18)
	notice = _label(banner, Rect2(4, 3, 292, 14), 10, Color("aee9ff"))
	notice.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	boss_bar = ProgressBar.new()
	boss_bar.position = Vector2(220, 76)
	boss_bar.size = Vector2(200, 8)
	boss_bar.show_percentage = false
	var bar_background := StyleBoxFlat.new()
	bar_background.bg_color = Color("29374e")
	var bar_fill := StyleBoxFlat.new()
	bar_fill.bg_color = Color("ec929c")
	boss_bar.add_theme_stylebox_override("background", bar_background)
	boss_bar.add_theme_stylebox_override("fill", bar_fill)
	hud.add_child(boss_bar)
	boss_title = _label(hud, Rect2(140, 58, 360, 16), 10, Color("ffbbbf"))
	boss_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	dialogue_panel = TransmissionPanel.new()
	dialogue_panel.set("kind", TransmissionPanel.Kind.RADIO)
	add_child(dialogue_panel)
	dialogue_panel.position = Vector2(117,260)
	dialogue_panel.size = Vector2(406,77)
	dialogue_title = _label(dialogue_panel, Rect2(21, 3, 368, 12), 11, Color("83e3d7"))
	dialogue_text = _label(dialogue_panel, Rect2(8, 17, 390, 44), 16)
	dialogue_hint = _label(dialogue_panel, Rect2(8, 62, 390, 12), 8, Color("acb9d0"))
	dialogue_panel.hide()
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
	if notice_time > 0.0 and not get_tree().paused:
		notice_time -= delta
	notice.visible = notice_time > 0.0 and current.is_empty()
	banner.visible = notice.visible
	var opacity := clampf(minf(notice_duration-notice_time, notice_time)/0.16, 0, 1)
	banner.modulate.a = opacity
	banner.position.y = roundf(48 - 5*(1-opacity))
	dialogue_panel.visible = not current.is_empty() and not overlay.visible
	if not current.is_empty() and not bool(current["blocking"]) and not overlay.visible:
		line_time -= delta
		if line_time <= 0.0:
			advance_dialogue()
	if not GameManager.campaign_active or GameManager.section_index < 0:
		patrol_marker.hide()
		return
	var section: Dictionary = GameManager.sections[GameManager.section_index]
	if last_zone != GameManager.section_index:
		last_zone = GameManager.section_index
		toast(section["id"] + "  /  " + section["title"], 2.5)
	heading.text = "%s  ·  %s" % [section["id"], section["title"]]
	energy_status.text = "PV %d/%d" % [GameManager.health, GameManager.MAX_HEALTH]
	objective.text = section["objective"]
	var remaining: Array[String] = []
	for task in section["tasks"]:
		if not GameManager.has_key(task["key"]):
			remaining.append(task["label"])
	var count: int = section["tasks"].size()
	if mission.total != count or mission.completed != count - remaining.size():
		mission.total = count
		mission.completed = count - remaining.size()
		mission.queue_redraw()
	tasks.text = "› " + remaining[0] if not remaining.is_empty() else "Objetivo cumplido · Busca la salida →"
	var level := get_tree().current_scene
	combat_status.get_parent().visible = is_instance_valid(level) and level.has_method("remaining_patrols")
	patrol_marker.show_target(level.last_patrol() if combat_status.get_parent().visible and current.is_empty() and not overlay.visible else null)
	if combat_status.get_parent().visible:
		var patrols: int = level.remaining_patrols()
		combat_status.text = "SELLO · %d/%d" % [level.patrol_total - patrols, level.patrol_total] if patrols > 0 else "SELLO LIBERADO"
		combat_status.modulate = Color.WHITE if patrols > 0 else Color("8ce5dc")
		if remaining.is_empty() and patrols > 0:
			tasks.text = "› Derrota a los enemigos para abrir la salida"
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
	var target := nearest if current.is_empty() and not overlay.visible else null
	if target != prompt_target or (not is_instance_valid(target) and prompt_card.modulate.a > 0 and not (prompt_tween and prompt_tween.is_running())):
		prompt_target = target
		if prompt_tween: prompt_tween.kill()
		prompt_tween = create_tween()
		prompt_tween.tween_property(prompt_card,"modulate:a",1.0 if is_instance_valid(target) else 0.0,0.15)
	if is_instance_valid(target):
		prompt.text = ("[Y]  " if prompt_pad else "[F]  ") + target.title
		prompt_card.size.y = maxf(18,prompt.get_minimum_size().y+5)
		prompt_card.position = (target.get_global_transform_with_canvas().origin - Vector2(70,48+roundf(sin(Time.get_ticks_msec()*0.004)))).clamp(Vector2(3,52),get_viewport().get_visible_rect().size-prompt_card.size-Vector2(3,3)).round()
	var boss := get_tree().get_first_node_in_group("active_boss")
	boss_bar.visible = is_instance_valid(boss)
	boss_title.visible = is_instance_valid(boss)
	if is_instance_valid(boss):
		boss_bar.max_value = boss.max_health
		boss_bar.value = boss.health
		boss_title.text = "%s · FASE %d · %s" % [boss.display_name, boss.phase, boss.state_label()]

func toast(text: String, seconds: float = 3.5) -> void:
	notice.text = text
	notice_time = seconds
	notice_duration = seconds

func interact_nearest() -> void:
	if is_instance_valid(nearest) and not overlay.visible and (current.is_empty() or not bool(current["blocking"])) and not GameManager.transitioning:
		nearest.interact()

func dialogue(title: String, lines: Array, blocking: bool, reading_record := false) -> void:
	var pages: Array[String] = []
	var font := dialogue_text.get_theme_font("font")
	for paragraph in lines:
		var rows: Array[String] = []
		var row := ""
		for word in str(paragraph).split(" ", false):
			var candidate := word if row.is_empty() else row + " " + word
			if font.get_string_size(candidate, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x > 386 and not row.is_empty():
				rows.append(row)
				row = word
				if rows.size() == 2:
					pages.append("\n".join(rows))
					rows.clear()
			else:
				row = candidate
		rows.append(row)
		pages.append("\n".join(rows))
	var dialogue_entry := {"title": title, "lines": pages, "blocking": blocking}
	if reading_record:
		pending.push_front(dialogue_entry)
	else:
		pending.append(dialogue_entry)
	if current.is_empty() or (reading_record and not bool(current["blocking"])):
		_next_dialogue()

func _next_dialogue() -> void:
	if pending.is_empty():
		current = {}
		_sync_pause()
		return
	current = pending.pop_front()
	line_index = 0
	_show_line()
	_sync_pause()

func _show_line() -> void:
	dialogue_panel.modulate.a = 0
	create_tween().tween_property(dialogue_panel,"modulate:a",1.0,0.15)
	dialogue_title.text = current["title"]
	dialogue_text.text = current["lines"][line_index]
	var action := "cerrar" if line_index + 1 == current["lines"].size() else "siguiente"
	dialogue_hint.text = "F / Enter / Y: %s · Esc / B: cerrar   %d/%d" % [action, line_index + 1, current["lines"].size()] if current["blocking"] else "LUMA · transmisión en movimiento"
	line_time = maxf(4.5, float(dialogue_text.text.length()) * 0.045)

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
	current = {}
	notice_time = 0.0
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

func show_options() -> void:
	_begin_overlay("OPCIONES")
	var guide := Label.new()
	guide.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	guide.text = "A/D  Mover     Espacio  Saltar     K  Dash    L  Bloquear\nJ  Ataque     I  Fuerte     F  Usar     Tab  Archivo"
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
			if not current.is_empty() and bool(current["blocking"]):
				advance_dialogue()
				get_viewport().set_input_as_handled()
			elif hud.visible and is_instance_valid(nearest):
				interact_nearest()
				get_viewport().set_input_as_handled()
	elif event is InputEventKey or event is InputEventMouseButton:
		prompt_pad = false

func _unhandled_input(event: InputEvent) -> void:
	if GameManager.transitioning or result_open:
		return
	if not current.is_empty() and not overlay.visible:
		if event.is_action_pressed("interact") or event.is_action_pressed("ui_accept"):
			advance_dialogue()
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
