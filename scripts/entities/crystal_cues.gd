extends RefCounted
## Señales dibujadas a escala del mundo, con coordenadas enteras y sin relleno de área.

const INK := Color("21152d")
const GOLD := Color("ffd066")
const AMBER := Color("b97e49")
const CREAM := Color("fff0c8")
const CORAL := Color("ff7a88")
const WINE := Color("a44570")

static func lane(canvas: CanvasItem, start: Vector2, end: Vector2, charge: float, capped: bool = true) -> void:
	var length := start.distance_to(end)
	if length < 1.0:
		return
	var forward := start.direction_to(end)
	var side := forward.orthogonal()
	var count := clampi(floori(length / 18.0), 2, 9)
	for index in count:
		var fraction := float(index + 1) / (count + 1)
		var center := start.lerp(end, fraction).round()
		var lit := _traveling_glint(fraction, charge)
		_ink_line(canvas, PackedVector2Array([center - forward * 3 + side * 3, center + forward * 2,
			center - forward * 3 - side * 3]), AMBER.lerp(GOLD, lit))
	if capped:
		_crystal(canvas, end.round(), 4.0, AMBER.lerp(GOLD, charge))

static func aim(canvas: CanvasItem, start: Vector2, end: Vector2, charge: float, reticle: bool = true) -> void:
	var length := start.distance_to(end)
	if length < 1.0:
		return
	var forward := start.direction_to(end)
	var marks := clampi(floori(length / 34.0), 1, 9)
	for index in marks:
		var fraction := float(index + 1) / (marks + 1)
		var point := start.lerp(end, fraction).round()
		var color := AMBER.lerp(CREAM, _traveling_glint(fraction, charge))
		_ink_line(canvas, PackedVector2Array([point - forward * 3, point + forward * 3]), color)
	if reticle:
		var radius := 13.0 - roundf(charge * 3.0)
		for side: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
			var corner := end + side * radius
			_ink_line(canvas, PackedVector2Array([corner - Vector2(side.x * 3, 0), corner,
				corner - Vector2(0, side.y * 3)]), GOLD)
		_crystal(canvas, end.round(), 2.0, CREAM)

static func area_warning(canvas: CanvasItem, bounds: Rect2, charge: float) -> void:
	var color := AMBER.lerp(GOLD, 0.62 + charge * 0.38)
	var center := bounds.get_center()
	var arm := minf(bounds.size.x, bounds.size.y) * 0.12
	for side in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
		var corner: Vector2 = center + side * bounds.size * 0.5
		_ink_line(canvas, PackedVector2Array([corner - Vector2(side.x * arm, 0), corner,
			corner - Vector2(0, side.y * arm)]), color)
	for side in [-1.0, 1.0]:
		var edge := (center + Vector2(bounds.size.x * 0.5 * side, 0)).round()
		for index in [-1, 0, 1]:
			_crystal(canvas, edge + Vector2(0, index * 15), 3.0 if index == 0 else 2.0, color)
	for index in [-2, -1, 1, 2]:
		var fraction := float(index) / 3.0
		var tint := AMBER.lerp(GOLD, _traveling_glint(absf(fraction), charge))
		_crystal(canvas, center + Vector2(fraction * (bounds.size.x * 0.5 - 8.0), 0), 2.0, tint)
	_crystal(canvas, center, 4.0, CREAM.lerp(GOLD, charge * 0.7))

