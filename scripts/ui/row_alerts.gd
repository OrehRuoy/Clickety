extends Control

var _project: Dictionary = {}
var _editing_id := ""
var _kind := "at"
var _list: VBoxContainer
var _form: VBoxContainer
var _text: LineEdit
var _row: LineEdit
var _row_label: Label
var _every: LineEdit
var _every_label: Label
var _from: LineEdit
var _from_label: Label
var _counter: OptionButton
var _at_button: Button
var _every_button: Button
var _save_button: Button
var _error: Label
var _add: Button
var _field_labels: Array[Label] = []


func _ready() -> void:
	var title := %Column.get_node_or_null("Title") as Label
	Layout.build_header(%Column, %Back, title)
	Layout.pad_scroll_body(%Scroll, %Body)
	%Background.color = Palette.current()["bg"]
	AppSettings.changed.connect(_on_appearance)
	%Back.pressed.connect(_on_back)
	TouchScroll.protect(%Scroll)
	get_viewport().size_changed.connect(_fit_column)
	call_deferred("_fit_column")
	_build()
	_paint_theme()
	_project = Store.project_by_id(Store.editing_id)
	if _project.is_empty():
		call_deferred("_on_back")
		return
	_fill()
	if Store.open_alert_form:
		Store.open_alert_form = false
		_open_new()


func _build() -> void:
	var body: VBoxContainer = %Body
	_add = Button.new()
	_paint_add()
	_add.alignment = HORIZONTAL_ALIGNMENT_CENTER
	_add.custom_minimum_size = Vector2(0, 56)
	_add.focus_mode = Control.FOCUS_NONE
	_add.action_mode = BaseButton.ACTION_MODE_BUTTON_RELEASE
	_add.pressed.connect(_on_add)
	body.add_child(_add)
	_list = VBoxContainer.new()
	_list.add_theme_constant_override("separation", 8)
	body.add_child(_list)
	_form = VBoxContainer.new()
	_form.visible = false
	_form.add_theme_constant_override("separation", 8)
	body.add_child(_form)
	_form_label(_form, tr("Alert note"))
	_text = _field(_form, tr("Decrease, Buttonhole, Switch color..."))
	_form_label(_form, tr("Counter"))
	_counter = OptionButton.new()
	_counter.custom_minimum_size = Vector2(0, 56)
	_counter.focus_mode = Control.FOCUS_NONE
	_form.add_child(_counter)
	_form_label(_form, tr("Alert type"))
	var kinds := HBoxContainer.new()
	kinds.add_theme_constant_override("separation", 8)
	_form.add_child(kinds)
	_at_button = _button(tr("At row N"))
	_at_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_at_button.pressed.connect(_set_kind.bind("at"))
	kinds.add_child(_at_button)
	_every_button = _button(tr("Every N rows"))
	_every_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_every_button.pressed.connect(_set_kind.bind("every"))
	kinds.add_child(_every_button)
	_row_label = _form_label(_form, tr("At row number"))
	_row = _field(_form, "40")
	_every_label = _form_label(_form, tr("Every N rows"))
	_every = _field(_form, "6")
	_from_label = _form_label(_form, tr("Starting after row"))
	_from = _field(_form, "0")
	_save_button = _button(tr("Save"))
	_save_button.pressed.connect(_on_save)
	_form.add_child(_save_button)
	var cancel := _button(tr("Cancel"))
	cancel.pressed.connect(_show_list)
	_form.add_child(cancel)
	_error = Label.new()
	_error.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_form.add_child(_error)


func _form_label(parent: VBoxContainer, text: String) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", 15)
	parent.add_child(label)
	_field_labels.append(label)
	return label


func _field(parent: VBoxContainer, placeholder: String) -> LineEdit:
	var field := LineEdit.new()
	field.placeholder_text = placeholder
	field.custom_minimum_size = Vector2(0, 56)
	parent.add_child(field)
	return field


func _button(label: String) -> Button:
	var button := Button.new()
	button.text = label
	button.custom_minimum_size = Vector2(0, 56)
	button.focus_mode = Control.FOCUS_NONE
	button.action_mode = BaseButton.ACTION_MODE_BUTTON_RELEASE
	button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return button


func _fill() -> void:
	for child in _list.get_children():
		_list.remove_child(child)
		child.free()
	_fill_counters()
	var alerts: Array = _project.get("alerts", [])
	if alerts.is_empty():
		var card := PanelContainer.new()
		var box := AppTheme.card(Palette.current(), 14)
		box.content_margin_top = 16
		box.content_margin_bottom = 16
		card.add_theme_stylebox_override("panel", box)
		var empty := Label.new()
		empty.text = tr("No row alerts yet.\nExample: “Decrease every 6 rows” or “Buttonhole at row 40.”")
		empty.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		empty.add_theme_color_override("font_color", Palette.current()["muted"])
		card.add_child(empty)
		_list.add_child(card)
		return
	for alert in alerts:
		if typeof(alert) != TYPE_DICTIONARY:
			continue
		_list.add_child(_row_for(alert))


