extends Node

signal changed(key: String)

const DATA_DIR := "user://data"
const FILE_NAME := "settings.json"
const THEMES := ["system", "warm", "night", "contrast"]
const SIZES := {
	"small": 0.9,
	"default": 1.0,
	"large": 1.2,
	"huge": 1.45,
}
const FLAGS := ["keep_awake", "haptics", "sound", "reduce_motion", "swap_hands", "daily"]
const NUMBERS := {"daily_hour": 20, "daily_minute": 0}

var _data: Dictionary = {}
var _rows_dirty := false
var _rows_save_queued := false


func _ready() -> void:
	LocaleUtil.apply_system_locale()
	_data = load_from_dir(DATA_DIR)
	if int(_data.get("installed_at", 0)) <= 0:
		_data["installed_at"] = int(Time.get_unix_time_from_system())
		save_to_dir(DATA_DIR, _data)
	_apply_theme()
	get_tree().node_added.connect(AppTheme.on_node_added)
	note_launch()


func flag(key: String) -> bool:
	return bool(_data.get(key, key == "keep_awake" or key == "haptics"))


func choice(key: String) -> String:
	if key == "theme":
		return str(_data.get("theme", "system"))
	return str(_data.get("text_size", "default"))


func set_flag(key: String, value: bool) -> void:
	if not FLAGS.has(key):
		return
	if _data.has(key) and bool(_data[key]) == value:
		return
	_data[key] = value
	_store(key)


func set_choice(key: String, value: String) -> void:
	if key == "theme":
		if not THEMES.has(value) or choice("theme") == value:
			return
	elif key == "text_size":
		if not SIZES.has(value) or choice("text_size") == value:
			return
	else:
		return
	_data[key] = value
	_store(key)


func resolved_theme() -> String:
	var theme_name := choice("theme")
	if theme_name != "system":
		return theme_name
	if DisplayServer.get_name() == "headless":
		return "warm"
	return "night" if DisplayServer.is_dark_mode() else "warm"


func text_scale() -> float:
	return float(SIZES.get(choice("text_size"), 1.0))


func installed_at() -> int:
	return int(_data.get("installed_at", 0))


func review_last() -> int:
	return int(_data.get("review_last", 0))


func review_count() -> int:
	return int(_data.get("review_count", 0))


func app_version() -> String:
	return str(ProjectSettings.get_setting("application/config/version"))


func rows_total() -> int:
	return maxi(0, int(_data.get("rows_counted", 0)))


func seed_rows(total: int) -> void:
	if int(_data.get("rows_counted", -1)) >= 0:
		return
	_data["rows_counted"] = maxi(0, total)
	save_to_dir(DATA_DIR, _data)


func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSLATION_CHANGED:
		_apply_theme()
		changed.emit("locale")
	elif what == NOTIFICATION_APPLICATION_PAUSED \
			or what == NOTIFICATION_APPLICATION_FOCUS_OUT \
			or what == NOTIFICATION_WM_CLOSE_REQUEST:
		_flush_rows_save()


func add_rows(count: int) -> void:
	if count <= 0:
		return
	var current := int(_data.get("rows_counted", -1))
	if current < 0:
		current = 0
	_data["rows_counted"] = current + count
	_rows_dirty = true
	if not _rows_save_queued:
		_rows_save_queued = true
		call_deferred("_flush_rows_save")


func _flush_rows_save() -> void:
	_rows_save_queued = false
	if not _rows_dirty:
		return
	_rows_dirty = false
	save_to_dir(DATA_DIR, _data)


func mark_review(now: int) -> void:
	var count := ReviewGate.next_count(now, review_last(), review_count())
	_data["review_last"] = now
	_data["review_count"] = count
	_store("review_last")


func launch_count() -> int:
	return int(_data.get("launch_count", 0))


func note_launch() -> void:
	_data["launch_count"] = launch_count() + 1
	_store("launch_count")


func enjoying_due(repeat_finished: bool = false) -> bool:
	var prompted := str(_data.get("review_prompt_version", ""))
	if prompted == "" and int(_data.get("enjoying_asked", 0)) > 0:
		prompted = "asked"
	return ReviewGate.enjoying_due(
		app_version(),
		prompted,
		int(_data.get("enjoying_opt_out", 0)) > 0,
		launch_count(),
		rows_total(),
		repeat_finished,
		int(Time.get_unix_time_from_system()),
		installed_at()
	)


