extends Node
## Loads every script and shader of the game and says which ones are broken.   tools/dev.sh check
## On a Mac pow() of anything below zero is not a number, which shows as black or white specks that nobody sees here: every base has to be
## something that plainly cannot be negative, such as sat(x), max(x, 0.0), abs(x) or 1.0 - sat(x).

const NEVER_NEGATIVE: Array[String] = ["sat", "abs", "length", "distance", "exp", "exp2", "fract", "smoothstep", "texture", "textureLod"]


func _ready() -> void:
	var bad := 0
	var n := 0
	for folder in ["core", "creatures", "worlds", "text", "tools", "tests"]:
		for path in walk("res://" + folder, ".gd"):
			n += 1
			var s: Variant = load(path)
			if s == null or (s is GDScript and not s.can_instantiate()):
				print("does not load: ", path)
				bad += 1
	var shaders := walk("res://shaders", ".gdshader")
	var ear := Ear.new()
	OS.add_logger(ear)
	for path in shaders:
		ear.heard = 0
		var s: Shader = load(path)
		if s:
			s.get_shader_uniform_list()    # makes the engine read it
		if s == null or ear.heard > 0:
			print("does not compile: ", path)
			bad += 1
	OS.remove_logger(ear)
	for path in shaders + walk("res://shaders", ".gdshaderinc"):
		bad += _powers(path)
	bad += _numbers() + _needs()
	print("%d scripts, %d shaders, %d broken" % [n, shaders.size(), bad])
	get_tree().quit(1 if bad else 0)


## The numbers by which one shader is told what to be have to be the same in the shader and in the script that says them.
func _numbers() -> int:
	var bad := 0
	var mats: Dictionary = (load("res://core/mats.gd") as GDScript).get_script_constant_map()
	var small := {}
	for i in Life.SMALL.size():
		small[Life.SMALL[i].to_upper()] = i
	var constant := RegEx.create_from_string("(?m)^const int ([A-Z]+) = (\\d+);")
	for pair: Array in [["res://shaders/lib/solid.gdshaderinc", mats], ["res://shaders/life_small.gdshader", small]]:
		for m in constant.search_all(FileAccess.get_file_as_string(pair[0])):
			if pair[1].get(m.get_string(1), -1) != m.get_string(2).to_int():
				print("%s: %s is another number in the script" % [pair[0], m.get_string(1)])
				bad += 1
	return bad


## Whatever Kiln is to have made has to be there.
func _needs() -> int:
	var bad := 0
	var worlds := {}
	for p in Needs.PAIRS:
		for w: String in p[4].split(" "):
			worlds[w] = true
		if not p[0] in Kiln.APART and not ResourceLoader.exists("res://shaders/%s.gdshader" % p[0]):
			print("core/needs.gd: no shader ", p[0])
			bad += 1
	for w: String in Game.WORLDS + ["mote"]:
		if not worlds.has(w):
			print("core/needs.gd: nothing for ", w)
			bad += 1
	return bad


## How many pow() in this file have a base that might be negative.
func _powers(path: String) -> int:
	var bad := 0
	var call_ := RegEx.create_from_string("\\bpow\\(")
	var n := 0
	for line in FileAccess.get_file_as_string(path).split("\n"):
		n += 1
		var code := line.get_slice("//", 0)
		for m in call_.search_all(code):
			var a := _arguments(code, m.get_end() - 1)
			if a.is_empty() or not _plain(a[0].strip_edges()):
				print("%s:%d: pow() of something that may be negative: %s" % [path, n, a[0] if a.size() else line])
				bad += 1
	return bad


func _plain(base: String) -> bool:
	if base.is_valid_float():
		return base.to_float() >= 0.0
	if base.begins_with("1.0 - "):
		var rest := base.substr(6)
		return ["sat(", "clamp(", "smoothstep("].any(func(f: String) -> bool: return rest.begins_with(f)) and _closes_at_end(rest)
	var name_ := base.get_slice("(", 0)
	if not base.contains("(") or not name_.is_valid_identifier() or not _closes_at_end(base):
		return false
	if name_ in NEVER_NEGATIVE or name_.begins_with("hash"):
		return true
	var a := _arguments(base, name_.length())
	if name_ == "max":
		return a.any(_not_below_zero)
	return name_ == "clamp" and _not_below_zero(a[1])


func _not_below_zero(s: String) -> bool:
	var t := s.strip_edges().trim_prefix("vec3(").trim_suffix(")")
	return t.is_valid_float() and t.to_float() >= 0.0


func _closes_at_end(s: String) -> bool:
	var deep := 0
	for i in s.length():
		if s[i] == "(":
			deep += 1
		elif s[i] == ")":
			deep -= 1
			if deep == 0:
				return i == s.length() - 1
	return false


## The arguments of the call whose bracket opens at `from`.
func _arguments(s: String, from: int) -> Array[String]:
	var out: Array[String] = []
	var deep := 0
	var begin := from + 1
	for i in range(from, s.length()):
		if s[i] == "(":
			deep += 1
		elif s[i] == ")":
			deep -= 1
		if (deep == 1 and s[i] == ",") or deep == 0:
			out.append(s.substr(begin, i - begin))
			begin = i + 1
		if deep == 0:
			return out
	return []


class Ear extends Logger:
	var heard := 0

	func _log_error(_function: String, _file: String, _line: int, _code: String, _why: String, _editor: bool, kind: int, _trace: Array[ScriptBacktrace]) -> void:
		if kind == Logger.ERROR_TYPE_SHADER:
			heard += 1


static func walk(dir: String, end := ".gd") -> Array[String]:
	var out: Array[String] = []
	if not DirAccess.dir_exists_absolute(dir):
		return out
	for f in DirAccess.get_files_at(dir):
		if f.ends_with(end):
			out.append(dir.path_join(f))
	for d in DirAccess.get_directories_at(dir):
		out.append_array(walk(dir.path_join(d), end))
	return out