static func slash(canvas: CanvasItem, pivot: Vector2, facing: float, reach: float, progress: float, heavy: bool) -> void:
	var front := lerpf(-0.34, 0.91, progress)
	var height := 29.0 if heavy else 25.0
	var opacity := 1.0 - 0.84 * smoothstep(0.32, 1.0, progress)
	var outer := PackedVector2Array()
	var inner := PackedVector2Array()
	for index in range(8):
		var fraction := float(index) / 7.0
		var angle := front - 1.05 + fraction * 1.05
		var thickness := 1.5 + sin(fraction * PI) * (8.0 if heavy else 6.0)
		outer.append(_arc_point(pivot, facing, reach, height, angle))
		inner.append(_arc_point(pivot, facing, reach - thickness, height - thickness * 0.48, angle))
	for index in range(outer.size() - 1):
		_draw_facet(canvas, outer[index], outer[index + 1], inner[index], Color(WINE, opacity))
		_draw_facet(canvas, outer[index + 1], inner[index + 1], inner[index], Color(WINE, opacity))
	canvas.draw_polyline(outer, Color(CORAL, opacity), 2)
	canvas.draw_line(outer[4], outer[5], Color(CREAM, opacity), 1)
	for index in range(3):
		var angle := front - 0.93 + index * 0.29
		var point := _arc_point(pivot, facing, reach + progress * 6.0, height + 3.0, angle)
		_crystal(canvas, point, float(2 - index % 2), Color(CORAL, opacity * 0.8))

static func burst(canvas: CanvasItem, origin: Vector2, direction: Vector2, progress: float) -> void:
	if progress >= 1.0:
		return
	var side := direction.orthogonal()
	var opacity := (1.0 - progress) * 0.95
	_crystal(canvas, origin, 3.0 * (1.0 - progress * 0.5), Color(CREAM, opacity))
	for index in [-2, -1, 0, 1, 2]:
		var forward := 4.0 + progress * (18.0 if index == 0 else 12.0)
		var point: Vector2 = origin + direction * forward + side * index * (2.0 + progress * 5.0)
		var tail := point - direction * (3 if index == 0 else 2)
		canvas.draw_line(tail.round(), point.round(), Color(CORAL, opacity), 1)
		if index in [-2, 2]:
			_crystal(canvas, point, 1.0, Color(CREAM, opacity * 0.78))

static func area_strike(canvas: CanvasItem, bounds: Rect2, progress: float) -> void:
	var center := bounds.get_center()
	var reach := bounds.size.x * 0.5
	var polarity := 1.0 - smoothstep(0.25, 1.0, progress)
	var color := Color(CORAL, polarity)
	for side in [-1.0, 1.0]:
		var wave_x: float = roundf(lerpf(reach * 0.14, reach - 5.0, smoothstep(0.0, 1.0, progress))) * side
		var point := (center + Vector2(wave_x, -5)).round()
		var peak := maxf(5.0, minf(bounds.size.y * 0.30, 32.0) * (1.0 - progress * 0.63))
		var arc := PackedVector2Array([point + Vector2(-side * 24, 4), point + Vector2(-side * 11, -peak * 0.32),
			point + Vector2(-side * 4, -peak), point + Vector2(side * 4, -peak * 0.38), point + Vector2(side * 5, 2)])
		_ink_line(canvas, arc, color)
		_draw_facet(canvas, arc[1].round(), arc[2].round(), point, Color(WINE, polarity))
		_draw_facet(canvas, arc[2].round(), arc[3].round(), point, color)
		for index in range(3):
			var spark := point + Vector2(-side * (9 + index * 6), -peak * (1.14 - index * 0.18))
			_crystal(canvas, spark.round(), 2.0 - (index % 2), Color(CREAM, polarity * 0.7))
	_crystal(canvas, center, 4.0 * (1.0 - progress * 0.5), Color(CREAM, polarity * 0.8))

static func trap_warning(canvas: CanvasItem, width: float, charge: float) -> void:
	var count := maxi(1, roundi(width / 20.0))
	for index in count:
		var fraction := (index + 0.5) / count
		var x := roundf(fraction * width)
		var color := AMBER.lerp(GOLD, _traveling_glint(fraction, charge))
		var y := -4.0 - roundf(charge * 2.0)
		_ink_line(canvas, PackedVector2Array([Vector2(x - 4, y + 2), Vector2(x, y - 3), Vector2(x + 4, y + 2)]), color)

