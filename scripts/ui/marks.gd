class_name Mark
extends Control

@export var kind := "sun"
var locked := false


func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE


static func brand(width: float, height: float) -> TextureRect:
	var rect := TextureRect.new()
	rect.texture = load("res://assets/marks/brand.png")
	rect.custom_minimum_size = Vector2(width, height)
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rect.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	rect.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return rect


static func icon(kind: String, tint: Color, side: float) -> Control:
	var texture: Texture2D = load("res://assets/marks/%s.png" % kind) as Texture2D
	if texture == null:
		var drawn := Mark.new()
		drawn.kind = "hook" if kind == "hook" else "needles"
		drawn.custom_minimum_size = Vector2(side, side)
		drawn.mouse_filter = Control.MOUSE_FILTER_IGNORE
		return drawn
	var rect := TextureRect.new()
	rect.texture = texture
	rect.modulate = tint
	rect.custom_minimum_size = Vector2(side, side)
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rect.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	rect.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return rect


static func wordmark(_width: float, _height: float) -> Control:
	var row := HBoxContainer.new()
	row.name = "Wordmark"
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 6)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	row.accessibility_name = AppInfo.DISPLAY_NAME
	var label := Label.new()
	label.name = "WordLabel"
	label.text = AppInfo.DISPLAY_NAME
	var bold_font: Font = load("res://assets/fonts/AtkinsonHyperlegible-Bold.ttf")
	if bold_font != null:
		label.add_theme_font_override("font", bold_font)
	label.add_theme_font_size_override("font_size", 32)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(label)
	var dot := Panel.new()
	dot.name = "Dot"
	dot.custom_minimum_size = Vector2(9, 9)
	dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(dot)
	refresh_wordmark(row)
	return row


static func refresh_wordmark(node: Control) -> void:
	if node == null or not is_instance_valid(node):
		return
	var palette := Palette.current()
	var label := node.get_node_or_null("WordLabel") as Label
	if label != null:
		label.add_theme_color_override("font_color", palette["ink"])
	var dot := node.get_node_or_null("Dot") as Panel
	if dot != null:
		var box := StyleBoxFlat.new()
		box.bg_color = palette["accent"]
		box.set_corner_radius_all(5)
		dot.add_theme_stylebox_override("panel", box)


static func show_lock(button: Button, show: bool, is_locked: bool = true) -> void:
	var existing := button.get_node_or_null("LockMark") as Mark
	if not show:
		if existing != null:
			existing.queue_free()
		return
	var mark := existing
	if mark == null:
		mark = Mark.new()
		mark.name = "LockMark"
		mark.kind = "lock"
		mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
		mark.custom_minimum_size = Vector2(22, 22)
		mark.size = Vector2(22, 22)
		button.add_child(mark)
	mark.locked = is_locked
	mark.set_anchors_preset(Control.PRESET_CENTER_LEFT)
	mark.offset_left = 16.0
	mark.offset_top = -11.0
	mark.offset_right = 38.0
	mark.offset_bottom = 11.0
	mark.queue_redraw()


func _draw() -> void:
	if kind == "minus":
		_draw_minus()
		return
	if kind == "undo":
		_draw_undo()
		return
	var palette := Palette.current()
	var file := kind
	var tint: Color = palette["ink"]
	match kind:
		"sun":
			tint = palette["accent"]
		"lock":
			file = "lock" if locked else "unlock"
			tint = palette["accent"] if locked else palette["ink"]
		"undo":
			tint = Color.WHITE
		"menu", "needles", "hook":
			pass
		_:
			return
	var texture := _mark_texture(file)
	if texture == null:
		return
	draw_texture_rect(texture, Rect2(Vector2.ZERO, size), false, tint)


func _draw_minus() -> void:
	var side := minf(size.x, size.y)
	if side < 2.0:
		return
	var center := size * 0.5
	var radius := side * 0.38
	var stroke := maxf(1.6, side * 0.09)
	draw_arc(center, radius, 0.0, TAU, 48, Color.WHITE, stroke, true)
	var bar := radius * 0.72
	draw_line(center - Vector2(bar, 0.0), center + Vector2(bar, 0.0), Color.WHITE, stroke, true)


func _draw_undo() -> void:
	var side := minf(size.x, size.y)
	if side < 2.0:
		return
	var center := size * 0.5 + Vector2(side * 0.04, side * 0.04)
	var radius := side * 0.34
	var stroke := maxf(1.6, side * 0.095)
	# Clean curved CCW arc arrow opening on the upper-left
	draw_arc(center, radius, -PI * 0.85, PI * 0.65, 36, Color.WHITE, stroke, true)
	var tip := center + Vector2(cos(-PI * 0.85), sin(-PI * 0.85)) * radius
	var head := side * 0.22
	draw_line(tip, tip + Vector2(head * 0.12, -head * 0.95), Color.WHITE, stroke, true)
	draw_line(tip, tip + Vector2(head * 0.95, head * 0.15), Color.WHITE, stroke, true)


static var _cache := {}


static func _mark_texture(file: String) -> Texture2D:
	if _cache.has(file):
		return _cache[file]
	var texture: Texture2D = load("res://assets/marks/%s.png" % file)
	_cache[file] = texture
	return texture
