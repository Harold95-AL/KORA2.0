extends Control
## Proyecta el objetivo en el HUD y reserva los márgenes de la cámara.
var bearing := Vector2.ZERO
var _accent := Color("00f0ff")
var _clock := 0.0

func follow(target: Node2D, player: Node2D, lift: float, accent: Color, safe: Rect2, highlighted: bool, delta: float) -> void:
	if not is_instance_valid(target) or not is_instance_valid(player) or safe.size.x <= 0 or safe.size.y <= 0:
		hide()
		return
	_clock += delta
	_accent = accent
	var point := target.get_global_transform_with_canvas() * Vector2(0, -lift)
	var distance := player.global_position.distance_to(target.global_position)
	var opacity := 0.84 * smoothstep(58.0, 122.0, distance)
	bearing = Vector2.ZERO
	if safe.has_point(point):
		point.y -= roundf(sin(_clock * 3.4))
	else:
		var center := safe.get_center()
		var offset := point - center
		var extent := safe.size * 0.5
		var edge_ratio := maxf(absf(offset.x) / extent.x, absf(offset.y) / extent.y)
		point = center + offset / edge_ratio
		bearing = offset.normalized()
		opacity = 0.86 if highlighted else 0.46 * smoothstep(135.0, 250.0, distance)
		opacity *= smoothstep(58.0, 100.0, distance)
	modulate.a = move_toward(modulate.a if visible else 0.0, opacity, delta * 6.0)
	position = point.round()
	visible = modulate.a > 0.01 or opacity > 0.01
	queue_redraw()

func _draw() -> void:
	var dark := Color("081225")
	if bearing != Vector2.ZERO:
		var side := bearing.orthogonal()
		var tip := (bearing * 5).round()
		var left := (-bearing * 3 + side * 4).round()
		var right := (-bearing * 3 - side * 4).round()
		var arrow := PackedVector2Array([left, tip, right])
		draw_polyline(arrow, dark, 4)
		draw_polyline(arrow, _accent, 2)
		return
	var diamond := PackedVector2Array([Vector2(-4, 0), Vector2(0, -4), Vector2(4, 0), Vector2(0, 4)])
	draw_colored_polygon(diamond, dark)
	diamond.append(diamond[0])
	draw_polyline(diamond, _accent, 1)
	draw_rect(Rect2(-1, -1, 2, 2), Color("e9f8ff"))