static func trap_strike(canvas: CanvasItem, width: float, progress: float) -> void:
	var count := maxi(1, roundi(width / 30.0))
	for index in count:
		var point := Vector2(roundf((index + 0.5) * width / count), -14)
		burst(canvas, point, Vector2.UP, progress)

static func unstable_surface(canvas: CanvasItem, width: float, progress: float) -> void:
	var count := maxi(1, roundi(width / 11.0))
	for index in count:
		var fraction := (index + 0.5) / count
		var x := roundf(fraction * width)
		var color := Color(AMBER, 0.60)
		if fraction <= progress:
			color = GOLD.lerp(CORAL, smoothstep(0.62, 0.94, progress))
		_crystal(canvas, Vector2(x, -3), 2.0, color)

static func boss_pulse(canvas: CanvasItem, ground: bool, forward: Vector2) -> void:
	var side := forward.orthogonal()
	var tip := (forward * 9).round()
	if ground:
		var top := (-Vector2.DOWN * 11 - forward * 3).round()
		var lip := (forward * 8 + Vector2.DOWN * 5).round()
		var tail := (-forward * 13 + Vector2.DOWN * 9).round()
		canvas.draw_colored_polygon(PackedVector2Array([tail, top, lip, (forward * 3 + Vector2.DOWN * 10).round()]), INK)
		canvas.draw_colored_polygon(PackedVector2Array([tail + Vector2(2 * forward.x, -1), top, lip, Vector2(0, 7)]), WINE)
		_ink_line(canvas, PackedVector2Array([tail, top, lip]), CORAL)
		canvas.draw_line(top, (-forward + Vector2.DOWN).round(), CREAM, 1)
	else:
		var back := (-forward * 8).round()
		var top := (side * 5).round()
		var bottom := (-side * 5).round()
		canvas.draw_colored_polygon(PackedVector2Array([tip, top, back, bottom]), WINE)
		_ink_line(canvas, PackedVector2Array([back, top, tip, bottom]), CORAL)
		_crystal(canvas, (forward * 2).round(), 2.0, CREAM)

static func _traveling_glint(fraction: float, progress: float) -> float:
	return 0.32 + 0.68 * maxf(progress * 0.68, 1.0 - absf(fraction - progress) * 3.2)

static func _arc_point(pivot: Vector2, facing: float, x_radius: float, y_radius: float, angle: float) -> Vector2:
	return (pivot + Vector2(cos(angle) * x_radius * facing, sin(angle) * y_radius)).round()

static func _crystal(canvas: CanvasItem, point: Vector2, radius: float, tint: Color) -> void:
	var center := point.round()
	var size := maxf(1.0, roundf(radius))
	var top := center + Vector2(0, -size)
	var left := center + Vector2(-size, 0)
	var right := center + Vector2(size, 0)
	var bottom := center + Vector2(0, size)
	canvas.draw_colored_polygon(PackedVector2Array([top, right, bottom, left]), Color(INK, tint.a * 0.90))
	canvas.draw_colored_polygon(PackedVector2Array([top, left, bottom]), tint)
	canvas.draw_colored_polygon(PackedVector2Array([top, right, bottom]), Color(tint.darkened(0.34), tint.a))
	canvas.draw_line(top, center, Color(CREAM, tint.a * 0.75), 1)

static func _draw_facet(canvas: CanvasItem, a: Vector2, b: Vector2, c: Vector2, tint: Color) -> void:
	if not is_zero_approx((b - a).cross(c - a)):
		canvas.draw_colored_polygon(PackedVector2Array([a, b, c]), tint)

static func _ink_line(canvas: CanvasItem, points: PackedVector2Array, tint: Color) -> void:
	for index in points.size():
		points[index] = points[index].round()
	canvas.draw_polyline(points, Color(INK, tint.a * 0.84), 3)
	canvas.draw_polyline(points, tint, 1)
