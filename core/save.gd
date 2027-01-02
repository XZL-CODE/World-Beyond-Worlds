extends Node
## Autoload "Save". One journey and one set of preferences, as readable JSON in user://.
## Tests and tools never touch those files: what they save is kept in memory and gone when they end.

signal failed                        ## something could not be written: the disk is full, most likely

const JOURNEY := "user://journey.json"
const PREFS := "user://prefs.json"
const VERSION := 1

## Preferences and what they start as.
var prefs := {
	lang = "", music = 0.8, effects = 0.9, sensitivity = 1.0, invert = false, quality = "auto", fps = 60, fullscreen = true,
	readout = false, calm = false, text_size = 1.0,
	small_map = "br",                    # which corner: br bl tr tl, or off
	small_map_size = "m", small_map_north = false,
	updates = true,                      # look for a new version once a day,
	updates_at = 0,                      # when that was last done, in seconds since 1970,
	updates_found = "",                  # and the newer version there was
	guided = false,                      # the page "How to play" has been open
}

var _apart := false                  # a test or a tool is running
var _pockets := {}                   # path -> what would have been written there


func _init() -> void:
	for a in OS.get_cmdline_args():
		if a.begins_with("res://tests/") or a.begins_with("res://tools/"):
			_apart = true
	var d := _read(PREFS)
	for k: String in d:
		if prefs.has(k) and typeof(d[k]) == typeof(prefs[k]) or (prefs.get(k) is int and d[k] is float):
			prefs[k] = int(d[k]) if prefs[k] is int else d[k]


func has_journey() -> bool:
	return _pockets.has(JOURNEY) if _apart else FileAccess.file_exists(JOURNEY)


func write_journey(d: Dictionary) -> void:
	d.version = VERSION
	_write(JOURNEY, d)


func read_journey() -> Dictionary:
	return _read(JOURNEY)


func forget_journey() -> void:
	_pockets.erase(JOURNEY)
	if not _apart and has_journey():
		DirAccess.remove_absolute(JOURNEY)


func write_prefs() -> void:
	_write(PREFS, prefs)


## Written next to the old file and moved over it once it is whole, so neither a crash nor a full disk ever leaves half a save.
func _write(path: String, d: Dictionary) -> void:
	var text := JSON.stringify(d, "\t")
	if _apart:
		_pockets[path] = text
		return
	var f := FileAccess.open(path + ".new", FileAccess.WRITE)
	if f:
		f.store_string(text)
		f.close()
	if f == null or FileAccess.get_file_as_string(path + ".new") != text:
		push_warning("cannot write " + path)
		failed.emit()
		return
	if FileAccess.file_exists(path):
		DirAccess.copy_absolute(path, path + ".old")
	DirAccess.rename_absolute(path + ".new", path)


func _read(path: String) -> Dictionary:
	if _apart:
		return JSON.parse_string(_pockets[path]) if _pockets.has(path) else {}
	for p: String in [path, path + ".old"]:
		if FileAccess.file_exists(p):
			var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(p))
			if d is Dictionary:
				return d
	return {}
