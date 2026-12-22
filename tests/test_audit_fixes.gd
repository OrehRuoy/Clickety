extends Control


func _ready() -> void:
	var message := await _run()
	print(message)
	if DisplayServer.get_name() == "headless":
		get_tree().quit(0 if message == "PASS" else 1)


func _run() -> String:
	# Bug 2: timezone-aware daily reminder delay (EST UTC-5 = -300 min)
	# 2026-01-01 23:00:00 UTC = 2026-01-01 18:00:00 EST -> 20:00 EST is 7200s away
	var now_utc := int(Time.get_unix_time_from_datetime_dict({
		"year": 2026, "month": 1, "day": 1, "hour": 23, "minute": 0, "second": 0
	}))
	var delay_est := NotifyService.delay_for_day_at(now_utc, -300, 0, 20, 0)
	if delay_est != 7200:
		return "FAIL: EST reminder delay got %d want 7200" % delay_est
	# Past 20:00 EST (e.g. 02:00 UTC = 21:00 EST) -> next day 20:00 EST is 82800s away
	var delay_next := NotifyService.delay_for_day_at(now_utc + 3 * 3600, -300, 0, 20, 0)
	if delay_next != 82800:
		return "FAIL: next-day EST delay got %d want 82800" % delay_next

	# Bug 1: SafeArea preserves scene base margins
	var safe := SafeArea.new()
	safe.add_theme_constant_override("margin_left", 16)
	safe.add_theme_constant_override("margin_top", 12)
	safe.add_theme_constant_override("margin_right", 16)
	safe.add_theme_constant_override("margin_bottom", 16)
	add_child(safe)
	await get_tree().process_frame
	if safe.get_theme_constant("margin_left") != 16 or safe.get_theme_constant("margin_right") != 16:
		return "FAIL: SafeArea wiped margins (%d,%d)" % [safe.get_theme_constant("margin_left"), safe.get_theme_constant("margin_right")]
	safe.queue_free()

	# Bug 3: Backup scene accepts AppSettings.changed(key) without error
	var backup_scene := (load("res://scenes/backup.tscn") as PackedScene).instantiate()
	add_child(backup_scene)
	await get_tree().process_frame
	if not backup_scene.has_method("_paint"):
		return "FAIL: backup missing _paint"
	backup_scene.call("_paint", "theme")
	backup_scene.queue_free()

	# Bug 11: deleting a counter removes orphaned alerts
	var proj := Store.create_project("AlertCleanup", "knit")
	var pid := str(proj["id"])
	var extra := Schema.new_counter("Extra", "extra")
	var eid := str(extra["id"])
	Store.add_counter(pid, extra)
	Store.save_alert(pid, {"kind": "at", "counter_id": eid, "row": 3, "text": "Gone"})
	Store.delete_counter(pid, eid)
	var after_alerts: Array = Store.project_by_id(pid).get("alerts", [])
	Store.delete_project(pid)
	if not after_alerts.is_empty():
		return "FAIL: orphaned alerts remained after deleting counter"

	# Bug 4: deleting every project leaves a valid active project
	var snap := Store.snapshot()
	var ids: Array = []
	for p in Store.projects():
		ids.append(str(p.get("id", "")))
	for del_id in ids:
		Store.delete_project(del_id)
	var fallback := Store.active_project()
	var bad_active := fallback.is_empty()
	Store.apply_restore({"projects": snap, "apply_settings": false}, "replace")
	if bad_active:
		return "FAIL: deleting last project left active_project empty"

	# Bug 15: SwitchGlyph does not use _process polling
	var cb := CheckButton.new()
	SwitchGlyph.attach(cb)
	add_child(cb)
	await get_tree().process_frame
	var glyph := cb.get_node_or_null("SwitchGlyph")
	var polling := glyph != null and glyph.is_processing()
	cb.queue_free()
	if polling:
		return "FAIL: SwitchGlyph is still polling _process"

	# Bug 18: WIDGET_SHIPPED is true
	if not AppInfo.WIDGET_SHIPPED:
		return "FAIL: WIDGET_SHIPPED is still false"

	return "PASS"
