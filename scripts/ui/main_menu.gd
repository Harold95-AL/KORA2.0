extends Control

@onready var sound: AudioStreamPlayer = $FocusSound
var elapsed := 0.0
var selected: Button

func _ready() -> void:
	GameManager.connect_cloud_progress()
	GameManager.campaign_active = false
	GameUI.clear_dialogues()
	$Continue.disabled = GameManager.section_index < 0
	$Sections.disabled = GameManager.has_cloud_account()
	$NewGame.pressed.connect(GameUI.confirm_new_game)
	$Continue.pressed.connect(GameManager.continue_game)
	$Sections.pressed.connect(GameUI.show_selector)
	$Laboratory.pressed.connect(func(): GameManager.change_scene("res://scenes/lab/reference_lab.tscn"))
	$Options.pressed.connect(GameUI.show_options)
	$Exit.pressed.connect(_exit_game)
	preload("res://scripts/ui/display_layout.gd").apply(self)
	for node in get_children():
		if node is Button:
			node.focus_entered.connect(_select.bind(node))
			node.mouse_entered.connect(_hover.bind(node))
	$NewGame.grab_focus()
	modulate.a = 0
	create_tween().tween_property(self, "modulate:a", 1.0, 0.32)

func _exit_game() -> void:
	if OS.has_feature("web"):
		# Los navegadores solo permiten cerrar pestañas que abrió un script.
		# Inténtalo y deja una indicación clara si el navegador lo bloquea.
		JavaScriptBridge.eval("window.close();")
		GameUI.show_web_exit_notice()
	else:
		get_tree().quit()

func _hover(button: Button) -> void:
	if not button.disabled and not GameUI.overlay.visible:
		button.grab_focus()

func _select(button: Button) -> void:
	if selected and selected != button:
		sound.play()
	selected = button

func _process(delta: float) -> void:
	elapsed += delta
	$Landscape.position.x = 320 + roundf(sin(elapsed * 0.13) * 7)