func _row_for(alert: Dictionary) -> PanelContainer:
	var palette := Palette.current()
	var card := PanelContainer.new()
	var box := AppTheme.card(palette, 14)
	box.content_margin_left = 14
	box.content_margin_right = 14
	box.content_margin_top = 12
	box.content_margin_bottom = 12
	card.add_theme_stylebox_override("panel", box)
	var outer := VBoxContainer.new()
	outer.add_theme_constant_override("separation", 10)
	card.add_child(outer)
	var text_col := VBoxContainer.new()
	text_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var title := Label.new()
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	title.add_theme_font_size_override("font_size", 18)
	title.add_theme_color_override("font_color", palette["ink"])
	title.text = str(alert.get("text", tr("Alert")))
	var rule := Label.new()
	rule.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	rule.add_theme_font_size_override("font_size", 15)
	rule.add_theme_color_override("font_color", palette["muted"])
	rule.text = _rule(alert)
	text_col.add_child(title)
	text_col.add_child(rule)
	outer.add_child(text_col)
	var alert_id := str(alert.get("id", ""))
	if str(alert.get("kind", "")) == "at" and bool(alert.get("done", false)):
		var rearm := _button(tr("Re-arm"))
		rearm.custom_minimum_size = Vector2(0, 48)
		rearm.pressed.connect(_rearm_alert.bind(alert_id))
		outer.add_child(rearm)
	var btn_row := HBoxContainer.new()
	btn_row.add_theme_constant_override("separation", 8)
	outer.add_child(btn_row)
	var edit := _button(tr("Edit"))
	edit.custom_minimum_size = Vector2(0, 48)
	edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	edit.pressed.connect(_open_edit.bind(alert_id))
	btn_row.add_child(edit)
	var remove := _button(tr("Delete"))
	remove.custom_minimum_size = Vector2(0, 48)
	remove.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var danger := Palette.danger()
	remove.add_theme_color_override("font_color", danger)
	remove.add_theme_color_override("font_hover_color", danger)
	remove.add_theme_color_override("font_pressed_color", danger)
	remove.pressed.connect(_on_delete.bind(alert_id))
	btn_row.add_child(remove)
	return card


func _rearm_alert(alert_id: String) -> void:
	for alert in _project.get("alerts", []):
		if typeof(alert) == TYPE_DICTIONARY and str(alert.get("id", "")) == alert_id:
			var updated: Dictionary = alert.duplicate(true)
			updated["done"] = false
			Store.save_alert(str(_project.get("id", "")), updated)
			_project = Store.project_by_id(Store.editing_id)
			_fill()
			return


func _rule(alert: Dictionary) -> String:
	if str(alert.get("kind", "")) == "every":
		return tr("Every %d rows after %d") % [int(alert.get("every", 1)), int(alert.get("from", 0))]
	if bool(alert.get("done", false)):
		return tr("At row %d · done") % int(alert.get("row", 0))
	return tr("At row %d") % int(alert.get("row", 0))


func _fill_counters() -> void:
	_counter.clear()
	for counter in _project.get("counters", []):
		if typeof(counter) != TYPE_DICTIONARY:
			continue
		_counter.add_item(str(counter.get("name", tr("Counter"))))
		_counter.set_item_metadata(_counter.item_count - 1, str(counter.get("id", "")))


func _on_add() -> void:
	if not Purchase.is_unlocked():
		Purchase.set_intent("add_alert", "alerts")
		get_tree().change_scene_to_file("res://scenes/unlock.tscn")
		return
	_open_new()


func _open_new() -> void:
	_editing_id = ""
	_kind = "at"
	_text.text = ""
	_row.text = ""
	_every.text = "6"
	_from.text = "0"
	_error.text = ""
	_select_counter(_main_id())
	_show_form()


func _open_edit(alert_id: String) -> void:
	for alert in _project.get("alerts", []):
		if typeof(alert) == TYPE_DICTIONARY and str(alert.get("id", "")) == alert_id:
			_editing_id = alert_id
			_kind = "every" if str(alert.get("kind", "")) == "every" else "at"
			_text.text = str(alert.get("text", ""))
			_row.text = str(int(alert.get("row", 0)))
			_every.text = str(int(alert.get("every", 6)))
			_from.text = str(int(alert.get("from", 0)))
			_error.text = ""
			_select_counter(str(alert.get("counter_id", "")))
			_show_form()
			return


