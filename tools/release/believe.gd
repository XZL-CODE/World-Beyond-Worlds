extends Node
## The last question before a release is published: would the game believe it?
##   godot --headless --path . res://tools/release/believe.tscn -- OUT/latest.json ; echo $?      0 if it would

func _ready() -> void:
	var text := FileAccess.get_file_as_string(OS.get_cmdline_user_args()[0])
	if OS.has_environment("OTHER_KEY"):                 # to try the steps without the author's key
		Updates.key = OS.get_environment("OTHER_KEY")
	var wrong := 0
	for system: String in ["macos-arm64", "windows-x86_64"]:
		Updates.system = system
		var m: Dictionary = Updates.read(text)
		var fine: bool = m.get("version") == Updates.version() and m.get("url", "") != "" and m.notes.has("zh") and m.notes.has("en")
		print("%s: %s" % [system, "believed, version %s, %d bytes" % [m.version, m.size] if fine else "NOT BELIEVED: signed with another key, changed, or incomplete"])
		wrong += 0 if fine else 1
	get_tree().quit(1 if wrong else 0)
