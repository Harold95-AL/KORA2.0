extends Control
@export var epilogue := false
@export var illustrations: Array[Texture2D] = []
@onready var illustration := get_node_or_null("Illustration") as TextureRect
var illustration_fade: Tween
var pages: Array = []
var index := 0
var elapsed: float = 0.0

func _ready() -> void:
	GameManager.campaign_active = false
	pages = NarrativeManager.content["EPILOGUE" if epilogue else "PROLOGUE"]["pages"]
	$Next.grab_focus()
	$Next.pressed.connect(_next)
	$Skip.pressed.connect(_finish)
	$Skip.text = "Ir a créditos" if epilogue else "Omitir prólogo"
	_show()
	preload("res://scripts/ui/display_layout.gd").apply(self)

func _process(delta: float) -> void:
	elapsed += delta
	queue_redraw()

func _show() -> void:
	if illustration and index < illustrations.size():
		illustration.texture = illustrations[index]
		if illustration_fade: illustration_fade.kill()
		illustration.modulate.a = 0.25
		illustration_fade = create_tween()
		illustration_fade.tween_property(illustration, "modulate:a", 1.0, 0.23)
	$Text.modulate.a = 0
	create_tween().tween_property($Text,"modulate:a",1.0,0.16)
	$Heading.text = pages[index]["title"]
	$Text.text = pages[index]["text"]
	var credits := epilogue and index == pages.size() - 1
	$Next.text = "Volver al menú" if credits else "Continuar · F / Enter"
	$Skip.visible = not credits
	if credits:
		$Next.grab_focus()
	$Counter.text = "%d / %d" % [index + 1, pages.size()]
	if epilogue and index >= 3:
		NarrativeManager.flags["STORY_20"] = true
		GameManager.save_progress()

func _next() -> void:
	if index + 1 >= pages.size():
		if epilogue:
			GameManager.menu()
		else:
			_finish()
	else:
		index += 1
		_show()

func _finish() -> void:
	if epilogue:
		index = pages.size() - 1
		NarrativeManager.flags["STORY_20"] = true
		_show()
	else:
		NarrativeManager.flags["STORY_01"] = true
		GameManager.goto_section(0)

func _unhandled_input(event: InputEvent) -> void:
	if GameUI.overlay.visible: return
	if event.is_action_pressed("interact") or event.is_action_pressed("ui_accept"):
		_next()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("pause"):
		_finish()

func _draw() -> void:
	if illustration:
		draw_rect(Rect2(0, 0, 640, 360), Color("080f1c"))
		return
	draw_set_transform(Vector2.ZERO)
	draw_rect(Rect2(0, 0, 640, 360), Color("080f1c"))
	for star in range(60):
		var pos := Vector2(fmod(star * 137.0, 640.0), fmod(star * 71.0, 170.0))
		draw_circle(pos, 1, Color("45647e"))
	var t := fmod(elapsed, 4.0)
	var illuminated := t < 0.18 or (t > 0.7 and t < 1.3) or (t > 1.9 and t < 2.08)
	var color := Color("8de9d9") if illuminated else Color("233f56")
	for pulse in range(3):
		draw_rect(Rect2(256 + pulse * 48, 103, 30 if pulse == 1 else 10, 8), color)
	draw_arc(Vector2(320, 108), 65, 0, TAU, 64, Color("274e63"), 2)
