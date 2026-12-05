extends Control
## Identifica al último enemigo del sello dentro y fuera del encuadre.
var bearing := Vector2.ZERO

func show_target(target: Node2D) -> void:
	visible = is_instance_valid(target)
	if not visible:
		return
	var viewport_size := get_viewport_rect().size
	var safe_area := Rect2(Vector2(18, 77), viewport_size - Vector2(36, 108))
	var point := target.get_global_transform_with_canvas() * Vector2(0, -49)
	bearing = Vector2.ZERO
	if not safe_area.has_point(point):
		var center := safe_area.get_center()
		bearing = (point - center).normalized()
		var extent := safe_area.size * 0.5
		var weight := maxf(absf(point.x - center.x) / extent.x, absf(point.y - center.y) / extent.y)
		point = center + (point - center) / weight
	position = point.round()
	queue_redraw()

func _draw() -> void:
	var outline := PackedVector2Array([Vector2(-7, 0), Vector2(0, -7), Vector2(7, 0), Vector2(0, 7)])
	draw_colored_polygon(outline, Color("111625"))
	var diamond := PackedVector2Array([Vector2(-5, 0), Vector2(0, -5), Vector2(5, 0), Vector2(0, 5), Vector2(-5, 0)])
	draw_polyline(diamond, Color("ffcb90"), 1.0)
	if bearing != Vector2.ZERO:
		var side := bearing.orthogonal()
		draw_colored_polygon(PackedVector2Array([(bearing * 11).round(), (bearing * 5 + side * 3).round(), (bearing * 5 - side * 3).round()]), Color("ffcb90"))
	else:
		draw_rect(Rect2(-1, -1, 2, 2), Color("ffcb90"))
