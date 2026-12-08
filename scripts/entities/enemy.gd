extends CharacterBody2D
## Dirección fijada durante el aviso: esquivar deja una apertura para atacar.
signal defeated

const PULSE = preload("res://scripts/entities/projectile.gd")
const CrystalCues = preload("res://scripts/entities/crystal_cues.gd")
const DUELIST_FRAMES = preload("res://assets/sprites/enemies/section_1/duelist/frames.tres")
const RANGED_FRAMES = preload("res://assets/sprites/enemies/section_1/ranged/frames.tres")
const BRUTE_FRAMES = preload("res://assets/sprites/enemies/brute/frames.tres")
const ATTACK_DURATION := 0.22
static var sprite_variants: Dictionary[String, SpriteFrames] = {}
@export var max_health := 110
@export var patrol_distance := 55.0
@export var speed := 80.0
@export_enum("duelist", "brute", "ranged") var attack_style := "duelist"
@export var combo_strikes := 1
var combat_sprite: AnimatedSprite2D
var hurt_time := 0.0
var health: int
var origin_x: float
var direction := -1.0
var mode := "patrol"
var timer := 0.0
var warning_duration := 0.55
var flash := 0.0
var strike := 0
var hit_done := false
var aim := Vector2.ZERO
var player: KoraPlayer
var campaign_spawn := Vector2.ZERO
var campaign_fall_limit := INF

func _ready() -> void:
	add_to_group("enemies")
	health = max_health
	origin_x = position.x
	if attack_style == "brute":
		_setup_sprite(BRUTE_FRAMES)
		return
	var ancestor := get_parent()
	while ancestor:
		var level_name := ancestor.scene_file_path.get_file()
		if level_name.begins_with("Level_"):
			var section := level_name.get_slice("_", 1).to_int()
			if section >= 1 and section <= 4 and attack_style in ["duelist", "ranged"]:
				_setup_sprite(_sprite_frames_for(section, attack_style))
			return
		ancestor = ancestor.get_parent()

func _setup_sprite(frames: SpriteFrames) -> void:
	combat_sprite = AnimatedSprite2D.new()
	combat_sprite.name = "CombatSprite"
	combat_sprite.sprite_frames = frames
	combat_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	combat_sprite.position.y = -23
	if attack_style == "ranged":
		combat_sprite.scale = Vector2(0.75, 0.75)
		combat_sprite.position.y = -19.5
	_sync_sprite_direction()
	add_child(combat_sprite)
	combat_sprite.play("idle")

func _sync_sprite_direction() -> void:
	combat_sprite.flip_h = direction < 0
	if attack_style == "ranged":
		# Centra el cuerpo en la colisión; el cañón ocupa el espacio por delante.
		combat_sprite.position.x = direction * 8.0

static func _sprite_frames_for(section: int, style: String) -> SpriteFrames:
	var base: SpriteFrames = RANGED_FRAMES if style == "ranged" else DUELIST_FRAMES
	if section == 1:
		return base
	var variant := "%d/%s" % [section, style]
	if not sprite_variants.has(variant):
		var frames := base.duplicate() as SpriteFrames
		for animation in frames.get_animation_names():
			var atlas := load("res://assets/sprites/enemies/section_%s/%s.png" % [variant, animation]) as Texture2D
			for index in frames.get_frame_count(animation):
				var frame := frames.get_frame_texture(animation, index).duplicate() as AtlasTexture
				frame.atlas = atlas
				frames.set_frame(animation, index, frame, frames.get_frame_duration(animation, index))
		sprite_variants[variant] = frames
	return sprite_variants[variant]

func _physics_process(delta: float) -> void:
	player = get_tree().get_first_node_in_group("player") as KoraPlayer
	if not is_instance_valid(player) or health <= 0: return
	if global_position.y > campaign_fall_limit:
		global_position = campaign_spawn
		velocity = Vector2.ZERO
		mode = "patrol"
	flash = maxf(0.0,flash-delta)
	velocity.y += 950.0*delta
	var difference := player.global_position-global_position
	velocity.x = 0.0
	match mode:
		"patrol":
			var reach := 340.0 if attack_style == "ranged" else 165.0
			if absf(difference.x) < reach and absf(difference.y) < 65.0 and _can_see_player():
				strike = 0
				_warn()
			else:
				if absf(position.x-origin_x) > patrol_distance or is_on_wall():
					direction = -1.0 if position.x>origin_x else 1.0
				if not _floor_ahead(): direction *= -1.0
				velocity.x = direction*speed
		"warning":
			timer -= delta
			if timer <= 0.0: _attack()
		"attack":
			timer -= delta
			if attack_style != "ranged":
				if _floor_ahead(): velocity.x = direction * _lunge_speed()
				if not hit_done and difference.x*direction >= -12.0 and difference.x*direction < _melee_reach() and absf(difference.y)<42.0:
					player.take_damage(3 if attack_style=="brute" else 2,global_position)
					hit_done = true
			if timer <= 0.0:
				strike += 1
				if strike < combo_strikes and absf(difference.x)<220 and absf(difference.y)<65:
					_warn(true)
				else:
					mode = "rest"
					timer = 0.8 if attack_style=="brute" else 0.65
					if combat_sprite:
						combat_sprite.play("rest")
		"rest":
			timer -= delta
			if timer <= 0.0: mode = "patrol"
	move_and_slide()
	if combat_sprite:
		hurt_time = maxf(0.0, hurt_time - delta)
		_sync_sprite_direction()
		if mode == "patrol":
			combat_sprite.play("hurt" if hurt_time > 0 else ("patrol" if absf(velocity.x) > 1.0 else "idle"))
		elif mode == "rest" and hurt_time <= 0.0 and combat_sprite.animation != &"rest":
			combat_sprite.play("rest")
	queue_redraw()

