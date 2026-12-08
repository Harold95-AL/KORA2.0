extends Node2D
const PULSE = preload("res://scripts/entities/projectile.gd")
const ORU_FRAMES := preload("res://assets/sprites/enemies/oru/frames.tres")
const ORU_MOVES := ["arc", "wave", "mark"]
const CrystalCues = preload("res://scripts/entities/crystal_cues.gd")
const ATTACK_DURATION := 0.42
const RING_EXTENT := Vector2(150, 70)
const TARGET_EXTENT := Vector2(112, 90)
const FAN_ANGLES := [-0.22, 0.0, 0.22]
@export var display_name := "ORÚ"
@export var max_health: int = 300
@export var arena_left: float = 3000.0
@export var arena_right: float = 3720.0
@export var state_key := "boss"
@export var victory_story := "STORY_08"
@export var intro_story := "ORU_INTRO"
@export var saren := false
var health: int
var phase: int = 1
var active := false
var mode := "waiting"
var timer: float = 0.0
var warning_duration := 0.65
var move_index: int = 0
var target := Vector2.ZERO
var flash: float = 0.0
var chained_attacks := 0
var echo_fired := false
var player: KoraPlayer
var _oru_sprite: AnimatedSprite2D

func _ready() -> void:
	health = max_health
	if GameManager.has_key(state_key):
		mode = "defeated"
		health = 0
	else:
		add_to_group("enemies")
	if not saren:
		_oru_sprite = AnimatedSprite2D.new()
		_oru_sprite.name = "OruSprite"
		_oru_sprite.sprite_frames = ORU_FRAMES
		_oru_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		_oru_sprite.scale = Vector2(0.625, 0.625)
		_oru_sprite.position.y = -33.0
		add_child(_oru_sprite)
		_play_oru(&"idle")
		if mode == "defeated":
			_oru_sprite.animation = &"defeat"
			_oru_sprite.frame = ORU_FRAMES.get_frame_count(&"defeat") - 1
			_oru_sprite.pause()

func _physics_process(delta: float) -> void:
	player = get_tree().get_first_node_in_group("player") as KoraPlayer
	if not is_instance_valid(player) or mode == "defeated":
		queue_redraw()
		return
	flash = maxf(0.0, flash - delta)
	if not active:
		if player.global_position.x > arena_left + 42.0 and player.global_position.x < arena_right - 20.0:
			active = true
			get_tree().current_scene.set_meta("arena_active", true)
			add_to_group("active_boss")
			NarrativeManager.trigger(intro_story)
			mode = "rest"
			timer = 1.0
			_play_oru(&"vulnerable", 0.56)
		return
	phase = 2 if health <= max_health / 2 else 1
	if phase == 2 and saren:
		for platform in get_tree().get_nodes_in_group("arena_platforms"):
			platform.unstable = true
	timer -= delta
	if timer <= 0.0:
		match mode:
			"rest":
				chained_attacks = 0
				_warn()
			"warning":
				_fire()
				mode = "attack"
				timer = ATTACK_DURATION
				echo_fired = false
				if _oru_sprite:
					_play_oru(StringName("attack_" + ORU_MOVES[move_index]), timer)
			"attack":
				move_index = (move_index + 1) % (4 if saren else 3)
				if phase == 2 and chained_attacks == 0:
					chained_attacks += 1
					_warn()
				else:
					mode = "rest"
					timer = 0.95 if phase == 1 else 0.70
					_play_oru(&"vulnerable", 0.48)
	if mode == "attack" and move_index == 1 and phase == 2 and timer < 0.20 and not echo_fired:
		echo_fired = true
		_fire()
	queue_redraw()

func _warn() -> void:
	mode = "warning"
	timer = 0.65 if phase == 1 else 0.50
	if move_index == 2: timer = 0.50
	warning_duration = timer
	target = player.global_position
	if _oru_sprite:
		_play_oru(StringName("charge_" + ORU_MOVES[move_index]), timer)

func _fire() -> void:
	match move_index:
		0:
			if _inside_strike(player.global_position - global_position, RING_EXTENT):
				player.take_damage(2, global_position)
		1:
			for direction in [-1, 1]:
				_spawn(Vector2(direction * (265.0 if phase == 1 else 320.0), 0), Vector2(0, -12), true)
		2:
			# Marca fijada al comenzar el aviso: correr desde el centro no basta.
			if _inside_strike(player.global_position - target, TARGET_EXTENT):
				player.take_damage(2,target)
		3:
			var direction := _fan_direction()
			for angle in FAN_ANGLES:
				_spawn(direction.rotated(angle)*(280.0 if phase==1 else 340.0),Vector2(0,-50),false)

