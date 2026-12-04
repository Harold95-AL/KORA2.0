extends Node2D

const STARS := [Vector2(374,59), Vector2(402,49), Vector2(417,21), Vector2(447,39), Vector2(472,32)]
var time := 0.0

func _process(delta: float) -> void:
	time += delta
	queue_redraw()

func _draw() -> void:
	for i in range(STARS.size()):
		var point: Vector2 = STARS[i]
		if i > 0:
			draw_line(STARS[i-1],point,Color("a2bac44c"),1)
		draw_rect(Rect2(point,Vector2(2,2)),Color("d0dff4"))
		var light := Color("ffe0a9")
		light.a = maxf(0,cos(time*1.2-i))
		draw_line(point-Vector2(3,0),point+Vector2(3,0),light)
		draw_line(point-Vector2(0,3),point+Vector2(0,3),light)
	draw_line(Vector2(36,119),Vector2(99,119),Color("80acb8"))
	draw_rect(Rect2(102,118,3,3),Color("f8ca8e"))
