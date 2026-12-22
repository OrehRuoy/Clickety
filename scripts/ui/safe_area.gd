class_name SafeArea
extends MarginContainer

@export var avoid_keyboard := true

var _base_left := 0
var _base_top := 0
var _base_right := 0
var _base_bottom := 0
var _last_kb := -1
var _kb_timer: Timer


func _ready() -> void:
	_base_left = get_theme_constant("margin_left") if has_theme_constant_override("margin_left") else 0
	_base_top = get_theme_constant("margin_top") if has_theme_constant_override("margin_top") else 0
	_base_right = get_theme_constant("margin_right") if has_theme_constant_override("margin_right") else 0
	_base_bottom = get_theme_constant("margin_bottom") if has_theme_constant_override("margin_bottom") else 0
	get_viewport().size_changed.connect(_apply_insets)
	if OS.get_name() == "iOS" and avoid_keyboard:
		_kb_timer = Timer.new()
		_kb_timer.wait_time = 0.12
		_kb_timer.autostart = true
		_kb_timer.timeout.connect(_poll_keyboard)
		add_child(_kb_timer)
	_apply_insets()


func base_margins() -> Dictionary:
	return {"left": _base_left, "top": _base_top, "right": _base_right, "bottom": _base_bottom}


func _poll_keyboard() -> void:
	var kb := DisplayServer.virtual_keyboard_get_height()
	if kb != _last_kb:
		_last_kb = kb
		_apply_insets()


func _apply_insets() -> void:
	var left := 0
	var top := 0
	var right := 0
	var bottom := 0
	var kb_bottom := 0
	if OS.get_name() == "iOS":
		var win := Vector2(DisplayServer.window_get_size())
		if win.x > 0.0 and win.y > 0.0:
			var safe := DisplayServer.get_display_safe_area()
			var visible := get_viewport().get_visible_rect().size
			var scale := visible / win
			left = int(round(safe.position.x * scale.x))
			top = int(round(safe.position.y * scale.y))
			right = int(round((win.x - safe.end.x) * scale.x))
			bottom = int(round((win.y - safe.end.y) * scale.y))
			if avoid_keyboard:
				var kb_px := DisplayServer.virtual_keyboard_get_height()
				_last_kb = kb_px
				if kb_px > 0:
					kb_bottom = int(round(kb_px * scale.y)) + _base_bottom
	add_theme_constant_override("margin_left", maxi(0, _base_left + left))
	add_theme_constant_override("margin_top", maxi(0, _base_top + top))
	add_theme_constant_override("margin_right", maxi(0, _base_right + right))
	add_theme_constant_override("margin_bottom", maxi(maxi(0, _base_bottom + bottom), kb_bottom))
