extends Control
## Luz de selección independiente del foco y de la zona de clic del botón.
var button: Button
var phase := 0.0
var flash := 0.0

func _ready() -> void:
	button = get_parent() as Button
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	button.focus_entered.connect(_refresh)
	button.focus_exited.connect(_refresh)
	button.mouse_entered.connect(_refresh)
	button.mouse_exited.connect(_refresh)
	button.button_down.connect(_confirm)
	_refresh()

func _refresh() -> void:
	set_process(not button.disabled and (button.has_focus() or button.is_hovered() or flash > 0))
	queue_redraw()

func _confirm() -> void:
	flash = 0.13
	_refresh()

func _process(delta: float) -> void:
	phase = fmod(phase + delta * 4, TAU)
	flash = maxf(0, flash - delta)
	_refresh()

func _draw() -> void:
	if not is_processing() or not is_instance_valid(button):
		return
	var cy := floorf(size.y / 2)
	var cx := 5 + roundi(sin(phase))
	var light := Color("ffdc94") if flash < 0.07 else Color("ffffff")
	draw_rect(Rect2(cx-2, cy, 5, 1), light)
	draw_rect(Rect2(cx, cy-2, 1, 5), light)
	if flash > 0:
		draw_rect(Rect2(10, size.y-3, maxf(0,size.x-20), 1), Color(1,0.88,0.6,flash/0.13))
