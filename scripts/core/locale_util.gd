class_name LocaleUtil
extends RefCounted

const SUPPORTED := ["en", "ja", "de", "zh_Hant", "ko", "sv", "da", "nb", "nl", "es_ES", "es_MX"]
const LATAM_ES := [
	"mx", "419", "ar", "bo", "cl", "co", "cr", "cu", "do", "ec",
	"gt", "hn", "ni", "pa", "pe", "pr", "py", "sv", "us", "uy", "ve",
]
const _TWENTY_FOUR_HOUR := ["ja", "de", "zh_Hant", "ko", "sv", "da", "nb", "nl", "es_ES"]


static func resolve(raw_locale: String) -> String:
	var cleaned := raw_locale.strip_edges()
	var at_idx := cleaned.find("@")
	if at_idx >= 0:
		cleaned = cleaned.substr(0, at_idx)
	var dot_idx := cleaned.find(".")
	if dot_idx >= 0:
		cleaned = cleaned.substr(0, dot_idx)
	cleaned = cleaned.replace("-", "_")
	if cleaned == "":
		return "en"
	var parts := cleaned.split("_", false)
	if parts.is_empty():
		return "en"
	var lang := parts[0].to_lower()
	match lang:
		"ja":
			return "ja"
		"de":
			return "de"
		"ko":
			return "ko"
		"sv":
			return "sv"
		"da":
			return "da"
		"nb", "no":
			return "nb"
		"nl":
			return "nl"
		"zh":
			for i in range(1, parts.size()):
				var tok := parts[i].to_lower()
				if tok == "hant" or tok == "tw" or tok == "hk" or tok == "mo":
					return "zh_Hant"
			return "en"
		"es":
			for i in range(1, parts.size()):
				var region := parts[i].to_lower()
				if LATAM_ES.has(region):
					return "es_MX"
			return "es_ES"
		"en":
			return "en"
	return "en"


static func apply_system_locale() -> String:
	var resolved := resolve(OS.get_locale())
	TranslationServer.set_locale(resolved)
	return resolved


static func current_locale() -> String:
	return resolve(TranslationServer.get_locale())


static func uses_24h(locale: String = "") -> bool:
	var target := resolve(locale) if locale != "" else current_locale()
	return _TWENTY_FOUR_HOUR.has(target)