func _show_form() -> void:
	_list.visible = false
	_add.visible = false
	_form.visible = true
	var is_at := _kind == "at"
	_row.visible = is_at
	_row_label.visible = is_at
	_every.visible = not is_at
	_every_label.visible = not is_at
	_from.visible = not is_at
	_from_label.visible = not is_at
	Palette.paint_action(_at_button, is_at)
	Palette.paint_action(_every_button, not is_at)
	Palette.paint_action(_save_button, true)


func _show_list() -> void:
	_form.visible = false
	_list.visible = true
	_add.visible = true
	_project = Store.project_by_id(Store.editing_id)
	_paint_add()
	_fill()


func _set_kind(kind: String) -> void:
	_kind = kind
	_show_form()


func _on_save() -> void:
	var text := _text.text.strip_edges()
	if text == "":
		_error.text = tr("Add a short note, like Decrease or Buttonhole.")
		return
	var selected_cid := _selected_counter()
	var alert := {
		"id": _editing_id,
		"kind": _kind,
		"counter_id": selected_cid,
		"text": text,
		"done": false,
	}
	if _kind == "at":
		if not _row.text.strip_edges().is_valid_int():
			_error.text = tr("Use a row number.")
			return
		var new_row := int(_row.text.strip_edges())
		alert["row"] = new_row
		alert["done"] = _kept_done(new_row, selected_cid)
	else:
		if not _every.text.strip_edges().is_valid_int() or int(_every.text.strip_edges()) < 1:
			_error.text = tr("Use a number of rows.")
			return
		if not _from.text.strip_edges().is_valid_int():
			_error.text = tr("Use a starting row.")
			return
		alert["every"] = int(_every.text.strip_edges())
		alert["from"] = int(_from.text.strip_edges())
	Store.save_alert(str(_project.get("id", "")), alert)
	_show_list()


func _on_delete(alert_id: String) -> void:
	Store.delete_alert(str(_project.get("id", "")), alert_id)
	_project = Store.project_by_id(Store.editing_id)
	_fill()


func _kept_done(new_row: int, new_counter_id: String) -> bool:
	if _editing_id == "" or _kind != "at":
		return false
	for alert in _project.get("alerts", []):
		if typeof(alert) == TYPE_DICTIONARY and str(alert.get("id", "")) == _editing_id:
			if int(alert.get("row", -1)) != new_row or str(alert.get("counter_id", "")) != new_counter_id:
				return false
			return bool(alert.get("done", false))
	return false


func _selected_counter() -> String:
	if _counter.item_count == 0:
		return ""
	return str(_counter.get_item_metadata(_counter.selected))


func _select_counter(counter_id: String) -> void:
	for index in _counter.item_count:
		if str(_counter.get_item_metadata(index)) == counter_id:
			_counter.select(index)
			return
	if _counter.item_count > 0:
		_counter.select(0)


func _main_id() -> String:
	for counter in _project.get("counters", []):
		if typeof(counter) == TYPE_DICTIONARY and str(counter.get("role", "")) == "main":
			return str(counter.get("id", ""))
	return ""


func _paint_theme() -> void:
	var palette := Palette.current()
	%Background.color = palette["bg"]
	var title := %Column.get_node_or_null("HeaderBar/Title") as Label
	if title != null:
		title.add_theme_color_override("font_color", palette["ink"])
	for lbl in _field_labels:
		lbl.add_theme_color_override("font_color", palette["muted"])
	if _error != null:
		_error.add_theme_color_override("font_color", palette["accent"])
	Palette.paint_back(%Back)
	Palette.paint_scroll(%Scroll)
	_paint_add()
	if _form != null and _form.visible:
		Palette.paint_action(_at_button, _kind == "at")
		Palette.paint_action(_every_button, _kind != "at")
		Palette.paint_action(_save_button, true)


func _on_appearance(key: String) -> void:
	if key != "theme" and key != "text_size" and key != "locale":
		return
	_paint_theme()
	AppTheme.repaint_tree(self)
	if not _project.is_empty():
		_fill()


func _paint_add() -> void:
	if _add == null:
		return
	var locked := not Purchase.is_unlocked()
	_add.text = tr("Unlock") if locked else tr("+ Add alert")
	Mark.show_lock(_add, locked)
	Palette.paint_action(_add, not locked)


func _fit_column() -> void:
	if is_inside_tree():
		Layout.fit_column(%Column)


func _on_back() -> void:
	if _form.visible:
		_show_list()
		return
	get_tree().change_scene_to_file("res://scenes/project_edit.tscn")
