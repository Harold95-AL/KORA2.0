extends Control

const TextStyle := preload("res://scripts/ui/gameplay_text.gd")
const ATLAS := preload("res://assets/ui/boss_health.png")
const FRAME := Rect2(0, 0, 238, 16)
const FILL := Rect2(0, 18, 204, 6)
const CRYSTAL := Rect2(0, 27, 14, 15)
const TRACK := Vector2(17, 25)
const ORU := Color("73ddcb")
const SAREN := Color("b28bff")
const FRACTURE := Color("fa86ca")
const DAMAGE := Color("ffd895")
const CUES := preload("res://scripts/entities/boss_cues.gd")

var _boss: Node
var _title: Label
var _status: Label
var _health := 0.0
var _trail := 0.0
var _hold := 0.0
var _accent := ORU
var _warning := false
var _unblockable := false
var _charge := 0.0
var _cue_tint := Color.WHITE

func _ready() -> void:
	name = "VidaDelJefe"
	size = Vector2(FRAME.size.x, 47)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_title = TextStyle.label("", 16, Color("f4f0ff"))
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title.size.x = size.x
	add_child(_title)
	_status = TextStyle.label("")
	_status.position.y = 37
	_status.size.x = size.x
	_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(_status)
	modulate.a = 0.0
	hide()

func update_boss(boss: Node, delta: float) -> void:
	var present := is_instance_valid(boss)
	modulate.a = move_toward(modulate.a, 1.0 if present else 0.0, delta * 7.0)
	visible = modulate.a > 0.0
	if not visible:
		_boss = null
		return
	var width := get_viewport_rect().size.x
	position = Vector2(roundf((width - size.x) * 0.5), 4)
	if not present:
		if is_instance_valid(_boss) and _boss.health <= 0:
			_health = 0.0
		queue_redraw()
		return
	var next_health := clampf(float(boss.health) / maxf(1.0, boss.max_health), 0.0, 1.0)
	if boss != _boss:
		_boss = boss
		_title.text = boss.display_name
		_trail = next_health
		_hold = 0.0
	elif next_health < _health:
		_hold = 0.22
	_health = next_health
	_hold = maxf(0.0, _hold - delta)
	if _hold == 0.0:
		_trail = maxf(_health, move_toward(_trail, _health, delta * 0.75))
	_accent = (FRACTURE if boss.phase == 2 else SAREN) if boss.saren else ORU
	_warning = boss.mode == "warning"
	_unblockable = _warning and boss.is_unblockable()
	if _warning:
		_charge = 1.0 - clampf(boss.timer / boss.warning_duration, 0.0, 1.0)
		_cue_tint = CUES.BREAK if _unblockable else [CUES.AMBER, CUES.WAVE, CUES.VIOLET, CUES.VIOLET][boss.move_index]
		_status.text = boss.state_label()
		_status.add_theme_color_override("font_color", _cue_tint.lightened(0.26))
	else:
		_status.text = "FASE %d · %s" % [boss.phase, boss.state_label()]
		_status.add_theme_color_override("font_color", _accent.lightened(0.45))
	queue_redraw()

func _draw() -> void:
	draw_texture_rect_region(ATLAS, Rect2(Vector2(0, 20), FRAME.size), FRAME)
	_draw_fill(_trail, DAMAGE)
	_draw_fill(_health, _accent)
	draw_texture_rect_region(ATLAS, Rect2(Vector2(3, 20), CRYSTAL.size), CRYSTAL, _accent)
	draw_texture_rect_region(ATLAS, Rect2(Vector2(221, 20), CRYSTAL.size), CRYSTAL, _accent)
	var midpoint := TRACK.x + FILL.size.x * 0.5
	draw_rect(Rect2(midpoint, 23, 1, 2), Color(_accent, 0.8))
	draw_rect(Rect2(midpoint, 31, 1, 2), Color(_accent, 0.8))
	if _warning:
		_draw_warning()

func _draw_warning() -> void:
	var left := 25.0 if _unblockable else 37.0
	var right := size.x - left
	var rim := _cue_tint.lerp(CUES.CORE, smoothstep(0.55, 1.0, _charge) * 0.64)
	var panel := PackedVector2Array([Vector2(left, 36), Vector2(right, 36), Vector2(right + 5, 42),
		Vector2(right, 51), Vector2(left, 51), Vector2(left - 5, 42), Vector2(left, 36)])
	draw_colored_polygon(panel.slice(0, 6), Color("171125f5"))
	draw_polyline(panel, Color(rim, 0.84), 1.0)
	var width := (right - left - 6.0) / 12.0
	for index in range(12):
		var fill := clampf(_charge * 12.0 - index, 0.0, 1.0)
		draw_rect(Rect2(roundf(left + 3 + width * index), 48, floorf(width) - 1, 2), Color(rim, 0.20 + fill * 0.80))
	if _unblockable:
		for x in [left + 3.0, right - 3.0]:
			draw_polyline(PackedVector2Array([Vector2(x - 3, 39), Vector2(x - 2, 43), Vector2(x, 45),
				Vector2(x + 2, 43), Vector2(x + 3, 39)]), CUES.CORE, 1.0)
			draw_line(Vector2(x + 2, 38), Vector2(x - 2, 45), rim, 1.0)

func _draw_fill(fraction: float, tint: Color) -> void:
	var width := roundf(FILL.size.x * fraction)
	if width > 0.0:
		var extent := Vector2(width, FILL.size.y)
		draw_texture_rect_region(ATLAS, Rect2(TRACK, extent), Rect2(FILL.position, extent), tint)
