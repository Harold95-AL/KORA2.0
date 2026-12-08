extends PanelContainer

const TextStyle := preload("res://scripts/ui/gameplay_text.gd")
const FRAME := preload("res://resources/ui/astral_thin_frame.tres")
const MAX_WIDTH := 512.0
const MAX_LINES := 4
const BODY_FONT_SIZE := 16
const BOTTOM_MARGIN := 12.0

var body: Label
var title: Label
var footer: Label
var page_number: Label
var _flow: ScrollContainer
var _sentence_breaks := RegEx.new()

func _ready() -> void:
	name = "CajaDeEcos"
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_theme_stylebox_override("panel", FRAME)
	_sentence_breaks.compile("(?<=[.!?…])\\s+(?=[A-ZÁÉÍÓÚÜÑ¿¡])")
	var stack := VBoxContainer.new()
	stack.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stack.add_theme_constant_override("separation", 4)
	add_child(stack)
	var header := HBoxContainer.new()
	header.mouse_filter = Control.MOUSE_FILTER_IGNORE
	header.add_theme_constant_override("separation", 6)
	stack.add_child(header)
	var icon := Control.new()
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icon.custom_minimum_size = Vector2(9, 10)
	icon.draw.connect(func():
		icon.draw_polyline(PackedVector2Array([Vector2(0, 5), Vector2(4, 1), Vector2(8, 5), Vector2(4, 9), Vector2(0, 5)]), Color("84dfd6"), 1)
		icon.draw_rect(Rect2(3, 4, 2, 2), Color("ddfff6")))
	header.add_child(icon)
	title = TextStyle.label("", 8, Color("97eadd"))
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	header.add_child(title)
	page_number = TextStyle.label("", 8, Color("c6b8eb"))
	header.add_child(page_number)
	_flow = ScrollContainer.new()
	_flow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_flow.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_flow.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	stack.add_child(_flow)
	body = TextStyle.label("", BODY_FONT_SIZE, Color("f2f4fc"))
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("line_spacing", 1)
	_flow.add_child(body)
	footer = TextStyle.label("", 8, Color("b4c8e0"))
	footer.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	stack.add_child(footer)
	get_viewport().size_changed.connect(_measure_page)
	resized.connect(_position_at_bottom)
	_measure_page()
	hide()

func paginate(paragraphs: Array) -> Array[String]:
	var pages: Array[String] = []
	for paragraph in paragraphs:
		var text := str(paragraph).strip_edges()
		if text.is_empty():
			continue
		if _lines(text) <= MAX_LINES:
			pages.append(text)
			continue
		var page := ""
		var cursor := 0
		for separator in _sentence_breaks.search_all(text):
			page = _append_sentence(pages, page, text.substr(cursor, separator.get_start() - cursor))
			cursor = separator.get_end()
		pages.append(_append_sentence(pages, page, text.substr(cursor)))
	return pages

func _append_sentence(pages: Array[String], page: String, sentence: String) -> String:
	if page.is_empty():
		return sentence
	var combined := page + " " + sentence
	if _lines(combined) <= MAX_LINES:
		return combined
	pages.append(page)
	return sentence

func set_page(caption: String, text: String, index: int, count: int, manual: bool) -> float:
	title.text = caption
	page_number.text = "%02d / %02d" % [index + 1, count]
	body.text = text
	_flow.scroll_vertical = 0
	_measure_page()
	var next := "SIGUIENTE" if index + 1 < count else "CERRAR"
	footer.text = "F / Y   " + next if manual else "F / Y   AVANZAR"
	return maxf(4.5, 1.6 + text.split(" ", false).size() * 0.27)

func scroll_or_advance() -> bool:
	var end := maxi(0, roundi(body.size.y - _flow.size.y))
	if _flow.scroll_vertical >= end - 1:
		return true
	_flow.scroll_vertical += floori(_flow.size.y * 0.75)
	return false

func _lines(text: String) -> int:
	var paragraph := TextParagraph.new()
	paragraph.width = _panel_width() - FRAME.get_minimum_size().x
	paragraph.break_flags = TextServer.BREAK_MANDATORY | TextServer.BREAK_WORD_BOUND | TextServer.BREAK_ADAPTIVE
	paragraph.add_string(text, body.get_theme_font("font"), BODY_FONT_SIZE)
	return paragraph.get_line_count()

func _panel_width() -> float:
	return minf(MAX_WIDTH, get_viewport_rect().size.x - 36.0)

func _measure_page() -> void:
	var lines := clampi(_lines(body.text), 1, MAX_LINES)
	var line_height := body.get_theme_font("font").get_height(BODY_FONT_SIZE)
	_flow.custom_minimum_size.y = ceilf(lines * line_height + (lines - 1))
	size.x = _panel_width()
	reset_size()
	size.x = _panel_width()
	_position_at_bottom()

func _position_at_bottom() -> void:
	var view := get_viewport_rect().size
	position = Vector2((view.x - size.x) * 0.5, view.y - size.y - BOTTOM_MARGIN).round()
