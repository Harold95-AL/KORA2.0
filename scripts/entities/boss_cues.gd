extends Node2D
## Avisos de arena. Las coordenadas vienen del mismo ataque que aplica el daño.

const INK := Color("120f24")
const CORE := Color("fff3db")
const AMBER := Color("ffce78")
const WAVE := Color("79efe6")
const VIOLET := Color("c6a2ff")
const BREAK := Color("ff688c")

var boss: Node2D

func _draw() -> void:
	if boss.mode == "warning":
		var charge: float = 1.0 - clampf(boss.timer / boss.warning_duration, 0.0, 1.0)
		match boss.move_index:
			0, 2: _seal(boss.strike_bounds(), charge, boss.move_index == 2, boss.is_unblockable())
			1: _waves(charge)
			3: _fan(charge)
	elif boss.mode == "attack":
		var progress: float = 1.0 - clampf(boss.timer / boss.ATTACK_DURATION, 0.0, 1.0)
		match boss.move_index:
			0, 2: _rupture(boss.strike_bounds(), progress, BREAK if boss.is_unblockable() else (VIOLET if boss.move_index == 2 else AMBER))
			1:
				var elapsed: float = (0.20 if boss.echo_fired else boss.ATTACK_DURATION) - boss.timer
				_flare(boss.WAVE_ORIGIN, Vector2.RIGHT, elapsed / 0.17, WAVE)
				_flare(boss.WAVE_ORIGIN, Vector2.LEFT, elapsed / 0.17, WAVE)
			3: _flare(boss.FAN_ORIGIN, boss._fan_direction(), progress * 2.6, VIOLET)

func _seal(bounds: Rect2, charge: float, targeted: bool, unblockable: bool) -> void:
	var tint := BREAK if unblockable else (VIOLET if targeted else AMBER)
	var target_center := bounds.get_center()
	bounds = _above_arena_floor(bounds)
	var center := bounds.get_center().round()
	var strength := 0.60 + 0.40 * charge
	draw_rect(bounds, Color(tint, 0.045 + 0.047 * charge))
	# Marcos de 90° marcan los límites reales, con carriles interrumpidos entre ellos.
	for corner in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
		var point: Vector2 = (center + corner * bounds.size * 0.5).round()
		_stroke(PackedVector2Array([point - Vector2(corner.x * 23, 0), point,
			point - Vector2(0, corner.y * 16)]), Color(tint, strength), 2.0)
		var inset: Vector2 = point - corner * 6.0
		_shard(inset, 3.0, tint)
	for side in [-1.0, 1.0]:
		var edge := center + Vector2(bounds.size.x * side * 0.5, 0)
		for index in range(-2, 3):
			var offset := Vector2(0, index * bounds.size.y * 0.13)
			var length := 10.0 if index == 0 else 5.0
			_stroke(PackedVector2Array([edge + offset - Vector2(0, length), edge + offset + Vector2(0, length)]), Color(tint, strength), 2.0)
		var rail := center + Vector2(0, side * (bounds.size.y * 0.5 - 3.0))
		for index in range(-4, 5):
			var point := rail + Vector2(index * bounds.size.x * 0.085, 0)
			var hot := absf(index) <= charge * 4.0
			_stroke(PackedVector2Array([point - Vector2(6, 0), point + Vector2(6, 0)]), tint if hot else Color(tint, 0.35), 2.0)
	if targeted:
		_target_rune(target_center - Vector2(0, 22), charge, tint, unblockable)
	else:
		var radius := lerpf(26.0, 55.0, charge)
		for side in [-1.0, 1.0]:
			var anchor := target_center + Vector2(side * radius, -18)
			_arrow(anchor, Vector2(side, 0), tint, 7.0)

func _above_arena_floor(bounds: Rect2) -> Rect2:
	# El suelo de la arena pasa por los pies del jefe.
	bounds.end.y = minf(bounds.end.y, maxf(0.0, bounds.position.y + 24.0))
	return bounds

func _target_rune(center: Vector2, charge: float, tint: Color, broken: bool) -> void:
	var radius := roundf(lerpf(21.0, 13.0, charge))
	var rune := PackedVector2Array([center - Vector2(0, radius), center + Vector2(radius, 0),
		center + Vector2(0, radius), center - Vector2(radius, 0), center - Vector2(0, radius)])
	_stroke(rune, tint, 2.0)
	if broken:
		# Escudo partido: mismo símbolo que la banda junto a la barra de vida.
		_stroke(PackedVector2Array([center + Vector2(-6, -5), center + Vector2(-5, 2),
			center + Vector2(0, 6), center + Vector2(5, 2), center + Vector2(6, -5)]), CORE, 1.0)
		_stroke(PackedVector2Array([center + Vector2(3, -8), center + Vector2(-2, 0),
			center + Vector2(2, 0), center + Vector2(-3, 8)]), tint, 2.0)
	else:
		_shard(center, 5.0, tint)