func _spawn(velocity: Vector2, offset: Vector2, ground: bool) -> void:
	var projectile := Node2D.new()
	projectile.set_script(PULSE)
	projectile.velocity = velocity
	projectile.ground_wave = ground
	if ground and _oru_sprite:
		projectile.wave_frames = ORU_FRAMES
	projectile.position = global_position + offset
	get_tree().current_scene.add_child(projectile)

func take_hit(amount: int) -> void:
	if not active or mode != "rest":
		return
	health = maxi(0, health - amount)
	flash = 0.12
	if health == 0:
		mode = "defeated"
		active = false
		if _oru_sprite:
			_oru_sprite.process_mode = Node.PROCESS_MODE_ALWAYS
			_play_oru(&"defeat")
		GameManager.set_key(state_key)
		remove_from_group("active_boss")
		remove_from_group("enemies")
		get_tree().current_scene.set_meta("arena_active", false)
		# El final del combate limpia proyectiles antes de la conversación.
		for child in get_tree().current_scene.get_children():
			if child.get_script() == PULSE:
				child.queue_free()
		NarrativeManager.trigger(victory_story)
	elif _oru_sprite:
		_oru_sprite.stop()
		_play_oru(&"hurt", 0.20)
	queue_redraw()

func _play_oru(clip: StringName, duration := 0.0) -> void:
	if not _oru_sprite:
		return
	var speed := 1.0
	if duration > 0.0:
		speed = ORU_FRAMES.get_frame_count(clip) / (ORU_FRAMES.get_animation_speed(clip) * duration)
	_oru_sprite.play(clip, speed)

func state_label() -> String:
	if mode == "rest":
		return "VULNERABLE · %.1f s" % maxf(timer,0.0)
	if mode == "warning":
		return ["DASH FUERA DEL ARCO", "SALTA · ONDAS", "DASH FUERA DE LA MARCA", "SALTO + DASH · ABANICO"][move_index]
	return "ESCUDO"

func hurt_rect() -> Rect2:
	var height := 90.0 if saren else 68.0
	return Rect2(global_position + Vector2(-38,-height),Vector2(76,height))

func _inside_strike(relative: Vector2, extent: Vector2) -> bool:
	return absf(relative.x) < extent.x and absf(relative.y) < extent.y

func _fan_direction() -> Vector2:
	return (target - global_position + Vector2(0, 28)).normalized()

func _draw_attack_cue() -> void:
	var charging := mode == "warning"
	var charge := clampf(1.0 - timer / warning_duration, 0.0, 1.0)
	var progress := clampf(1.0 - timer / ATTACK_DURATION, 0.0, 1.0)
	if move_index in [0, 2]:
		var center := Vector2.ZERO if move_index == 0 else target - global_position
		var extent := RING_EXTENT if move_index == 0 else TARGET_EXTENT
		var bounds := Rect2(center - extent, extent * 2.0)
		if charging:
			CrystalCues.area_warning(self, bounds, charge)
		else:
			CrystalCues.area_strike(self, bounds, progress)
	elif move_index == 1:
		var wave_origin := Vector2(0, -12)
		for direction in [Vector2.LEFT, Vector2.RIGHT]:
			if charging:
				CrystalCues.lane(self, wave_origin, wave_origin + direction * 102, charge, false)
			else:
				var elapsed := (0.20 if echo_fired else ATTACK_DURATION) - timer
				CrystalCues.burst(self, wave_origin, direction, clampf(elapsed / 0.15, 0.0, 1.0))
	else:
		var origin := Vector2(0, -50)
		var direction := _fan_direction()
		if charging:
			for angle in FAN_ANGLES:
				CrystalCues.aim(self, origin, origin + direction.rotated(angle) * 220, charge, false)
		else:
			CrystalCues.burst(self, origin, direction, minf(1.0, progress * 2.6))

func _draw() -> void:
	if _oru_sprite:
		if mode == "warning" or mode == "attack":
			_draw_attack_cue()
		return
	var color := Color("79d9d3") if mode == "rest" else Color("998ce3")
	if mode == "defeated":
		color = Color("556b87")
	if flash > 0.0:
		color = Color.WHITE
	var height := 90.0 if saren else 68.0
	draw_colored_polygon(PackedVector2Array([Vector2(-30, 0), Vector2(-38, -height * 0.6), Vector2(0, -height), Vector2(38, -height * 0.6), Vector2(30, 0)]), color)
	draw_circle(Vector2(0, -height * 0.55), 12, Color("1d2e45"))
	draw_circle(Vector2(0, -height * 0.55), 5, CrystalCues.GOLD if mode == "warning" else Color("e7f7ff"))
	if mode == "warning" or mode == "attack":
		_draw_attack_cue()

