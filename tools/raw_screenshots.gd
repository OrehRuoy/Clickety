extends Control

# Captures 5 clean, raw, retina-sharp App Store Connect screenshots (no marketing text overlays)
# for iPhone 6.3" Dynamic Island (1206x2622, 3x) and iPad 13" (2064x2752, 2x).
# Saved as flat opaque RGB PNGs (zero alpha channel) under screenshots/store-raw/.

const ONLY_FOLDER := "iphone-6.3"

const TARGETS := [
	{
		"folder": "iphone-6.3",
		"pixel_size": Vector2i(1206, 2622),
		"logical_size": Vector2i(402, 874),
		"pad_top": 44,
		"pad_bottom": 20,
	},
	{
		"folder": "ipad-13",
		"pixel_size": Vector2i(2064, 2752),
		"logical_size": Vector2i(1032, 1376),
		"pad_top": 20,
		"pad_bottom": 16,
	},
]

const SHOTS := [
	{"file": "01-counter.png", "scene": "res://scenes/counter.tscn"},
	{"file": "02-projects.png", "scene": "res://scenes/projects.tscn"},
	{"file": "03-counters.png", "scene": "res://scenes/counters_edit.tscn"},
	{"file": "04-project-details.png", "scene": "res://scenes/project_edit.tscn"},
	{"file": "05-settings.png", "scene": "res://scenes/settings.tscn"},
]


func _ready() -> void:
	if not OS.is_debug_build() or DisplayServer.get_name() == "headless":
		push_error("raw_screenshots needs a windowed debug run")
		get_tree().quit(1)
		return
	await _run()


func _run() -> void:
	var projects_path := "user://data/projects.json"
	var had_projects := FileAccess.file_exists(projects_path)
	var projects_text := _read_text(projects_path)
	var settings_snapshot: Dictionary = AppSettings.snapshot()
	var ent_path := "user://data/entitlement.json"
	var had_ent := FileAccess.file_exists(ent_path)
	var ent_text := _read_text(ent_path)
	var exports_before := _json_names("user://Exports")

	AppInfo.SCREENSHOT_MODE = true
	AppSettings.set_choice("theme", "warm")
	AppSettings.set_choice("text_size", "default")
	AppSettings.set_flag("reduce_motion", true)
	AppSettings.set_flag("daily", true)
	AppSettings.set_number("daily_hour", 20)
	AppSettings.set_number("daily_minute", 0)
	Purchase.set_pretend(true)

	var demo_dict := _demo_file()
	var demo := Backup.parse(JSON.stringify(demo_dict))
	if not bool(demo.get("ok", false)):
		push_error("Demo data rejected")
		_restore(had_projects, projects_text, settings_snapshot, had_ent, ent_text, exports_before)
		get_tree().quit(1)
		return
	Store.apply_restore(demo, "replace")
	var socks_id := str(demo_dict["active_project_id"])
	Store.editing_id = socks_id
	Store.edit_return = "counter"
	Store.counters_return = "project"

	for target in TARGETS:
		var folder := str(target["folder"])
		if ONLY_FOLDER != "" and folder != ONLY_FOLDER:
			continue
		var pixel_size: Vector2i = target["pixel_size"]
		var logical_size: Vector2i = target["logical_size"]
		var pad_top := int(target["pad_top"])
		var pad_bottom := int(target["pad_bottom"])
		for shot in SHOTS:
			var img := await _capture_scene(str(shot["scene"]), pixel_size, logical_size, pad_top, pad_bottom)
			_save_rgb(img, "res://screenshots/store-raw/%s/%s" % [folder, shot["file"]])

	AppInfo.SCREENSHOT_MODE = false
	_restore(had_projects, projects_text, settings_snapshot, had_ent, ent_text, exports_before)
	print("RAW_SCREENSHOTS_DONE")
	get_tree().quit(0)


