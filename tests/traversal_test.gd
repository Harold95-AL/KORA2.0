extends SceneTree
## Usa la física REAL del jugador para comprobar cada conexión entre islas.
## Las amenazas se desactivan aquí; el combate se prueba por separado.
var gm: Node
var ui: Node
var failures := 0
var checks := 0

func _initialize() -> void:
	call_deferred("run")

func frame() -> void:
	await physics_frame
	await process_frame

func check(condition: bool, label: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		push_error(label)
	else:
		print("OK: ", label)

func reset_input() -> void:
	for action in ["move_left", "move_right", "jump", "dash"]:
		Input.action_release(action)

func jump_between(player, start: Rect2, target: Rect2, direction: float, use_dash := false) -> bool:
	reset_input()
	player.motion = load("res://scripts/player/lab_motion.gd").new()
	player.previous_keys.clear()
	var rise := start.position.y - target.position.y
	var gap := target.position.x - start.end.x if direction > 0.0 else start.position.x - target.end.x
	var launch := 46.0 if rise > 20.0 and gap < 20.0 else 18.0
	player.position = Vector2(start.end.x - launch if direction > 0.0 else start.position.x + launch, start.position.y - 0.2)
	player.velocity = Vector2.ZERO
	player.sprite.play("idle")
	for i in range(3):
		await frame()
	player.velocity.x = 210.0 * direction
	Input.action_press("move_right" if direction > 0.0 else "move_left")
	if not (target.size.x == 64 and rise < 0): Input.action_press("jump")
	var landed := false
	for i in range(95):
		if use_dash and i == 20: Input.action_press("dash")
		if i == 21: Input.action_release("dash")
		await frame()
		if target.size.x < 200.0 and (player.position.x - (target.get_center().x - direction * 18.0)) * direction > 0.0:
			Input.action_release("move_right")
			Input.action_release("move_left")
		if player.position.y > maxf(start.position.y, target.position.y) + 180:
			break
		if player.is_on_floor() and absf(player.position.y - target.position.y) < 3.0 and player.position.x >= target.position.x - 8 and player.position.x <= target.end.x + 8:
			landed = true
			break
	reset_input()
	return landed

func run() -> void:
	gm = root.get_node("GameManager")
	ui = root.get_node("GameUI")
	gm.instant_transitions = true
	var first_section := "--section-1" in OS.get_cmdline_user_args()
	var second_section := "--section-2" in OS.get_cmdline_user_args()
	var third_section := "--section-3" in OS.get_cmdline_user_args()
	var indices := range(6, 9) if third_section else range(3 if second_section else 0, 6 if second_section else (3 if first_section else 12))
	if "--section-4" in OS.get_cmdline_user_args(): indices = range(9, 12)
	for index in indices:
		gm.goto_section(index, true)
		for i in range(10):
			await frame()
		ui.clear_dialogues()
		gm.campaign_active = false
		var level := current_scene
		var player = level.get_node("Player")
		player.respawn_y = 10000.0
		for entity in level.get_node("Entities").get_children():
			if entity.get_script() != load("res://scripts/entities/moving_platform.gd"):
				entity.set_process(false)
				entity.set_physics_process(false)
			if entity.get_script() == load("res://scripts/entities/door.gd"):
				entity.get_node("CollisionShape2D").disabled = true
		var main: Array[Rect2] = []
		var islands: Array[Rect2] = []
		for block in level.get_node("Geometry").get_children():
			var size: Vector2 = block.get_node("CollisionShape2D").shape.size
			if size.x > 24:
				var rect := Rect2(block.position, size)
				islands.append(rect)
				if block.get_meta("route_surface", false):
					main.append(rect)
		for i in range(main.size() - 1):
			var start := main[i]
			var target := main[i + 1]
			var direction := 1.0 if target.get_center().x > start.get_center().x else -1.0
			var gap := target.position.x - start.end.x if direction > 0.0 else start.position.x - target.end.x
			if (index == 8 and i == 0) or gap <= 100.0 or (index != 8 and gap <= 230.0):
				check(await jump_between(player, start, target, direction, gap>170), "%d.%d conexión %d%s" % [index / 3 + 1, index % 3 + 1, i + 1," DASH" if gap>170 else ""])
				if gap>170:
					check(not await jump_between(player,start,target,direction),"Cruce exige dash %d/%d" % [index,i])
			elif index == 8:
				# Los descansos del descenso permiten pasar por una repisa central.
				var bridge := Rect2(708, (start.position.y + target.position.y) / 2.0, 64, 12)
				check(await jump_between(player, start, bridge, direction), "3.3 repisa central %d" % i)
				check(await jump_between(player, bridge, target, direction), "3.3 salida de repisa %d" % i)
			else:
				var carrier: Node2D
				for entity in level.get_node("Entities").get_children():
					if entity.get_script() == load("res://scripts/entities/moving_platform.gd") and entity.origin.x >= start.end.x and entity.origin.x < target.position.x:
						carrier = entity
				if not is_instance_valid(carrier):
					check(false, "Falta plataforma para conexión %d/%d" % [index, i])
					continue
				carrier.elapsed = 0.0
				await frame()
				# El primer salto se evalúa con el transporte en el extremo cercano.
				var initial: Vector2 = carrier.origin
				carrier.set_physics_process(false)
				carrier.position = initial
				await frame()
				check(await jump_between(player, start, Rect2(initial, Vector2(carrier.width, 12)), 1.0), "%d embarque" % index)
				if not carrier.unstable:
					player.position = initial + Vector2(carrier.width * 0.5, -0.2)
					player.velocity = Vector2.ZERO
					for j in range(3): await frame()
					var before: Vector2 = player.position
					carrier.set_physics_process(true)
					for j in range(int(carrier.duration * 30)):
						await frame()
					check(player.position.x > before.x + carrier.travel.x * 0.7, "%d transporte mantiene al jugador" % index)
					carrier.set_physics_process(false)
				check(await jump_between(player, Rect2(carrier.position, Vector2(carrier.width, 12)), target, 1.0), "%d desembarque" % index)
		var side_routes := {
			6: [[5,"RescueApproach","RescuePerch",5,-1], [10,"Block13","Block14",6,-1]],
			7: [[2,"Block10","Block11",9,1], [6,"Block12","Block13",10,1]],
			8: [[10,"EchoApproach","EchoPerch",9,-1]],
			9: [[6,"EcoAcceso","EcoAlto","CristalDelEco",-1]],
			10: [[8,"Block10","Block11",6,1]]
		}
		for route in side_routes.get(index, []):
			var base := main[int(route[0])]
			var ledges: Array[Rect2] = []
			for name in [route[1],route[2]]:
				var body = level.get_node("Geometry/" + name)
				ledges.append(Rect2(body.position,body.get_node("CollisionShape2D").shape.size))
			var approach := Rect2(ledges[0].position.x - 100,base.position.y,78,48)
			check(await jump_between(player,approach,ledges[0],1), "Acceso " + route[1])
			check(await jump_between(player,ledges[0],ledges[1],1,true), "Dash hasta " + route[2])
			var station_name: String = route[3] if route[3] is String else "InteractiveTerminal%d" % route[3]
			var station = level.get_node("Entities/" + station_name)
			station.set_process(true)
			for tick in range(30):
				await frame()
				if station.can_interact(): break
				Input.action_press("move_right")
			reset_input()
			check(station.can_interact(), "Interacción " + station.title)
			if station.can_interact():
				station.interact()
				var obtained: bool = gm.has_key(station.state_key) if station.record_id.is_empty() else root.get_node("NarrativeManager").records.has(station.record_id)
				check(obtained, "Obtenido " + station.title)
				ui.clear_dialogues()
			check(await jump_between(player,ledges[1],main[9] if index == 10 else base,route[4]), "Regreso " + route[2])
			if index in [9, 10]:
				for hazard in level.get_node("Entities").get_children():
					if hazard.get_script() != load("res://scripts/entities/hazard.gd"): continue
					if absf(player.position.y - hazard.position.y) > 4: continue
					check(player.position.x < hazard.position.x - 13 or player.position.x > hazard.position.x + hazard.width + 13, "Retorno libre de pinchos " + hazard.name)
		if index == 11:
			var arena := main.back() as Rect2
			for ledge in get_nodes_in_group("arena_platforms"):
				var perch := Rect2(ledge.position, Vector2(ledge.width, 12))
				var launch := Rect2(perch.position.x - 130, arena.position.y, 100, arena.size.y)
				check(await jump_between(player,launch,perch,1), "Saren acceso " + ledge.name)
				check(await jump_between(player,perch,arena,1), "Saren retorno " + ledge.name)
		if index == 5:
			var arena := main.back() as Rect2
			for shelf_name in ["Block6", "Block7"]:
				var shelf = level.get_node("Geometry/" + shelf_name)
				var perch := Rect2(shelf.position, shelf.get_node("CollisionShape2D").shape.size)
				var launch := Rect2(perch.position.x - 135, arena.position.y, 100, arena.size.y)
				check(await jump_between(player, launch, perch, 1), "ORÚ acceso " + shelf_name)
				check(await jump_between(player, perch, arena, 1), "ORÚ retorno " + shelf_name)
		if index in [0, 1, 3, 4]:
			var shelf_names := ["Escalon", "Mirador"] if index == 0 else ["Block13", "Block14", "Block15"]
			if index == 3: shelf_names = ["Block11", "Block12"]
			if index == 4: shelf_names = ["Block9", "Block10"]
			var branch: Array[Rect2] = []
			for shelf_name in shelf_names:
				var shelf = level.get_node("Geometry/" + shelf_name)
				branch.append(Rect2(shelf.position, shelf.get_node("CollisionShape2D").shape.size))
			var base := main[4 if index >= 3 else 2]
			var approach := Rect2(base.position.x - 100, base.position.y, branch[0].position.x - base.position.x + 78, base.size.y)
			check(await jump_between(player, approach, branch[0], 1), "Acceso opcional %d" % index)
			for j in range(branch.size()-1):
				check(await jump_between(player, branch[j], branch[j+1], 1, j == branch.size()-2), "Escalón opcional %d/%d" % [index,j])
			var terminal = level.get_node("Entities/InteractiveTerminal6" if index == 0 else ("Entities/InteractiveTerminal9" if index >= 3 else "Entities/InteractiveTerminal5"))
			terminal.set_process(true)
			for tick in range(30):
				await frame()
				if terminal.can_interact(): break
				Input.action_press("move_right")
			reset_input()
			check(terminal.can_interact(), "Registro al alcance %s" % terminal.record_id)
			if terminal.can_interact():
				terminal.interact()
				check(root.get_node("NarrativeManager").records.has(terminal.record_id), "Registro obtenido %s" % terminal.record_id)
				ui.clear_dialogues()
			check(await jump_between(player, branch[-1], main[5 if index >= 3 else 3], 1), "Regreso opcional %d" % index)
		reset_input()
	print("RECORRIDOS: ", checks, " comprobaciones, ", failures, " fallos")
	quit(0 if failures == 0 else 1)