func mark_enjoying_asked() -> void:
	var version := app_version()
	var changed := false
	if str(_data.get("review_prompt_version", "")) != version:
		_data["review_prompt_version"] = version
		changed = true
	if int(_data.get("enjoying_asked", 0)) <= 0:
		_data["enjoying_asked"] = 1
		changed = true
	if changed:
		_store("review_prompt_version")


func opt_out_review() -> void:
	if int(_data.get("enjoying_opt_out", 0)) > 0:
		return
	_data["enjoying_opt_out"] = 1
	_store("enjoying_opt_out")


func number(key: String) -> int:
	return int(_data.get(key, NUMBERS.get(key, 0)))


func set_number(key: String, value: int) -> void:
	if not NUMBERS.has(key):
		return
	var next := value
	if key == "daily_hour":
		next = posmod(value, 24)
	elif key == "daily_minute":
		next = posmod(value, 60)
	if _data.has(key) and int(_data[key]) == next:
		return
	_data[key] = next
	_store(key)


func reload() -> void:
	_data = load_from_dir(DATA_DIR)
	_apply_theme()
	changed.emit("theme")
	changed.emit("text_size")
	changed.emit("daily")


static func load_from_dir(dir: String) -> Dictionary:
	_ensure_dir(dir)
	var parsed = _read_json(_main_path(dir))
	if parsed == null:
		parsed = _read_json(_main_path(dir) + ".bak")
	if typeof(parsed) != TYPE_DICTIONARY:
		parsed = {}
	return _normalize(parsed)


static func save_to_dir(dir: String, data: Dictionary) -> void:
	_ensure_dir(dir)
	var main_path := _main_path(dir)
	var tmp_path := main_path + ".tmp"
	var bak_path := main_path + ".bak"
	var file := FileAccess.open(tmp_path, FileAccess.WRITE)
	if file == null:
		push_error("Clickety could not open %s (%s)" % [tmp_path, error_string(FileAccess.get_open_error())])
		return
	file.store_string(JSON.stringify(data))
	file.flush()
	file.close()
	if FileAccess.file_exists(main_path) and _read_json(main_path) != null:
		if FileAccess.file_exists(bak_path):
			DirAccess.remove_absolute(bak_path)
		var copied := DirAccess.copy_absolute(main_path, bak_path)
		if copied != OK:
			push_error("Clickety could not write %s (%s)" % [bak_path, error_string(copied)])
	var renamed := DirAccess.rename_absolute(tmp_path, main_path)
	if renamed != OK:
		DirAccess.remove_absolute(main_path)
		renamed = DirAccess.rename_absolute(tmp_path, main_path)
		if renamed != OK:
			push_error("Clickety could not replace %s (%s)" % [main_path, error_string(renamed)])


static func _normalize(raw: Dictionary) -> Dictionary:
	var out := {
		"version": 1,
		"keep_awake": true,
		"haptics": true,
		"sound": false,
		"theme": "system",
		"text_size": "default",
		"reduce_motion": false,
		"swap_hands": false,
		"daily": false,
		"daily_hour": 20,
		"daily_minute": 0,
		"installed_at": 0,
		"review_last": 0,
		"review_count": 0,
		"launch_count": 0,
		"enjoying_asked": 0,
		"enjoying_opt_out": 0,
		"review_prompt_version": "",
		"rows_counted": -1,
	}
	for key in FLAGS:
		if typeof(raw.get(key)) == TYPE_BOOL:
			out[key] = raw[key]
	var theme_name := str(raw.get("theme", "system"))
	out["theme"] = theme_name if THEMES.has(theme_name) else "system"
	var size_name := str(raw.get("text_size", "default"))
	out["text_size"] = size_name if SIZES.has(size_name) else "default"
	if typeof(raw.get("daily_hour")) == TYPE_FLOAT or typeof(raw.get("daily_hour")) == TYPE_INT:
		out["daily_hour"] = posmod(int(raw["daily_hour"]), 24)
	if typeof(raw.get("daily_minute")) == TYPE_FLOAT or typeof(raw.get("daily_minute")) == TYPE_INT:
		out["daily_minute"] = posmod(int(raw["daily_minute"]), 60)
	out["installed_at"] = _non_negative(raw, "installed_at")
	out["review_last"] = _non_negative(raw, "review_last")
	out["review_count"] = _non_negative(raw, "review_count")
	out["launch_count"] = _non_negative(raw, "launch_count")
	out["enjoying_asked"] = 1 if _non_negative(raw, "enjoying_asked") > 0 else 0
	out["enjoying_opt_out"] = 1 if _non_negative(raw, "enjoying_opt_out") > 0 else 0
	out["review_prompt_version"] = str(raw.get("review_prompt_version", ""))
	if raw.has("rows_counted") and _is_number(raw["rows_counted"]) and int(raw["rows_counted"]) >= 0:
		out["rows_counted"] = int(raw["rows_counted"])
	else:
		out["rows_counted"] = -1
	return out