func _capture_scene(scene_path: String, pixel_size: Vector2i, logical_size: Vector2i, pad_top: int, pad_bottom: int) -> Image:
	var vp := SubViewport.new()
	vp.disable_3d = true
	vp.transparent_bg = false
	vp.size = pixel_size
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	vp.gui_disable_input = true
	add_child(vp)

	var scale_factor := float(pixel_size.x) / float(logical_size.x)
	var scaler := Control.new()
	scaler.position = Vector2.ZERO
	scaler.size = Vector2(logical_size)
	scaler.scale = Vector2(scale_factor, scale_factor)
	vp.add_child(scaler)

	var scene := (load(scene_path) as PackedScene).instantiate() as Control
	scene.set_anchors_preset(Control.PRESET_TOP_LEFT)
	scene.position = Vector2.ZERO
	scene.size = Vector2(logical_size)
	scaler.add_child(scene)

	for _i in 3:
		await get_tree().process_frame
	scene.size = Vector2(logical_size)
	var safe := scene.find_child("SafeArea", true, false) as SafeArea
	if safe != null:
		var base := safe.base_margins()
		safe.add_theme_constant_override("margin_top", int(base["top"]) + pad_top)
		safe.add_theme_constant_override("margin_bottom", int(base["bottom"]) + pad_bottom)
	for _i in 4:
		await get_tree().process_frame
	if scene.has_method("_fit_column"):
		scene.call("_fit_column")
	if scene.has_method("_fit_layout"):
		scene.call("_fit_layout")
	for _i in 4:
		await get_tree().process_frame
	if scene_path.ends_with("counter.tscn"):
		var hint := scene.get_node_or_null("%Hint") as CanvasItem
		if hint != null:
			hint.visible = false
	elif scene_path.ends_with("project_edit.tscn"):
		var scroll := scene.get_node_or_null("%Scroll") as ScrollContainer
		var alerts_btn := scene.get_node_or_null("%RowAlerts") as Control
		var notes_lbl := scene.get_node_or_null("%NotesLabel") as Control
		if scroll != null and alerts_btn != null:
			var bottom_y := alerts_btn.position.y + alerts_btn.size.y + 16.0
			var target_y := maxf(0.0, bottom_y - scroll.size.y)
			if notes_lbl != null:
				target_y = minf(target_y, maxf(0.0, notes_lbl.position.y - 4.0))
			scroll.scroll_vertical = int(ceilf(target_y))
			print("SCROLL project_edit=%d view=%.0f alerts_bottom=%.0f" % [scroll.scroll_vertical, scroll.size.y, bottom_y])
	elif scene_path.ends_with("settings.tscn"):
		var scroll := scene.get_node_or_null("%Scroll") as ScrollContainer
		var body := scene.get_node_or_null("%Body") as Control
		if scroll != null and body != null:
			var theme_y := 0.0
			var backup_bottom := 0.0
			for child in body.get_children():
				if child is Label and (child as Label).text == "Theme":
					theme_y = (child as Control).position.y
				elif child is Button and (child as Button).text == "Restore from a backup file":
					backup_bottom = (child as Control).position.y + (child as Control).size.y
			var want_y := maxf(0.0, theme_y - 4.0)
			if backup_bottom > 0.0 and backup_bottom - want_y > scroll.size.y:
				want_y = maxf(0.0, backup_bottom + 2.0 - scroll.size.y)
			scroll.scroll_vertical = int(ceilf(want_y))
			print("SCROLL settings=%d view=%.0f theme_y=%.0f backup_bottom=%.0f" % [scroll.scroll_vertical, scroll.size.y, theme_y, backup_bottom])
	for _i in 6:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw

	var img := vp.get_texture().get_image()
	vp.queue_free()
	await get_tree().process_frame
	if img.get_format() != Image.FORMAT_RGB8:
		img.convert(Image.FORMAT_RGB8)
	return img


func _save_rgb(image: Image, res_path: String) -> void:
	var abs_path := ProjectSettings.globalize_path(res_path)
	DirAccess.make_dir_recursive_absolute(abs_path.get_base_dir())
	var err := image.save_png(abs_path)
	if err != OK:
		push_error("Failed to save %s (%s)" % [res_path, error_string(err)])
		return
	print("SAVED %s %dx%d fmt=%d" % [res_path, image.get_width(), image.get_height(), image.get_format()])


func _demo_file() -> Dictionary:
	var socks := Schema.new_project("Holiday socks", "knit")
	socks["target"] = 60
	socks["notes"] = "US 1.5 needles · 64 sts · Fingering\nDecrease every 6 rows\nButtonhole at row 40"
	socks["counters"][0]["value"] = 24
	var row_id := str(socks["counters"][0]["id"])
	var pattern := Schema.new_counter("Pattern row", "extra")
	pattern["start"] = 1
	pattern["value"] = 3
	pattern["reset_at"] = 8
	pattern["link"] = {"to": row_id, "on": "step"}
	pattern["color_idx"] = 1
	var repeats := Schema.new_counter("Repeats", "extra")
	repeats["value"] = 3
	repeats["link"] = {"to": str(pattern["id"]), "on": "wrap"}
	repeats["color_idx"] = 2
	var stitches := Schema.new_counter("Stitches", "extra")
	stitches["value"] = 64
	stitches["color_idx"] = 3
	socks["counters"] = [socks["counters"][0], pattern, repeats, stitches]
	socks["alerts"] = [
		{"id": Schema.new_id(), "kind": "every", "counter_id": row_id, "every": 6, "from": 0, "text": "Decrease", "done": false},
		{"id": Schema.new_id(), "kind": "at", "counter_id": row_id, "row": 40, "text": "Buttonhole", "done": false},
	]
	socks["timer"] = {
		"shown": true,
		"running_since": int(Time.get_unix_time_from_system()) - 5055,
		"total_sec": 0,
	}
	var bee := Schema.new_project("Amigurumi bee", "crochet")
	bee["counters"][0]["name"] = "Round"
	bee["counters"][0]["value"] = 12
	var squares := Schema.new_project("Blanket squares", "crochet")
	squares["target"] = 20
	squares["counters"][0]["value"] = 7
	var file := Schema.new_file()
	file["projects"] = [socks, bee, squares]
	file["active_project_id"] = socks["id"]
	file["hints"] = {"tap": true}
	return file


func _restore(had_projects: bool, projects_text: String, settings_snapshot: Dictionary, had_ent: bool, ent_text: String, exports_before: PackedStringArray) -> void:
	if had_projects and projects_text != "":
		var parsed := Backup.parse(projects_text)
		if bool(parsed.get("ok", false)):
			Store.apply_restore(parsed, "replace")
	AppSettings.apply_snapshot(settings_snapshot)
	_write_raw("user://data/entitlement.json", had_ent, ent_text)
	Purchase.reload_cache()
	for file_name in _json_names("user://Exports"):
		if not exports_before.has(file_name):
			DirAccess.remove_absolute(ProjectSettings.globalize_path("user://Exports".path_join(file_name)))


func _write_raw(path: String, existed: bool, text: String) -> void:
	if not existed:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
		return
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file != null:
		file.store_string(text)
		file.flush()
		file.close()


func _json_names(dir: String) -> PackedStringArray:
	var names := PackedStringArray()
	var access := DirAccess.open(dir)
	if access == null:
		return names
	for file_name in access.get_files():
		if str(file_name).ends_with(".json"):
			names.append(str(file_name))
	return names


func _read_text(path: String) -> String:
	if not FileAccess.file_exists(path):
		return ""
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return ""
	var text := file.get_as_text()
	file.close()
	return text
