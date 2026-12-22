extends Control

const THEME_CHOICES := [
	["system", "System"],
	["warm", "Warm"],
	["night", "Night"],
	["contrast", "High contrast"],
]
const SIZE_CHOICES := [
	["small", "Small"],
	["default", "Default"],
	["large", "Large"],
	["huge", "Huge"],
]

var _loading := false
var _keep: CheckButton
var _haptics: CheckButton
var _sound: CheckButton
var _hands: CheckButton
var _motion: CheckButton
var _daily: CheckButton
var _time: Label
var _time_row: HBoxContainer
var _reminder: Label
var _unlock: Button
var _status: Label
var _saved: Label
var _review_note: Label
var _sections: Array[Label] = []
var _rows: Array[Button] = []
var _theme_buttons := {}
var _size_buttons := {}
var _checks: Array[CheckButton] = []
var _card_titles: Array[Label] = []
var _card_lines: Array[Label] = []


func _ready() -> void:
	var title := %Column.get_node_or_null("Title") as Label
	Layout.build_header(%Column, %Back, title)
	Layout.pad_scroll_body(%Scroll, %Body)
	%Back.pressed.connect(_on_back)
	_build()
	AppSettings.changed.connect(_on_changed)
	Purchase.unlocked_changed.connect(_on_unlocked)
	Purchase.purchase_error.connect(_on_purchase_error)
	NotifyService.reminder_message.connect(_on_reminder_message)
	get_viewport().size_changed.connect(_fit_column)
	TouchScroll.protect(%Scroll)
	call_deferred("_fit_column")
	_sync()
	_paint()


func _build() -> void:
	var body: VBoxContainer = %Body
	_section(body, tr("Counting"))
	_keep = _check(body, tr("Keep screen awake"), _on_keep)
	_haptics = _check(body, tr("Haptics"), _on_haptics)
	_sound = _check(body, tr("Tap sound"), _on_sound)
	_hands = _check(body, tr("Swap −1 / Undo"), _on_hands)
	_section(body, tr("Look"))
	_sections.append(_label(body, tr("Theme")))
	var theme_grid := GridContainer.new()
	theme_grid.columns = 2
	theme_grid.add_theme_constant_override("h_separation", 8)
	theme_grid.add_theme_constant_override("v_separation", 8)
	body.add_child(theme_grid)
	for item in THEME_CHOICES:
		var theme_id := str(item[0])
		var btn := _choice(theme_grid, tr(str(item[1])), _on_theme.bind(theme_id))
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.alignment = HORIZONTAL_ALIGNMENT_CENTER
		_theme_buttons[theme_id] = btn
	_sections.append(_label(body, tr("Text size")))
	var size_grid := GridContainer.new()
	size_grid.columns = 2
	size_grid.add_theme_constant_override("h_separation", 8)
	size_grid.add_theme_constant_override("v_separation", 8)
	body.add_child(size_grid)
	for item in SIZE_CHOICES:
		var size_id := str(item[0])
		var btn := _choice(size_grid, tr(str(item[1])), _on_size.bind(size_id))
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.alignment = HORIZONTAL_ALIGNMENT_CENTER
		_size_buttons[size_id] = btn
	_motion = _check(body, tr("Reduce motion"), _on_motion)
	_section(body, tr("Reminders"))
	_daily = _check(body, tr("Daily reminder"), _on_daily)
	_time_row = HBoxContainer.new()
	_time_row.add_theme_constant_override("separation", 6)
	body.add_child(_time_row)
	var hour_down := _choice(_time_row, "−1h", _step_hour.bind(-1))
	hour_down.custom_minimum_size = Vector2(56, 52)
	hour_down.alignment = HORIZONTAL_ALIGNMENT_CENTER
	var min_down := _choice(_time_row, "−5m", _step_minute.bind(-1))
	min_down.custom_minimum_size = Vector2(60, 52)
	min_down.alignment = HORIZONTAL_ALIGNMENT_CENTER
	_time = _label(_time_row, _clock_text())
	_time.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_time.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_time.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var min_up := _choice(_time_row, "+5m", _step_minute.bind(1))
	min_up.custom_minimum_size = Vector2(60, 52)
	min_up.alignment = HORIZONTAL_ALIGNMENT_CENTER
	var hour_up := _choice(_time_row, "+1h", _step_hour.bind(1))
	hour_up.custom_minimum_size = Vector2(56, 52)
	hour_up.alignment = HORIZONTAL_ALIGNMENT_CENTER
	_reminder = _label(body, "")
	_reminder.visible = false
	if OS.is_debug_build() and not AppInfo.SCREENSHOT_MODE:
		_choice(body, tr("Test notification in 1 minute"), _on_test_reminder)
		_choice(body, tr("Preview enjoying question"), _on_preview_enjoying)
	_section(body, tr("Your data"))
	_choice(body, tr("Save a backup file"), _on_save_backup)
	_choice(body, tr("Restore from a backup file"), _on_open_restore)
	_saved = _label(body, "")
	_saved.visible = false
	_section(body, tr("Purchase"))
	_unlock = _choice(body, tr("Unlock"), _on_unlock_row)
	_choice(body, tr("Restore purchases"), _on_restore)
	_status = _label(body, "")
	_status.visible = false
	_section(body, tr("About"))
	_choice(body, tr("Leave a review"), _on_leave_review)
	_review_note = _label(body, "")
	_review_note.visible = false
	var developer := _choice(body, tr("More from the developer"), _on_developer)
	developer.set_meta("store_url", AppInfo.DEVELOPER_URL)
	_app_card(body, AppInfo.SEWLENS_NAME, tr(AppInfo.SEWLENS_LINE), "res://assets/icon/sewlens.jpg", _on_sewlens)
	_choice(body, tr("About"), _on_about)


