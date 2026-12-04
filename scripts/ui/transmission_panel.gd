extends Panel
## Panel de instrumentos dibujado sobre la cuadrícula de la interfaz.
enum Kind { MISSION, RADIO, BADGE }
var kind := Kind.BADGE
var completed := 0
var total := 0

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_theme_stylebox_override("panel", StyleBoxEmpty.new())

func _draw() -> void:
	var w := floorf(size.x)
	var h := floorf(size.y)
	var accent := Color("bc9cea") if kind == Kind.RADIO else Color("75dcd0")
	# Tres franjas escalonadas forman el bisel sin suavizado.
	draw_rect(Rect2(4,2,w-6,h), Color("050916b8"))
	draw_rect(Rect2(2,0,w-5,h), Color("35475f"))
	draw_rect(Rect2(0,2,w-1,h-5), Color("35475f"))
	draw_rect(Rect2(2,2,w-5,h-4), Color("10182bf5"))
	draw_rect(Rect2(4,1,w-10,1), Color("61718a"))
	draw_rect(Rect2(2,h-4,w-6,2), Color("1c263d"))
	draw_rect(Rect2(5,1,minf(26,w-12),1), accent)
	if kind == Kind.BADGE:
		return
	draw_rect(Rect2(3,3,13,11), Color("26364b"))
	if kind == Kind.MISSION:
		draw_line(Vector2(5,9),Vector2(10,4),accent)
		draw_line(Vector2(10,4),Vector2(14,8),accent)
		draw_line(Vector2(14,8),Vector2(9,13),accent)
		draw_line(Vector2(9,13),Vector2(5,9),accent)
		draw_rect(Rect2(9,7,2,3),Color("ffe4a3"))
		for i in range(total):
			draw_rect(Rect2(w-8-(total-i)*5,6,4,3), accent if i<completed else Color("47546c"))
	else:
		for i in range(5):
			var height: int = [3,6,9,5,3][i]
			draw_rect(Rect2(5+i*2,9-floorf(height/2.0),1,height),accent)
		draw_rect(Rect2(8,h-18,w-16,1), Color("354058"))
