extends Control

var _wordmark: Control


func _ready() -> void:
	var title := %Column.get_node_or_null("Title") as Label
	Layout.build_header(%Column, %Back, title)
	_wordmark = Mark.wordmark(200.0, 48.0)
	%Column.add_child(_wordmark)
	%Column.move_child(_wordmark, 1)
	%Back.pressed.connect(_on_back)
	%Background.color = Palette.current()["bg"]
	Palette.paint_scroll(%Scroll)
	Layout.pad_scroll_body(%Scroll, %List)
	AppSettings.changed.connect(_on_appearance)
	%Debug.visible = OS.is_debug_build() and not AppInfo.SCREENSHOT_MODE
	if OS.is_debug_build():
		%Pretend.button_pressed = Purchase.is_unlocked()
	%NewProject.pressed.connect(_on_new)
	%ArchivedToggle.pressed.connect(_on_archived_toggle)
	%Pretend.pressed.connect(_on_pretend)
	%Sample.pressed.connect(_on_sample)
	Purchase.unlocked_changed.connect(_on_unlocked_paint)
	TouchScroll.protect(%Scroll)
	get_viewport().size_changed.connect(_fit_column)
	call_deferred("_fit_column")
	_fill()


func _on_appearance(key: String) -> void:
	if key != "theme" and key != "text_size" and key != "locale":
		return
	%Background.color = Palette.current()["bg"]
	Mark.refresh_wordmark(_wordmark)
	Palette.paint_back(%Back)
	Palette.paint_scroll(%Scroll)
	AppTheme.repaint_tree(self)
	_fill()


func _fill() -> void:
	_clear(%List)
	_clear(%Archived)
	var active: Array = []
	var archived: Array = []
	for project in Store.projects():
		if typeof(project) != TYPE_DICTIONARY:
			continue
		if bool(project.get("archived", false)):
			archived.append(project)
		else:
			active.append(project)
	if active.is_empty():
		%List.add_child(Mark.brand(136.0, 136.0))
		var empty := Label.new()
		empty.text = tr("No active projects yet")
		empty.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		empty.add_theme_font_size_override("font_size", 18)
		empty.add_theme_color_override("font_color", Palette.current()["muted"])
		%List.add_child(empty)
	var current_id := str(Store.active_project().get("id", ""))
	for project in active:
		%List.add_child(_row(project, str(project.get("id", "")) == current_id))
	for project in archived:
		%Archived.add_child(_row(project, str(project.get("id", "")) == current_id))
	%ArchivedToggle.visible = not archived.is_empty()
	_paint_new()
	%ArchivedToggle.text = tr("Archived (%d)") % archived.size()