func _section(parent: VBoxContainer, text: String) -> void:
	if parent.get_child_count() > 0:
		var gap := Control.new()
		gap.custom_minimum_size = Vector2(0, 8)
		gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
		parent.add_child(gap)
	var label := _label(parent, text)
	_sections.append(label)


func _label(parent: Container, text: String) -> Label:
	var label := Label.new()
	label.text = text
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	parent.add_child(label)
	return label


func _check(parent: VBoxContainer, text: String, handler: Callable) -> CheckButton:
	var button := CheckButton.new()
	button.text = text
	button.custom_minimum_size = Vector2(0, 56)
	button.focus_mode = Control.FOCUS_NONE
	button.action_mode = BaseButton.ACTION_MODE_BUTTON_RELEASE
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	button.pressed.connect(handler)
	parent.add_child(button)
	_checks.append(button)
	return button


func _choice(parent: Container, text: String, handler: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size = Vector2(0, 56)
	button.focus_mode = Control.FOCUS_NONE
	button.action_mode = BaseButton.ACTION_MODE_BUTTON_RELEASE
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	button.pressed.connect(handler)
	parent.add_child(button)
	_rows.append(button)
	return button


func _sync() -> void:
	_loading = true
	_keep.set_pressed_no_signal(AppSettings.flag("keep_awake"))
	_haptics.set_pressed_no_signal(AppSettings.flag("haptics"))
	_sound.set_pressed_no_signal(AppSettings.flag("sound"))
	_hands.set_pressed_no_signal(AppSettings.flag("swap_hands"))
	_motion.set_pressed_no_signal(AppSettings.flag("reduce_motion"))
	if _daily != null:
		_daily.set_pressed_no_signal(AppSettings.flag("daily"))
		var reminder_locked := not Purchase.is_unlocked()
		_daily.text = tr("Daily reminder")
		Mark.show_lock(_daily, reminder_locked)
	_loading = false
	var owned := Purchase.is_unlocked()
	_unlock.text = tr("Unlocked") if owned else tr("Unlock")
	Mark.show_lock(_unlock, true, not owned)


func _paint() -> void:
	var palette := Palette.current()
	%Background.color = palette["bg"]
	Palette.paint_back(%Back)
	Palette.paint_scroll(%Scroll)
	for label in _sections:
		label.add_theme_color_override("font_color", palette["muted"])
	if _status != null:
		_status.add_theme_color_override("font_color", palette["muted"])
	if _saved != null:
		_saved.add_theme_color_override("font_color", palette["muted"])
	if _review_note != null:
		_review_note.add_theme_color_override("font_color", palette["muted"])
	if _time != null:
		_time.text = _clock_text()
		_time.add_theme_color_override("font_color", palette["ink"])
	if _time_row != null:
		var active_daily := AppSettings.flag("daily") and Purchase.is_unlocked()
		_time_row.visible = active_daily
	if _reminder != null:
		_reminder.text = NotifyService.message()
		_reminder.visible = _reminder.text != ""
		_reminder.add_theme_color_override("font_color", palette["accent"])
	var title := %Column.get_node_or_null("HeaderBar/Title") as Label
	if title != null:
		title.add_theme_color_override("font_color", palette["ink"])
	AppTheme.repaint_tree(self)
	for button in _rows:
		_mark(button, false, palette)
	for key in _theme_buttons:
		_mark(_theme_buttons[key], str(key) == AppSettings.choice("theme"), palette)
	for key in _size_buttons:
		_mark(_size_buttons[key], str(key) == AppSettings.choice("text_size"), palette)
	for button in _checks:
		_paint_check(button, palette)
	for label in _card_titles:
		label.add_theme_color_override("font_color", palette["ink"])
	for label in _card_lines:
		label.add_theme_color_override("font_color", palette["muted"])


func _mark(button: Button, selected: bool, palette: Dictionary) -> void:
	var box := AppTheme.card(palette, 12)
	box.content_margin_left = 46 if button.get_node_or_null("LockMark") != null else 12
	box.content_margin_right = 12
	if selected:
		box.border_color = palette["accent"]
		box.set_border_width_all(2)
	for state in ["normal", "hover", "pressed", "focus", "disabled"]:
		button.add_theme_stylebox_override(state, box)
	button.add_theme_color_override("font_color", palette["ink"])
	button.add_theme_color_override("font_hover_color", palette["ink"])
	button.add_theme_color_override("font_pressed_color", palette["ink"])
	button.add_theme_color_override("font_disabled_color", palette["muted"])


func _paint_check(button: CheckButton, palette: Dictionary) -> void:
	var box := AppTheme.card(palette, 12)
	var has_lock := button.get_node_or_null("LockMark") != null
	box.content_margin_left = 46 if has_lock else 16
	box.content_margin_right = 76
	box.content_margin_top = 8
	box.content_margin_bottom = 8
	for state in ["normal", "hover", "pressed", "hover_pressed", "focus", "disabled"]:
		button.add_theme_stylebox_override(state, box)
	var ink: Color = palette["ink"]
	button.add_theme_color_override("font_color", ink)
	button.add_theme_color_override("font_hover_color", ink)
	button.add_theme_color_override("font_pressed_color", ink)
	button.add_theme_color_override("font_hover_pressed_color", ink)
	button.add_theme_color_override("font_disabled_color", palette["muted"])


func _on_changed(key: String) -> void:
	if key == "locale":
		_rebuild_body()
	_sync()
	_paint()


func _rebuild_body() -> void:
	var body: VBoxContainer = %Body
	for child in body.get_children():
		body.remove_child(child)
		child.free()
	_sections.clear()
	_rows.clear()
	_theme_buttons.clear()
	_size_buttons.clear()
	_checks.clear()
	_card_titles.clear()
	_card_lines.clear()
	_build()


func _on_unlocked(_is_on: bool) -> void:
	_sync()
	_paint()


func _on_purchase_error(message: String) -> void:
	_status.text = message
	_status.visible = message != ""


func _on_keep() -> void:
	if _loading:
		return
	AppSettings.set_flag("keep_awake", _keep.button_pressed)


func _on_haptics() -> void:
	if _loading:
		return
	AppSettings.set_flag("haptics", _haptics.button_pressed)


func _on_sound() -> void:
	if _loading:
		return
	AppSettings.set_flag("sound", _sound.button_pressed)


func _on_hands() -> void:
	if _loading:
		return
	AppSettings.set_flag("swap_hands", _hands.button_pressed)


func _on_motion() -> void:
	if _loading:
		return
	AppSettings.set_flag("reduce_motion", _motion.button_pressed)


func _on_daily() -> void:
	if _loading:
		return
	if _daily.button_pressed and not Purchase.is_unlocked():
		_daily.set_pressed_no_signal(false)
		Purchase.set_intent("", "settings")
		get_tree().change_scene_to_file("res://scenes/unlock.tscn")
		return
	NotifyService.set_daily(_daily.button_pressed)
	_daily.set_pressed_no_signal(AppSettings.flag("daily"))
	_paint()


func _step_hour(delta: int) -> void:
	AppSettings.set_number("daily_hour", AppSettings.number("daily_hour") + delta)
	_after_time_change()


func _step_minute(delta: int) -> void:
	AppSettings.set_number("daily_minute", AppSettings.number("daily_minute") + delta * 5)
	_after_time_change()


func _after_time_change() -> void:
	if AppSettings.flag("daily"):
		NotifyService.reschedule()
	_paint()


func _clock_text() -> String:
	var hour := AppSettings.number("daily_hour")
	var minute := AppSettings.number("daily_minute")
	if LocaleUtil.uses_24h():
		return "%02d:%02d" % [hour, minute]
	var suffix := tr("AM") if hour < 12 else tr("PM")
	var shown := hour % 12
	if shown == 0:
		shown = 12
	return "%d:%02d %s" % [shown, minute, suffix]


func _on_reminder_message(_text: String) -> void:
	_sync()
	_paint()


func _on_test_reminder() -> void:
	NotifyService.test_soon()


func _app_card(parent: VBoxContainer, title: String, line: String, icon_path: String, handler: Callable) -> void:
	var button := Button.new()
	button.text = ""
	button.custom_minimum_size = Vector2(0, 92)
	button.focus_mode = Control.FOCUS_NONE
	button.action_mode = BaseButton.ACTION_MODE_BUTTON_RELEASE
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.set_meta("store_url", AppInfo.SEWLENS_URL)
	button.pressed.connect(handler)
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	row.offset_left = 12
	row.offset_top = 10
	row.offset_right = -12
	row.offset_bottom = -10
	row.add_theme_constant_override("separation", 12)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	button.add_child(row)
	var icon := TextureRect.new()
	icon.texture = load(icon_path)
	icon.custom_minimum_size = Vector2(52, 52)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(icon)
	var text := VBoxContainer.new()
	text.mouse_filter = Control.MOUSE_FILTER_IGNORE
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_child(text)
	var name := Label.new()
	name.text = title
	name.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	name.mouse_filter = Control.MOUSE_FILTER_IGNORE
	text.add_child(name)
	_card_titles.append(name)
	var subtitle := Label.new()
	subtitle.text = line
	subtitle.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	subtitle.add_theme_font_size_override("font_size", 15)
	subtitle.mouse_filter = Control.MOUSE_FILTER_IGNORE
	text.add_child(subtitle)
	_card_lines.append(subtitle)
	parent.add_child(button)
	_rows.append(button)


func _on_developer() -> void:
	if AppInfo.DEVELOPER_URL == "":
		return
	if OS.is_debug_build():
		print("Clickety settings: open %s" % AppInfo.DEVELOPER_URL)
	OS.shell_open(AppInfo.DEVELOPER_URL)


func _on_sewlens() -> void:
	if AppInfo.SEWLENS_URL == "":
		return
	if OS.is_debug_build():
		print("Clickety settings: open %s" % AppInfo.SEWLENS_URL)
	OS.shell_open(AppInfo.SEWLENS_URL)


func _on_leave_review() -> void:
	if AppInfo.WRITE_REVIEW_URL == "":
		return
	if OS.is_debug_build():
		print("Clickety settings: open %s" % AppInfo.WRITE_REVIEW_URL)
	var opened := OS.shell_open(AppInfo.WRITE_REVIEW_URL)
	if _review_note == null:
		return
	if opened != OK:
		_review_note.text = tr("Couldn't open the App Store review page.")
		_review_note.visible = true
	else:
		_review_note.visible = false


func _on_preview_enjoying() -> void:
	var prompt: Object = (load("res://scripts/ui/enjoying.gd") as GDScript).new()
	prompt.set("preview", true)
	add_child(prompt)


func _on_theme(theme_name: String) -> void:
	AppSettings.set_choice("theme", theme_name)


func _on_size(size_name: String) -> void:
	AppSettings.set_choice("text_size", size_name)


func _on_unlock_row() -> void:
	if Purchase.is_unlocked():
		return
	Purchase.set_intent("", "settings")
	get_tree().change_scene_to_file("res://scenes/unlock.tscn")


func _on_restore() -> void:
	Purchase.restore()


func _on_save_backup() -> void:
	var path := Backup.write_export("user://", Store.snapshot(), AppSettings.snapshot())
	var device := "iPad" if OS.get_model_name().contains("iPad") else "iPhone"
	_saved.text = tr("Saved. Find it in Files → On My %s → %s → Exports.") % [device, AppInfo.DISPLAY_NAME]
	_saved.visible = true
	if OS.get_name() != "iOS":
		print(ProjectSettings.globalize_path(path))


func _on_open_restore() -> void:
	get_tree().change_scene_to_file("res://scenes/backup.tscn")


func _on_about() -> void:
	get_tree().change_scene_to_file("res://scenes/about.tscn")


func _fit_column() -> void:
	if is_inside_tree():
		Layout.fit_column(%Column)


func _on_back() -> void:
	get_tree().change_scene_to_file("res://scenes/counter.tscn")
