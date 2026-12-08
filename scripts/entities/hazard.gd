extends Area2D
const CrystalCues = preload("res://scripts/entities/crystal_cues.gd")
@export var spike_sheet: Texture2D
@export var width: float = 56.0
@export var cycle: bool = true
@export var phase_offset: float = 0.0
@export var disabled_by: String = ""
@export var rest_time := 0.65
@export var warning_time := 0.45
@export var active_time := 1.8
@export var damage := 2
var time: float = 0.0
var phase: int = 0
var phase_elapsed := 0.0

func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var shape := RectangleShape2D.new()
	shape.size = Vector2(width, 23)
	$CollisionShape2D.shape = shape
	$CollisionShape2D.position = Vector2(width * 0.5, -11.5)

func _physics_process(delta: float) -> void:
	time += delta
	var warning_end := rest_time + warning_time
	var t := fmod(time + phase_offset, warning_end + active_time)
	phase = 0 if t < rest_time else (1 if t < warning_end else 2)
	var phase_start := warning_end if phase == 2 else (rest_time if phase == 1 else 0.0)
	phase_elapsed = t - phase_start
	if not cycle:
		phase = 2
	if not disabled_by.is_empty() and GameManager.has_key(disabled_by):
		phase = 0
	if phase == 2:
		for body in get_overlapping_bodies():
			if body is KoraPlayer:
				body.take_damage(damage, global_position + Vector2(width * 0.5, 0), false)
	queue_redraw()

func _draw() -> void:
	if spike_sheet:
		# La silueta ocupa las filas 56 a 203 de la hoja original.
		var visible_height: int = [4, 11, 23][phase]
		var source_height := roundi(148.0 * visible_height / 23.0)
		var source := Rect2(0, 56, 256, source_height)
		var tint: Color = [Color("72718e"), Color("ffd9a7"), Color.WHITE][phase]
		var count := maxi(1, roundi(width / 40.0))
		for index in count:
			var left := roundf(index * width / count)
			var right := roundf((index + 1) * width / count)
			draw_texture_rect_region(spike_sheet, Rect2(left, -visible_height, right - left, visible_height), source, tint)
	else:
		var color: Color = [Color("3c3c5a"), Color("a76c60"), CrystalCues.WINE][phase]
		draw_rect(Rect2(0, -3, width, 3), Color("2b1834"))
		for x in range(0, ceili(width), 14):
			var right := minf(x + 14, width)
			var peak := Vector2(roundf((x + right) * 0.5), -22 if phase == 2 else -9)
			draw_colored_polygon(PackedVector2Array([Vector2(x, -3), peak, Vector2(right, -3)]), color)
			draw_line(peak, Vector2(right, -3), CrystalCues.CORAL if phase == 2 else color.lightened(0.18), 1)
	if phase == 1:
		CrystalCues.trap_warning(self, width, clampf(phase_elapsed / maxf(warning_time, 0.01), 0.0, 1.0))
	elif phase == 2 and cycle and phase_elapsed < 0.18:
		CrystalCues.trap_strike(self, width, clampf(phase_elapsed / 0.18, 0.0, 1.0))

