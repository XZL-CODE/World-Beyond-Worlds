extends Node
## Loads every script of the game and says which ones do not.   tools/dev.sh check


func _ready() -> void:
	var bad := 0
	var n := 0
	for folder in ["core", "creatures", "worlds", "text", "tools", "tests"]:
		for path in walk("res://" + folder):
			n += 1
			var s: Variant = load(path)
			if s == null or (s is GDScript and not s.can_instantiate()):
				print("does not load: ", path)
				bad += 1
	print("%d scripts, %d broken" % [n, bad])
	get_tree().quit(1 if bad else 0)


static func walk(dir: String) -> Array[String]:
	var out: Array[String] = []
	if not DirAccess.dir_exists_absolute(dir):
		return out
	for f in DirAccess.get_files_at(dir):
		if f.ends_with(".gd"):
			out.append(dir.path_join(f))
	for d in DirAccess.get_directories_at(dir):
		out.append_array(walk(dir.path_join(d)))
	return out
