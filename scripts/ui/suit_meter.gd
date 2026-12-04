extends Control

const ATLAS := preload("res://assets/sprites/ui/suit_hud.png")
const CORE := Rect2(0, 0, 16, 17)
const SOCKET := Rect2(18, 0, 12, 9)
const CELL := Rect2(18, 10, 9, 7)
const BOLT := Rect2(32, 0, 9, 9)

var delayed := float(GameManager.MAX_HEALTH)
var charge := 1.0
var last_health := GameManager.MAX_HEALTH
var damage_hold := 0.0
var ready_glint := 0.0
var phase := 0.0
var airborne_lock := false

func update_meter(delta: float, energy: float, spent: bool) -> void:
	var hp := GameManager.health
	if hp < last_health:
		damage_hold = 0.22
	elif hp > last_health:
		delayed = hp
	last_health = hp
	damage_hold = maxf(0, damage_hold - delta)
	if damage_hold == 0:
		delayed = move_toward(delayed, hp, delta * 8)
	var next_charge := clampf(energy, 0, 1)
	if next_charge >= 1 and not spent and (charge < 1 or airborne_lock):
		ready_glint = 0.22
	charge = next_charge
	airborne_lock = spent
	ready_glint = maxf(0, ready_glint - delta)
	phase = fmod(phase + delta, 2.0)
	queue_redraw()

func stamp(at: Vector2, region: Rect2, tint := Color.WHITE) -> void:
	draw_texture_rect_region(ATLAS, Rect2(at, region.size), region, tint)

func _draw() -> void:
	var core_color := Color.WHITE
	if last_health <= 2:
		core_color = Color("ff846e").lerp(Color.WHITE, 0.35 + 0.35 * cos(phase * TAU))
	var tremor := 1 if damage_hold > 0.1 else 0
	stamp(Vector2(tremor, 1), CORE, core_color)
	for i in range(GameManager.MAX_HEALTH):
		var pos := Vector2(19 + 12 * i, 0)
		stamp(pos, SOCKET)
		if i < last_health:
			stamp(pos + Vector2(1, 1), CELL, core_color)
		elif delayed > i:
			draw_rect(Rect2(pos + Vector2(2, 2), Vector2(ceilf(8 * clampf(delayed-i,0,1)), 5)), Color("ffd391"))

	var accent := Color("8d789f") if airborne_lock else Color("c393ff")
	if ready_glint > 0:
		accent = Color("fff1b8")
	stamp(Vector2(18,10), BOLT, accent)
	for i in range(12):
		var x := 30 + i * 5
		draw_rect(Rect2(x,12,4,5), Color("342e50"))
		var fill := clampi(roundi(charge * 48) - 4*i,0,4)
		if fill > 0:
			draw_rect(Rect2(x,13,fill,3), accent)
			draw_rect(Rect2(x,12,fill,1), accent.lightened(0.35))
	if ready_glint > 0:
		var x := 30 + roundi((1 - ready_glint / 0.22) * 56)
		draw_rect(Rect2(x,11,2,7), Color("fff5da"))
