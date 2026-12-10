extends Node2D
const PULSE = preload("res://scripts/entities/projectile.gd")
const ORU_FRAMES := preload("res://assets/sprites/enemies/oru/frames.tres")
const SAREN_FRAMES := preload("res://assets/sprites/enemies/saren/frames.tres")
const MOVES := ["arc", "wave", "mark", "fan"]
const BossCues := preload("res://scripts/entities/boss_cues.gd")
const ATTACK_DURATION := 0.42
const RING_EXTENT := Vector2(150, 70)
const TARGET_EXTENT := Vector2(112, 90)
const FAN_ANGLES := [-0.22, 0.0, 0.22]
const FAN_CUE_LENGTH := 218.0
const WAVE_ORIGIN := Vector2(0, -12)
const FAN_ORIGIN := Vector2(0, -50)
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
var _boss_sprite: AnimatedSprite2D
var _cues: Node2D
var fan_cue_lengths: Array[float] = []

func _ready() -> void:
	health = max_health
	if GameManager.has_key(state_key):
		mode = "defeated"
		health = 0
	else:
		add_to_group("enemies")
	_boss_sprite = AnimatedSprite2D.new()
	_boss_sprite.name = "SarenSprite" if saren else "OruSprite"
	_boss_sprite.sprite_frames = SAREN_FRAMES if saren else ORU_FRAMES
	_boss_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_boss_sprite.scale = Vector2(0.52, 0.52) if saren else Vector2(0.75, 0.75)
	_boss_sprite.position.y = -46.0 if saren else -39.0
	add_child(_boss_sprite)
	_cues = BossCues.new()
	_cues.boss = self
	_cues.z_index = 1
	add_child(_cues)
	_play_clip(&"idle")
	if mode == "defeated":
		_boss_sprite.animation = &"defeat"
		_boss_sprite.frame = _boss_sprite.sprite_frames.get_frame_count(&"defeat") - 1
		_boss_sprite.pause()

func _physics_process(delta: float) -> void:
	player = get_tree().get_first_node_in_group("player") as KoraPlayer
	if not is_instance_valid(player) or mode == "defeated":
		_cues.queue_redraw()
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
			_play_clip(&"vulnerable", 0.56)
		return
	var previous_phase := phase
	phase = 2 if health <= max_health / 2 else 1
	if phase == 2 and saren:
		if previous_phase == 1:
			_play_clip(&"phase_2", maxf(0.04, minf(timer, 0.58)))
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
				if _boss_sprite:
					_play_clip(StringName("attack_" + MOVES[move_index]), timer)
			"attack":
				move_index = (move_index + 1) % (4 if saren else 3)
				if phase == 2 and chained_attacks == 0:
					chained_attacks += 1
					_warn()
				else:
					mode = "rest"
					timer = 0.95 if phase == 1 else 0.70
					_play_clip(&"vulnerable", 0.48)
	if mode == "attack" and move_index == 1 and phase == 2 and timer < 0.20 and not echo_fired:
		echo_fired = true
		_fire()
	_cues.queue_redraw()

func _warn() -> void:
	mode = "warning"
	timer = 0.65 if phase == 1 else 0.50
	if move_index == 2:
		timer = 0.50
	warning_duration = timer
	target = player.global_position
	if move_index == 3:
		_cache_fan_cue_lengths()
	if _boss_sprite:
		_play_clip(StringName("charge_" + MOVES[move_index]), timer)

func _fire() -> void:
	match move_index:
		0, 2:
			var bounds := strike_bounds()
			if bounds.has_point(player.global_position - global_position):
				player.take_damage(2, global_position + bounds.get_center(), not is_unblockable())
		1:
			for direction in [-1, 1]:
				_spawn(Vector2(direction * (265.0 if phase == 1 else 320.0), 0), WAVE_ORIGIN, true)
		3:
			var direction := _fan_direction()
			for angle in FAN_ANGLES:
				_spawn(direction.rotated(angle) * (280.0 if phase == 1 else 340.0), FAN_ORIGIN, false)

func _spawn(velocity: Vector2, offset: Vector2, ground: bool) -> void:
	var projectile := Node2D.new()
	projectile.set_script(PULSE)
	projectile.velocity = velocity
	projectile.ground_wave = ground
	if ground:
		projectile.wave_frames = _boss_sprite.sprite_frames
	elif saren:
		projectile.shard_frames = SAREN_FRAMES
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
		if _boss_sprite:
			_boss_sprite.process_mode = Node.PROCESS_MODE_ALWAYS
			_play_clip(&"defeat")
		GameManager.set_key(state_key)
		remove_from_group("active_boss")
		remove_from_group("enemies")
		get_tree().current_scene.set_meta("arena_active", false)
		# El final del combate limpia proyectiles antes de la conversación.
		for child in get_tree().current_scene.get_children():
			if child.get_script() == PULSE:
				child.queue_free()
		NarrativeManager.trigger(victory_story)
	elif _boss_sprite and _boss_sprite.animation != &"phase_2":
		_boss_sprite.stop()
		_play_clip(&"hurt", 0.20)
	_cues.queue_redraw()

func _play_clip(clip: StringName, duration := 0.0) -> void:
	if not _boss_sprite:
		return
	var frames := _boss_sprite.sprite_frames
	_boss_sprite.self_modulate = Color("edb9ff") if saren and phase == 2 and clip not in [&"phase_2", &"defeat"] else Color.WHITE
	var speed := 1.0
	if duration > 0.0:
		speed = frames.get_frame_count(clip) / (frames.get_animation_speed(clip) * duration)
	_boss_sprite.play(clip, speed)

func state_label() -> String:
	if mode == "rest":
		return "VULNERABLE · %.1f s" % maxf(timer,0.0)
	if mode == "warning":
		if is_unblockable():
			return "IMBLOQUEABLE · SAL CON DASH"
		if move_index == 1 and phase == 2:
			return "DOBLE ONDA · SALTA"
		return ["ARCO · RETROCEDE", "ONDA · SALTA", "MARCA · SAL CON DASH", "ABANICO · SALTO + DASH"][move_index]
	return "ESCUDO"

func is_unblockable() -> bool:
	return not saren and move_index == 2

func strike_bounds() -> Rect2:
	var center := Vector2.ZERO if move_index == 0 else target - global_position
	var extent := RING_EXTENT if move_index == 0 else TARGET_EXTENT
	return Rect2(center - extent, extent * 2.0)

func hurt_rect() -> Rect2:
	var height := 90.0 if saren else 68.0
	return Rect2(global_position + Vector2(-38,-height),Vector2(76,height))

func _fan_direction() -> Vector2:
	var direction := (target - global_position + Vector2(0, 28)).normalized()
	return Vector2.RIGHT if direction.is_zero_approx() else direction

func _cache_fan_cue_lengths() -> void:
	fan_cue_lengths.clear()
	var origin := global_position + FAN_ORIGIN
	var direction := _fan_direction()
	for angle in FAN_ANGLES:
		var end := origin + direction.rotated(angle) * FAN_CUE_LENGTH
		var query := PhysicsRayQueryParameters2D.create(origin, end, 1)
		var collision := get_world_2d().direct_space_state.intersect_ray(query)
		fan_cue_lengths.append(FAN_CUE_LENGTH if collision.is_empty() else origin.distance_to(collision.position))
