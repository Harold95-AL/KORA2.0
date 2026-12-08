extends Node
## Progreso de sesión. Mecanismos persistentes y combate temporal son independientes.
const MAX_HEALTH := 6
var sections: Array = []
var section_index: int = -1
var health: int = MAX_HEALTH
var checkpoints: Dictionary = {}
var mechanisms: Dictionary = {}
var completed: Array[int] = []
var campaign_active := false
var transitioning := false
var instant_transitions := false
var _cloud: JavaScriptObject
var _cloud_snapshot := ""

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	sections = JSON.parse_string(FileAccess.get_file_as_string("res://data/sections.json"))

func connect_cloud_progress() -> void:
	if _cloud != null or not OS.has_feature("web"):
		return
	var browser := JavaScriptBridge.get_interface("window")
	_cloud = browser.KoraCloud
	if _cloud == null:
		return
	var snapshot := str(_cloud.loadSave())
	if not snapshot.is_empty():
		_restore_progress(snapshot)
	_cloud_snapshot = _encode_progress()

func has_cloud_account() -> bool:
	return _cloud != null

func save_progress() -> void:
	if _cloud == null:
		return
	var snapshot := _encode_progress()
	if snapshot != _cloud_snapshot and bool(_cloud.queueSave(snapshot)):
		_cloud_snapshot = snapshot

func _encode_progress() -> String:
	var positions := {}
	for key in checkpoints:
		var position: Vector2 = checkpoints[key]
		positions[key] = [position.x, position.y]
	return JSON.stringify({
		"version": 1,
		"section": section_index,
		"checkpoints": positions,
		"mechanisms": mechanisms,
		"completed": completed,
		"flags": NarrativeManager.flags,
		"records": NarrativeManager.records,
	})

func _restore_progress(snapshot: String) -> void:
	var data: Variant = JSON.parse_string(snapshot)
	if data is not Dictionary or data.get("version") != 1:
		return
	var saved_section: Variant = data.get("section")
	if typeof(saved_section) not in [TYPE_FLOAT, TYPE_INT]:
		return
	if saved_section < -1 or saved_section >= sections.size() or saved_section != floorf(saved_section):
		return
	section_index = int(saved_section)
	checkpoints.clear()
	mechanisms.clear()
	completed.clear()
	NarrativeManager.reset()
	for index in range(sections.size()):
		var key := str(index)
		var positions: Variant = data.get("checkpoints")
		var position: Variant = positions.get(key) if positions is Dictionary else null
		if position is Array and position.size() == 2:
			if typeof(position[0]) in [TYPE_FLOAT, TYPE_INT] and typeof(position[1]) in [TYPE_FLOAT, TYPE_INT]:
				var checkpoint_position := Vector2(position[0], position[1])
				if checkpoint_position.is_finite():
					checkpoints[key] = checkpoint_position
		var saved_mechanisms: Variant = data.get("mechanisms")
		if saved_mechanisms is Dictionary and saved_mechanisms.get(key) is Dictionary:
			mechanisms[key] = _saved_booleans(saved_mechanisms[key])
		var saved_completed: Variant = data.get("completed")
		if saved_completed is Array and float(index) in saved_completed:
			completed.append(index)
	var flags: Variant = data.get("flags")
	if flags is Dictionary:
		NarrativeManager.flags = _saved_booleans(flags)
	var records: Variant = data.get("records")
	if records is Dictionary:
		for id in records:
			if NarrativeManager.content.has(id) and records[id] == true:
				NarrativeManager.records[id] = true

func _saved_booleans(values: Dictionary) -> Dictionary:
	var result := {}
	for key in values:
		if values[key] is bool:
			result[key] = values[key]
	return result

func new_game() -> void:
	checkpoints.clear()
	mechanisms.clear()
	completed.clear()
	NarrativeManager.reset()
	section_index = -1
	health = MAX_HEALTH
	campaign_active = false
	save_progress()
	change_scene("res://levels/Prologue.tscn")

func continue_game() -> void:
	if has_cloud_account() and section_index == sections.size() - 1 and section_index in completed:
		change_scene("res://levels/Epilogue.tscn")
	else:
		goto_section(section_index)

func state() -> Dictionary:
	var key := str(section_index)
	if not mechanisms.has(key):
		mechanisms[key] = {}
	return mechanisms[key]

func has_key(key: String) -> bool:
	return bool(state().get(key, false))

func set_key(key: String, value: bool = true) -> void:
	if not key.is_empty():
		state()[key] = value
		save_progress()

func requirements_met(keys: PackedStringArray) -> bool:
	for key in keys:
		if not has_key(key):
			return false
	return true

func enter_section(index: int, start: Vector2) -> Vector2:
	if section_index != index:
		section_index = index
		health = MAX_HEALTH
	campaign_active = true
	return checkpoints.get(str(index), start)

func checkpoint(position: Vector2) -> void:
	checkpoints[str(section_index)] = position
	save_progress()
	health = MAX_HEALTH

func damage(amount: int) -> void:
	if transitioning or not campaign_active:
		return
	health = maxi(0, health - amount)

func respawn() -> void:
	if transitioning or section_index < 0:
		return
	health = MAX_HEALTH
	# Recarga el nivel conservando las victorias y los mecanismos de la sesión.
	change_scene(sections[section_index]["scene"])

func respawn_at(position: Vector2) -> void:
	if transitioning or section_index < 0:
		return
	checkpoints[str(section_index)] = position
	save_progress()
	respawn()

func goto_section(index: int, fresh: bool = false) -> void:
	if transitioning or index < 0 or index >= sections.size():
		return
	if fresh:
		checkpoints.erase(str(index))
		mechanisms.erase(str(index))
	section_index = index
	health = MAX_HEALTH
	save_progress()
	change_scene(sections[index]["scene"])

func advance() -> void:
	if transitioning:
		return
	if section_index not in completed:
		completed.append(section_index)
	if section_index == sections.size() - 1:
		campaign_active = false
		save_progress()
		change_scene("res://levels/Epilogue.tscn")
	else:
		goto_section(section_index + 1)

func menu() -> void:
	campaign_active = false
	change_scene("res://ui/MainMenu.tscn")

func change_scene(path: String) -> void:
	if transitioning:
		return
	transitioning = true
	GameUI.close_overlay()
	GameUI.clear_dialogues()
	if not instant_transitions:
		await GameUI.fade(1.0)
	var error := get_tree().change_scene_to_file(path)
	if error != OK:
		push_error("No se pudo abrir: " + path)
	await get_tree().process_frame
	if not instant_transitions:
		await GameUI.fade(0.0)
	transitioning = false

