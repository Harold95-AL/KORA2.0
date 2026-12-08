extends RefCounted

const KEY_STYLE := preload("res://resources/ui/world_keycap.tres")

static func outline(label: Label) -> void:
	label.add_theme_color_override("font_outline_color", Color("080c1dee"))
	label.add_theme_constant_override("outline_size", 2)

static func label(text: String, font_size := 8, tint := Color("edf6ff")) -> Label:
	var glyph := Label.new()
	glyph.text = text
	glyph.mouse_filter = Control.MOUSE_FILTER_IGNORE
	glyph.add_theme_font_size_override("font_size", font_size)
	glyph.add_theme_color_override("font_color", tint)
	outline(glyph)
	return glyph

static func keycap(text: String) -> PanelContainer:
	var cap := PanelContainer.new()
	cap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cap.add_theme_stylebox_override("panel", KEY_STYLE)
	var glyph := label(text, 8, Color("b5fff3"))
	glyph.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	glyph.custom_minimum_size.x = 9.0
	cap.add_child(glyph)
	return cap