func _waves(charge: float) -> void:
	var origin: Vector2 = boss.WAVE_ORIGIN
	_shard(origin, 4.0 + 4.0 * charge, WAVE)
	for side in [-1.0, 1.0]:
		var forward := Vector2(side, 0)
		for index in range(1, 7):
			var point := origin + forward * (14.0 + index * 19.0)
			var tint := WAVE.lerp(CORE, 0.75 * maxf(0.0, 1.0 - absf(charge * 6.0 - index) * 0.5))
			_stroke(PackedVector2Array([point - forward * 9 + Vector2(0, 6), point + forward * 7 + Vector2(0, 6)]), Color(tint, 0.70), 2.0)
			_arrow(point - Vector2(0, 3), forward, tint, 5.0)
			if boss.phase == 2:
				_arrow(point - Vector2(side * 6, 10), forward, Color(tint, 0.66), 4.0)

func _fan(charge: float) -> void:
	var origin: Vector2 = boss.FAN_ORIGIN
	var forward: Vector2 = boss._fan_direction()
	_shard(origin, 5.0 + 5.0 * charge, VIOLET)
	for lane in boss.FAN_ANGLES.size():
		var ray := forward.rotated(boss.FAN_ANGLES[lane])
		var length: float = boss.fan_cue_lengths[lane]
		for index in range(1, 8):
			var distance := 12.0 + index * 26.0
			if distance + 7.0 > length:
				break
			var mark := origin + ray * distance
			var tint := VIOLET.lerp(CORE, 0.65 * maxf(0.0, 1.0 - absf(charge * 7.0 - index) * 0.5))
			_stroke(PackedVector2Array([mark - ray * 7, mark + ray * 7]), Color(tint, 0.85), 2.0)
			if index in [3, 7]:
				_arrow(mark, ray, tint, 5.0)
		if length > 16.0:
			_shard(origin + ray * (length - 3.0), 2.0, VIOLET)

func _rupture(bounds: Rect2, progress: float, tint: Color) -> void:
	var fade := 1.0 - smoothstep(0.10, 0.82, progress)
	if fade <= 0.0:
		return
	bounds = _above_arena_floor(bounds)
	var center := bounds.get_center().round()
	draw_rect(bounds, Color(tint, fade * 0.12))
	for index in range(10):
		var radial := Vector2.from_angle(index * TAU / 10.0)
		var edge := radial / maxf(absf(radial.x), absf(radial.y)) * bounds.size * 0.5
		var point := center + edge * lerpf(0.34, 0.94, ease(progress, 0.45))
		_stroke(PackedVector2Array([point - radial * 13, point - radial * 4 + radial.orthogonal() * 4, point]), Color(tint, fade), 2.0)
		_shard(point, 3.0, Color(CORE, fade))

func _flare(origin: Vector2, forward: Vector2, progress: float, tint: Color) -> void:
	if progress >= 1.0:
		return
	for index in range(-2, 3):
		var point := origin + forward * lerpf(5.0, 34.0, progress) + forward.orthogonal() * index * (4.0 + progress * 4.0)
		_stroke(PackedVector2Array([point - forward * 7, point]), Color(tint, 1.0 - progress), 2.0)
		_shard(point, 2.0, Color(CORE, 1.0 - progress))

func _arrow(center: Vector2, direction: Vector2, tint: Color, length: float) -> void:
	var base := center - direction * length
	var side := direction.orthogonal() * length * 0.65
	_stroke(PackedVector2Array([base + side, center + direction * 2, base - side]), tint, 2.0)

func _shard(point: Vector2, radius: float, tint: Color) -> void:
	var center := point.round()
	var height := Vector2(0, roundf(radius + 1))
	var width := Vector2(roundf(radius), 0)
	draw_colored_polygon(PackedVector2Array([center - height, center + width, center + height, center - width]), tint)
	draw_line(center - height, center, Color(CORE, tint.a), 1.0)

func _stroke(points: PackedVector2Array, tint: Color, width: float) -> void:
	for index in points.size():
		points[index] = points[index].round()
	draw_polyline(points, Color(INK, tint.a * 0.94), width + 2.0)
	draw_polyline(points, tint, width)
