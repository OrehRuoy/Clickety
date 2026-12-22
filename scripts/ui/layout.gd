class_name Layout
extends Object

const MAX_COLUMN_WIDTH := 600.0


static func column_width(viewport_width: float) -> float:
	return minf(viewport_width, MAX_COLUMN_WIDTH)


static func fit_column(column: Control) -> void:
	if column == null or not is_instance_valid(column):
		return
	var parent := column.get_parent() as Control
	if parent == null:
		return
	var available := parent.size.x
	if parent is MarginContainer:
		available -= float(parent.get_theme_constant("margin_left") + parent.get_theme_constant("margin_right"))
	if available < 8.0:
		return
	var width := minf(available, MAX_COLUMN_WIDTH)
	column.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	if absf(column.custom_minimum_size.x - width) > 0.5:
		column.custom_minimum_size.x = width


static func build_header(column: VBoxContainer, back: Button, title: Label = null, trailing: Control = null) -> HBoxContainer:
	var header := HBoxContainer.new()
	header.name = "HeaderBar"
	header.add_theme_constant_override("separation", 8)
	header.custom_minimum_size = Vector2(0, 48)
	column.add_child(header)
	column.move_child(header, 0)
	var back_owner := back.owner
	if back.get_parent() != null:
		back.get_parent().remove_child(back)
	back.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	back.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	back.custom_minimum_size = Vector2(84, 44)
	header.add_child(back)
	if back_owner != null:
		back.owner = back_owner
	Palette.paint_back(back)
	if title != null:
		var title_owner := title.owner
		if title.get_parent() != null:
			title.get_parent().remove_child(title)
		title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		title.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		title.clip_text = true
		title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		title.add_theme_font_size_override("font_size", 22)
		header.add_child(title)
		if title_owner != null:
			title.owner = title_owner
		if trailing != null:
			header.add_child(trailing)
		else:
			var spacer := Control.new()
			spacer.custom_minimum_size = Vector2(72, 1)
			spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
			header.add_child(spacer)
	elif trailing != null:
		var fill := Control.new()
		fill.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
		header.add_child(fill)
		header.add_child(trailing)
	return header


static func pad_scroll_body(scroll: ScrollContainer, body: Control, right_pad: int = 8) -> void:
	if scroll == null or body == null:
		return
	if body.get_parent() != scroll:
		return
	if scroll.has_node("ScrollPad"):
		return
	var saved_owners := {}
	_collect_owners(body, saved_owners)
	var pad := MarginContainer.new()
	pad.name = "ScrollPad"
	pad.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pad.add_theme_constant_override("margin_left", 0)
	pad.add_theme_constant_override("margin_top", 2)
	pad.add_theme_constant_override("margin_right", right_pad)
	pad.add_theme_constant_override("margin_bottom", 12)
	scroll.remove_child(body)
	scroll.add_child(pad)
	pad.add_child(body)
	for node in saved_owners:
		if is_instance_valid(node):
			(node as Node).owner = saved_owners[node]


static func _collect_owners(node: Node, out: Dictionary) -> void:
	if node.owner != null:
		out[node] = node.owner
	for child in node.get_children():
		_collect_owners(child, out)
