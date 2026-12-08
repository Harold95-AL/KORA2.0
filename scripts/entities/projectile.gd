extends Node2D

const SHOOTER_FRAMES = preload("res://assets/sprites/enemies/projectiles/ranged/frames.tres")
const CrystalCues = preload("res://scripts/entities/crystal_cues.gd")

var velocity := Vector2.ZERO
var age: float = 0.0
var ground_wave := false
var wave_frames: SpriteFrames
var shard_frames: SpriteFrames
var damage := 2
var use_shooter_art := false

func _ready() -> void:
	if wave_frames:
		var wave := AnimatedSprite2D.new()
		wave.sprite_frames = wave_frames
		wave.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		wave.scale = Vector2(0.625, 0.625)
		wave.position.y = 4.0
		wave.flip_h = velocity.x < 0.0
		add_child(wave)
		wave.play(&"ground_wave")
		return
	if use_shooter_art or shard_frames:
		var flight := _make_effect("Flight")
		# La hoja mira a la izquierda. El núcleo queda sobre el punto de colisión.
		if use_shooter_art:
			flight.offset = Vector2(3, 0)
		flight.rotation = velocity.angle() + (PI if use_shooter_art else 0.0)
		add_child(flight)
		flight.play(&"flight" if use_shooter_art else &"shard_flight")

func _physics_process(delta: float) -> void:
	var previous := global_position
	var next := previous + velocity * delta
	var wall_query := PhysicsRayQueryParameters2D.create(previous,next,1)
	var wall := get_world_2d().direct_space_state.intersect_ray(wall_query)
	if not wall.is_empty():
		_finish_hit(wall["position"])
		return
	global_position = next
	age += delta
	var player := get_tree().get_first_node_in_group("player") as KoraPlayer
	if is_instance_valid(player):
		var center := player.global_position + Vector2(0, -19)
		var closest := Geometry2D.get_closest_point_to_segment(center,previous,next)
		if center.distance_to(closest) < 22.0:
			player.take_damage(damage, global_position)
			_finish_hit(closest)
			return
	if age > 4.5:
		queue_free()

func _finish_hit(contact: Vector2) -> void:
	if use_shooter_art or shard_frames:
		# El destello sobrevive al proyectil y carece de colisión.
		var impact := _make_effect("Impact")
		impact.z_index = 1
		get_parent().add_child(impact, true)
		impact.global_position = contact
		impact.global_rotation = velocity.angle() + (PI if use_shooter_art else 0.0)
		impact.animation_finished.connect(impact.queue_free, CONNECT_ONE_SHOT)
		impact.play(&"impact" if use_shooter_art else &"shard_impact")
	queue_free()

func _make_effect(node_name: String) -> AnimatedSprite2D:
	var effect := AnimatedSprite2D.new()
	effect.name = node_name
	effect.sprite_frames = shard_frames if shard_frames else SHOOTER_FRAMES
	effect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	return effect

func _draw() -> void:
	if use_shooter_art or wave_frames or shard_frames:
		return
	var forward := velocity.normalized() if not velocity.is_zero_approx() else Vector2.RIGHT
	CrystalCues.boss_pulse(self, ground_wave, forward)