func _row(project: Dictionary, is_active: bool) -> HBoxContainer:
	var palette := Palette.current()
	var id := str(project.get("id", ""))
	var wrapper := HBoxContainer.new()
	wrapper.add_theme_constant_override("separation", 8)
	var button := Button.new()
	button.text = ""
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.focus_mode = Control.FOCUS_NONE
	button.action_mode = BaseButton.ACTION_MODE_BUTTON_RELEASE
	var style := AppTheme.card(palette, 14)
	if is_active:
		style.border_color = palette["accent"]
		style.set_border_width_all(2)
	var pressed := style.duplicate() as StyleBoxFlat
	var tint: Color = palette["accent"]
	tint.a = 0.14
	pressed.bg_color = tint
	pressed.border_color = palette["accent"]
	for state in ["normal", "hover", "focus"]:
		button.add_theme_stylebox_override(state, style)
	button.add_theme_stylebox_override("pressed", pressed)
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 12)
	var craft := "hook" if str(project.get("craft", "knit")) == "crochet" else "needles"
	var mark := Mark.icon(craft, palette["accent"], 36.0)
	var text := VBoxContainer.new()
	text.mouse_filter = Control.MOUSE_FILTER_IGNORE
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text.alignment = BoxContainer.ALIGNMENT_CENTER
	var name_label := Label.new()
	name_label.text = str(project.get("name", tr("Project")))
	name_label.add_theme_font_size_override("font_size", 20)
	name_label.add_theme_color_override("font_color", palette["ink"])
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_label.clip_text = true
	name_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	name_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var meta := Label.new()
	meta.text = _meta(project)
	meta.add_theme_font_size_override("font_size", 15)
	meta.add_theme_color_override("font_color", palette["muted"])
	meta.clip_text = true
	meta.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	meta.mouse_filter = Control.MOUSE_FILTER_IGNORE
	text.add_child(name_label)
	text.add_child(meta)
	var value := int(_main(project).get("value", 0))
	var target := int(project.get("target", 0))
	if target > 0:
		var bar := ProgressBar.new()
		bar.max_value = float(target)
		bar.value = float(mini(value, target))
		bar.show_percentage = false
		bar.custom_minimum_size = Vector2(0, 8)
		bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		Palette.paint_progress(bar, palette)
		text.add_child(bar)
	var right_col := VBoxContainer.new()
	right_col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	right_col.alignment = BoxContainer.ALIGNMENT_CENTER
	right_col.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	right_col.add_theme_constant_override("separation", 2)
	if is_active:
		var badge := Label.new()
		badge.text = tr("Active")
		badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		badge.add_theme_font_size_override("font_size", 12)
		badge.add_theme_color_override("font_color", palette["accent"])
		badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
		right_col.add_child(badge)
	var value_label := Label.new()
	value_label.text = "%d / %d" % [value, target] if target > 0 else str(value)
	value_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	value_label.add_theme_font_size_override("font_size", 19)
	value_label.add_theme_color_override("font_color", palette["ink"])
	value_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	right_col.add_child(value_label)
	row.add_child(mark)
	row.add_child(text)
	row.add_child(right_col)
	button.add_child(row)
	row.layout_mode = 1
	row.set_anchors_preset(Control.PRESET_FULL_RECT)
	row.offset_left = 12
	row.offset_top = 8
	row.offset_right = -12
	row.offset_bottom = -8
	button.custom_minimum_size.y = 88 if target > 0 else 72
	button.pressed.connect(_open_project.bind(id))
	wrapper.add_child(button)
	var edit_btn := Button.new()
	edit_btn.text = "⋯"
	edit_btn.custom_minimum_size = Vector2(56, 56)
	edit_btn.size_flags_vertical = Control.SIZE_EXPAND_FILL
	edit_btn.focus_mode = Control.FOCUS_NONE
	edit_btn.action_mode = BaseButton.ACTION_MODE_BUTTON_RELEASE
	edit_btn.accessibility_name = tr("Edit %s") % str(project.get("name", tr("Project")))
	edit_btn.add_theme_font_size_override("font_size", 22)
	AppTheme.paint_card(edit_btn, 10)
	edit_btn.pressed.connect(_edit_project.bind(id))
	wrapper.add_child(edit_btn)
	return wrapper


func _meta(project: Dictionary) -> String:
	var craft := tr("Crochet") if str(project.get("craft", "")) == "crochet" else tr("Knit")
	var updated := int(project.get("updated", 0))
	if updated <= 0:
		return craft
	return tr("%s · last worked %s") % [craft, HistoryFormat.weekday(updated)]


func _main(project: Dictionary) -> Dictionary:
	for counter in project.get("counters", []):
		if typeof(counter) == TYPE_DICTIONARY and str(counter.get("role", "")) == "main":
			return counter
	return {}


func _open_project(id: String) -> void:
	Store.set_active(id)
	get_tree().change_scene_to_file("res://scenes/counter.tscn")


func _edit_project(id: String) -> void:
	Store.creating_project = false
	Store.begin_edit(id, "projects")
	get_tree().change_scene_to_file("res://scenes/project_edit.tscn")


func _paint_new() -> void:
	var locked := Store.projects().size() >= 1 and not Purchase.is_unlocked()
	%NewProject.alignment = HORIZONTAL_ALIGNMENT_CENTER
	%NewProject.text = tr("Unlock") if locked else tr("+ New project")
	Mark.show_lock(%NewProject, locked)
	Palette.paint_action(%NewProject, not locked)


func _on_unlocked_paint(_is_on: bool) -> void:
	_paint_new()


func _fit_column() -> void:
	if is_inside_tree():
		Layout.fit_column(%Column)


func _on_back() -> void:
	get_tree().change_scene_to_file("res://scenes/counter.tscn")


func _on_new() -> void:
	if Store.projects().size() >= 1 and not Purchase.is_unlocked():
		Purchase.set_intent("new_project", "projects")
		get_tree().change_scene_to_file("res://scenes/unlock.tscn")
		return
	var project := Store.create_project(tr("Project"), "knit")
	Store.creating_project = true
	Store.begin_edit(str(project["id"]), "projects")
	get_tree().change_scene_to_file("res://scenes/project_edit.tscn")


func _on_archived_toggle() -> void:
	%Archived.visible = not %Archived.visible


func _on_pretend() -> void:
	if not OS.is_debug_build():
		return
	Purchase.set_pretend(%Pretend.button_pressed)
	%Pretend.set_pressed_no_signal(Purchase.is_unlocked())


func _on_sample() -> void:
	Store.load_sample()
	_fill()
	if OS.is_debug_build():
		%Pretend.button_pressed = Purchase.is_unlocked()


func _clear(box: Node) -> void:
	for child in box.get_children():
		box.remove_child(child)
		child.free()