static func _is_number(value) -> bool:
	return typeof(value) == TYPE_INT or typeof(value) == TYPE_FLOAT


static func _non_negative(raw: Dictionary, key: String) -> int:
	var value = raw.get(key, 0)
	if typeof(value) != TYPE_INT and typeof(value) != TYPE_FLOAT:
		return 0
	return maxi(0, int(value))


static func _main_path(dir: String) -> String:
	return dir.path_join(FILE_NAME)


static func _ensure_dir(dir: String) -> void:
	var abs := ProjectSettings.globalize_path(dir)
	var err := DirAccess.make_dir_recursive_absolute(abs)
	if err != OK and err != ERR_ALREADY_EXISTS:
		push_error("Clickety could not create %s (%s)" % [abs, error_string(err)])


static func _read_json(path: String):
	if not FileAccess.file_exists(path):
		return null
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return null
	var text := file.get_as_text()
	file.close()
	var parsed = JSON.parse_string(text)
	if typeof(parsed) != TYPE_DICTIONARY:
		return null
	return parsed


func snapshot() -> Dictionary:
	return _data.duplicate(true)


func apply_snapshot(raw: Dictionary) -> void:
	_data = _normalize(raw)
	save_to_dir(DATA_DIR, _data)
	_apply_theme()
	changed.emit("theme")
	changed.emit("text_size")
	changed.emit("daily")
	NotifyService.sync_from_settings()


func _store(key: String) -> void:
	_rows_dirty = false
	save_to_dir(DATA_DIR, _data)
	if key == "theme" or key == "text_size":
		_apply_theme()
	changed.emit(key)


func _apply_theme() -> void:
	var theme := load("res://assets/theme.tres") as Theme
	if theme == null:
		return
	var palette := Palette.colors(resolved_theme())
	theme.default_font = _build_app_font(LocaleUtil.current_locale())
	theme.default_font_size = int(round(18.0 * text_scale()))
	theme.set_color("font_color", "Label", palette["ink"])
	theme.set_color("font_color", "Button", palette["ink"])
	theme.set_color("font_hover_color", "Button", palette["ink"])
	theme.set_color("font_pressed_color", "Button", palette["ink"])
	theme.set_color("font_focus_color", "Button", palette["ink"])
	theme.set_color("font_disabled_color", "Button", palette["muted"])
	AppTheme.apply(theme, palette)


func _build_app_font(locale: String) -> FontVariation:
	var base := load("res://assets/fonts/AtkinsonHyperlegible-Regular.ttf") as Font
	var font := FontVariation.new()
	if base != null:
		font.base_font = base
	var latin_sys := SystemFont.new()
	latin_sys.font_names = PackedStringArray([
		".AppleSystemUIFont", "SF Pro", "Helvetica Neue", "Segoe UI", "DejaVu Sans", "Liberation Sans",
	])
	var jp_sys := SystemFont.new()
	jp_sys.font_names = PackedStringArray([
		"Hiragino Sans", "Hiragino Kaku Gothic ProN", "Yu Gothic UI", "Meiryo", "Noto Sans CJK JP",
	])
	var tc_sys := SystemFont.new()
	tc_sys.font_names = PackedStringArray([
		"PingFang TC", "Heiti TC", "Microsoft JhengHei UI", "Microsoft JhengHei", "Noto Sans CJK TC",
	])
	var kr_sys := SystemFont.new()
	kr_sys.font_names = PackedStringArray([
		"Apple SD Gothic Neo", "Malgun Gothic", "Noto Sans CJK KR",
	])
	var fallbacks: Array[Font] = []
	if locale == "zh_Hant":
		fallbacks = [tc_sys, jp_sys, kr_sys, latin_sys]
	elif locale == "ko":
		fallbacks = [kr_sys, jp_sys, tc_sys, latin_sys]
	else:
		fallbacks = [jp_sys, tc_sys, kr_sys, latin_sys]
	font.fallbacks = fallbacks
	return font
