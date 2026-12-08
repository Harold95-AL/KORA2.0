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

var _boss: Node
var _title: Label
var _status: Label
var _health := 0.0
var _trail := 0.0
var _hold := 0.0
var _accent := ORU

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

func _draw_fill(fraction: float, tint: Color) -> void:
	var width := roundf(FILL.size.x * fraction)
	if width > 0.0:
		var extent := Vector2(width, FILL.size.y)
		draw_texture_rect_region(ATLAS, Rect2(TRACK, extent), Rect2(FILL.position, extent), tint)
