extends Node
## Autoload "Text". Every word the player sees lives in text/<table>.gd as  const LINES = {"key": ["中文", "English"]}
## and is asked for as Text.t("table.key"). Values in braces are filled in: Text.t("ui.level", {n = 3}).

signal changed                       ## the language was switched: refresh what is on screen

const TABLES: Array[String] = ["ui", "story", "isles", "celadon", "sandfall", "clockmoon", "inkcloud", "candlestar", "mote", "home"]

var lang := "zh"
var _all: Dictionary = {}


func _init() -> void:
	for t in TABLES:
		var path := "res://text/%s.gd" % t
		if ResourceLoader.exists(path):
			var lines: Dictionary = load(path).LINES
			for k: String in lines:
				_all[t + "." + k] = lines[k]
	lang = "zh" if OS.get_locale_language() == "zh" else "en"


func t(key: String, args := {}) -> String:
	if not _all.has(key):
		if key != "":
			push_warning("no text for " + key)
		return key
	var s: String = _all[key][0 if lang == "zh" else 1]
	return s.format(_spoken(args)) if args else s


## A value that begins with @ is the key of a text: {name = "@isles.deng.name"} follows the language.
func _spoken(args: Dictionary) -> Dictionary:
	var out := {}
	for k: Variant in args:
		var v: Variant = args[k]
		out[k] = t(v.substr(1)) if v is String and v.begins_with("@") else v
	return out


func has(key: String) -> bool:
	return _all.has(key)


## All keys that start with this, in the order they were written: Text.keys("isles.zhou.") for a whole speech.
func keys(prefix: String) -> Array[String]:
	var out: Array[String] = []
	for k: String in _all:
		if k.begins_with(prefix):
			out.append(k)
	return out


func set_lang(l: String) -> void:
	if l != lang:
		lang = l
		changed.emit()


func all() -> Dictionary:
	return _all
