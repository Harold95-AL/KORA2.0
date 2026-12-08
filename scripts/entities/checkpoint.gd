extends Area2D
var active := false
var _spark_time := 1.0

func _ready() -> void:
	add_to_group("checkpoints")
	body_entered.connect(_entered)
	call_deferred("_restore_active")

func _restore_active() -> void:
	var saved: Vector2 = GameManager.checkpoints.get(str(GameManager.section_index), Vector2(-999, -999))
	active = saved.distance_to(global_position) < 10.0
	_refresh_beacon()

func _entered(body: Node2D) -> void:
	if body is KoraPlayer and not active:
		for other in get_tree().get_nodes_in_group("checkpoints"):
			other.active = false
			other._refresh_beacon()
		active = true
		GameManager.checkpoint(global_position)
		_refresh_beacon(true)
		GameUI.checkpoint_feedback(self)
		create_tween().tween_method(_spark, 0.0, 1.0, 0.72)

func _refresh_beacon(animate := false) -> void:
	var sprite: AnimatedSprite2D = $Baliza
	sprite.stop()
	sprite.animation = &"activar" if active else &"reposo"
	if active and animate:
		sprite.play()
	elif active:
		sprite.frame = sprite.sprite_frames.get_frame_count(&"activar") - 1
	$Baliza.self_modulate = Color.WHITE if active else Color(0.78, 0.83, 0.90)

func _spark(progress: float) -> void:
	_spark_time = progress
	queue_redraw()

func _draw() -> void:
	if _spark_time >= 1.0:
		return
	var fade := 1.0 - _spark_time
	for index in 7:
		var spread := (float(index) - 3.0) * (3.0 + 5.0 * _spark_time)
		var height := 40.0 + 20.0 * _spark_time + (index % 3) * 6.0
		var center := Vector2(spread, -height).round()
		var color := Color("94f6df") if index % 2 == 0 else Color("ffe098")
		draw_rect(Rect2(center, Vector2(1, 2)), Color(color, fade))
		if index % 3 == 0:
			draw_rect(Rect2(center + Vector2(-1, 1), Vector2(3, 1)), Color(color, fade * 0.78))