func _floor_ahead() -> bool:
	if not is_on_floor(): return true
	var query := PhysicsRayQueryParameters2D.create(global_position+Vector2(direction*26,-4),global_position+Vector2(direction*26,30),1)
	return not get_world_2d().direct_space_state.intersect_ray(query).is_empty()

func _can_see_player() -> bool:
	var query := PhysicsRayQueryParameters2D.create(global_position+Vector2(0,-22),player.global_position+Vector2(0,-22),1)
	return get_world_2d().direct_space_state.intersect_ray(query).is_empty()

func _warn(chained := false) -> void:
	mode = "warning"
	direction = 1.0 if player.global_position.x>=global_position.x else -1.0
	aim = player.global_position+Vector2(0,-20)
	timer = 0.38 if chained else (0.66 if attack_style=="brute" else 0.55)
	warning_duration = timer
	hit_done = false
	if combat_sprite:
		hurt_time = 0.0
		var frames := combat_sprite.sprite_frames
		var animation_time := frames.get_frame_count("warning") / frames.get_animation_speed("warning")
		combat_sprite.play("warning", animation_time / timer)

func _attack() -> void:
	mode = "attack"
	timer = ATTACK_DURATION
	if combat_sprite:
		combat_sprite.play("attack")
	if attack_style == "ranged":
		var shot := Node2D.new()
		shot.set_script(PULSE)
		shot.position = global_position+Vector2(0,-24)
		shot.velocity = (aim-shot.position).normalized()*300.0
		shot.damage = 2
		shot.use_shooter_art = true
		get_tree().current_scene.add_child(shot)

func take_hit(amount: int) -> void:
	if health <= 0: return
	var attacker := get_tree().get_first_node_in_group("player") as KoraPlayer
	var guarded := attack_style=="brute" and mode!="rest" and is_instance_valid(attacker) and (attacker.global_position.x-global_position.x)*direction>0
	if guarded and amount<60: amount = maxi(1,amount/4)
	elif guarded:
		mode = "rest"
		timer = 0.85
	health = maxi(0,health-amount)
	flash = 0.12
	if health==0:
		remove_from_group("enemies")
		defeated.emit()
		if combat_sprite:
			$CollisionShape2D.set_deferred("disabled", true)
			combat_sprite.modulate = Color.WHITE
			combat_sprite.animation_finished.connect(queue_free, CONNECT_ONE_SHOT)
			combat_sprite.play("defeat")
			queue_redraw()
		else:
			queue_free()
	elif combat_sprite:
		hurt_time = 0.12
		if mode in ["patrol", "rest"]:
			combat_sprite.stop()
			combat_sprite.play("hurt")

func hurt_rect() -> Rect2:
	return Rect2(global_position+Vector2(-17,-32),Vector2(34,32))

func _melee_reach() -> float:
	return 68.0 if attack_style == "brute" else 48.0

func _lunge_speed() -> float:
	return 310.0 if attack_style == "brute" else 380.0

func _draw_attack_cue() -> void:
	if mode == "warning":
		var charge := clampf(1.0 - timer / warning_duration, 0.0, 1.0)
		if attack_style == "ranged":
			CrystalCues.aim(self, Vector2(0, -24), aim - global_position, charge)
		else:
			var reach := _melee_reach() + _lunge_speed() * ATTACK_DURATION
			CrystalCues.lane(self, Vector2(direction * 15, -5), Vector2(direction * reach, -5), charge)
	elif mode == "attack":
		if attack_style == "ranged":
			var flash_progress := clampf((ATTACK_DURATION - timer) / 0.13, 0.0, 1.0)
			var shot_direction := Vector2(0, -24).direction_to(aim - global_position)
			CrystalCues.burst(self, Vector2(direction * 22, -22), shot_direction, flash_progress)
		else:
			var progress := clampf(1.0 - timer / ATTACK_DURATION, 0.0, 1.0)
			CrystalCues.slash(self, Vector2(direction * 7, -17), direction, _melee_reach() - 7.0, progress, attack_style == "brute")

func _draw() -> void:
	if health <= 0: return
	var color := Color("bd90ff") if attack_style=="ranged" else Color("f19474")
	if attack_style=="brute": color = Color("91a8ca")
	if mode=="rest": color = Color("79eda0")
	if flash>0: color = Color.WHITE
	if not combat_sprite:
		draw_colored_polygon(PackedVector2Array([Vector2(-19,0),Vector2(-16,-27),Vector2(0,-38),Vector2(19,-22),Vector2(19,0)]),color)
		draw_circle(Vector2(8*direction,-23),3,Color("182438"))
	else:
		combat_sprite.modulate = Color(1.35, 1.35, 1.35) if flash > 0 and mode in ["warning", "attack"] else Color.WHITE
	var bar_y := -50.0 if attack_style == "brute" else -43.0
	if attack_style == "brute":
		var center := Vector2(direction * 24, bar_y)
		var guard_color := Color("7bedbd") if mode == "rest" else Color("c4e7fa")
		var diamond := PackedVector2Array([center + Vector2(-3, 0), center + Vector2(0, -3),
			center + Vector2(3, 0), center + Vector2(0, 3), center + Vector2(-3, 0)])
		draw_polyline(diamond, Color("182438"), 3)
		draw_polyline(diamond, guard_color, 1)
		if mode != "rest":
			draw_rect(Rect2(center - Vector2.ONE, Vector2(2, 2)), guard_color)
	draw_line(Vector2(-18, bar_y), Vector2(-18 + 36.0 * health / max_health, bar_y), Color("f4c2a3"), 3)
	_draw_attack_cue()
