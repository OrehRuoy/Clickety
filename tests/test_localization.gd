extends Control


func _ready() -> void:
	var message := _run()
	print(message)
	if DisplayServer.get_name() == "headless":
		get_tree().quit(0 if message == "PASS" else 1)


func _run() -> String:
	var previous := TranslationServer.get_locale()
	var cases := {
		"en": "en",
		"en_US": "en",
		"en-GB": "en",
		"ja": "ja",
		"ja_JP": "ja",
		"de_DE": "de",
		"de-AT": "de",
		"zh_Hant": "zh_Hant",
		"zh-Hant": "zh_Hant",
		"zh_TW": "zh_Hant",
		"zh-HK": "zh_Hant",
		"zh_MO": "zh_Hant",
		"zh_CN": "en",
		"zh-Hans": "en",
		"ko_KR": "ko",
		"sv_SE": "sv",
		"da_DK": "da",
		"nb_NO": "nb",
		"no_NO": "nb",
		"no": "nb",
		"nl_NL": "nl",
		"es_ES": "es_ES",
		"es": "es_ES",
		"es_MX": "es_MX",
		"es-MX": "es_MX",
		"es-419": "es_MX",
		"es_AR": "es_MX",
		"es_CO": "es_MX",
		"ru_RU": "en",
		"fr_FR": "en",
		"": "en",
	}
	for raw in cases:
		var got := LocaleUtil.resolve(str(raw))
		var want := str(cases[raw])
		if got != want:
			return "FAIL: resolve(%s) got %s want %s" % [raw, got, want]

	if LocaleUtil.uses_24h("en") or LocaleUtil.uses_24h("es_MX"):
		return "FAIL: en/es_MX should use 12h clock"
	for loc_24 in ["ja", "de", "zh_Hant", "ko", "sv", "da", "nb", "nl", "es_ES"]:
		if not LocaleUtil.uses_24h(loc_24):
			return "FAIL: %s should use 24h clock" % loc_24

	var loaded := TranslationServer.get_loaded_locales()
	for loc in LocaleUtil.SUPPORTED:
		if not loaded.has(loc):
			TranslationServer.set_locale(previous)
			return "FAIL: locale not loaded in TranslationServer: %s (loaded=%s)" % [loc, str(loaded)]
		TranslationServer.set_locale(loc)
		var back := str(TranslationServer.translate("Back"))
		var settings := str(TranslationServer.translate("Settings"))
		var fmt := str(TranslationServer.translate("%s is at row %d. A few rows tonight?")) % ["Hat", 12]
		if back == "" or settings == "" or not fmt.contains("Hat") or not fmt.contains("12"):
			TranslationServer.set_locale(previous)
			return "FAIL: bad translation for %s (%s / %s / %s)" % [loc, back, settings, fmt]
		if loc != "en" and settings == "Settings":
			TranslationServer.set_locale(previous)
			return "FAIL: Settings stayed English for %s" % loc

	TranslationServer.set_locale("es_ES")
	var es_crochet := str(TranslationServer.translate("Crochet"))
	TranslationServer.set_locale("es_MX")
	var mx_crochet := str(TranslationServer.translate("Crochet"))
	TranslationServer.set_locale(previous)
	if es_crochet != "Ganchillo" or mx_crochet != "Crochet":
		return "FAIL: Spanish variants not distinct (es_ES=%s es_MX=%s)" % [es_crochet, mx_crochet]
	return "PASS"
