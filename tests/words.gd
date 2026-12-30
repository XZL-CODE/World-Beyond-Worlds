extends Node
## Is everything said, in both languages, in letters the fonts have? And are the journey and the props whole?
##   godot --headless --path . res://tests/words.tscn          exit code 1 when something is wrong

const Check := preload("res://tools/check.gd")

var _wrong := 0


func _ready() -> void:
	_lines()
	_letters()
	_asked_for()
	_journey()
	print("all is well" if _wrong == 0 else "%d things are wrong" % _wrong)
	get_tree().quit(1 if _wrong else 0)


func bad(what: String) -> void:
	_wrong += 1
	print("  ", what)


## Both languages, nothing empty, the same values filled in.
func _lines() -> void:
	var all := Text.all()
	var han := RegEx.create_from_string("[\\x{4e00}-\\x{9fff}]")
	var slot := RegEx.create_from_string("\\{(\\w+)\\}")
	for k: String in all:
		var l: Array = all[k]
		if l.size() != 2 or str(l[0]).strip_edges() == "" or str(l[1]).strip_edges() == "":
			bad("%s: a language is missing" % k)
			continue
		if han.search(l[1]) and not k.ends_with(".sign") and not k.begins_with("ui.title") and not k.begins_with("ui.set.lang") and k != "story.credits.under":
			bad("%s: Chinese letters in the English line: %s" % [k, l[1]])
		var a := slot.search_all(l[0]).map(func(m: RegExMatch) -> String: return m.get_string(1))
		var b := slot.search_all(l[1]).map(func(m: RegExMatch) -> String: return m.get_string(1))
		a.sort()
		b.sort()
		if a != b:
			bad("%s: the two lines fill in different things: %s and %s" % [k, a, b])
	print("%d lines" % all.size())


## Every letter can be drawn.
func _letters() -> void:
	var text := Ink.face("text")
	var missing: Dictionary = {}
	for k: String in Text.all():
		for s: String in Text.all()[k]:
			for c in s:
				if c != "\n" and not _drawn(text, c.unicode_at(0)):
					missing[c] = missing.get(c, k)
	for c: String in missing:
		bad("no letter for %s (in %s): run tools/bake/fonts.py" % [c, missing[c]])


static func _drawn(f: Font, c: int) -> bool:
	if f.has_char(c):
		return true
	for g in f.fallbacks:
		if g and _drawn(g, c):
			return true
	return f is FontVariation and f.base_font != null and _drawn(f.base_font, c)


## Every key written out in the scripts exists; what gets a number or a name put after it has lines that begin so.
## What stands after "story", is a note in the book of the journey and no text.
func _asked_for() -> void:
	var tables := "|".join(Text.TABLES)
	var key := RegEx.create_from_string("\"((?:%s)\\.[a-z0-9_.]+)\"" % tables)
	var remark := RegEx.create_from_string("(?m)##.*$")
	var n := 0
	for folder in ["core", "worlds", "creatures"]:
		for path in Check.walk("res://" + folder):
			var code := remark.sub(FileAccess.get_file_as_string(path), "", true)
			for m in key.search_all(code):
				var k := m.get_string(1)
				var before := code.substr(maxi(0, m.get_start() - 12), mini(12, m.get_start())).strip_edges()
				if before.ends_with("\"story\",") or before.ends_with("begins_with("):
					continue
				n += 1
				if k.ends_with("."):
					# may be put together with an id later on
					if Text.keys(k).is_empty():
						bad("%s asks for %s..., and there is none" % [path, k])
				elif not Text.has(k) and Text.keys(k + ".").is_empty():
					bad("%s asks for %s" % [path, k])
	print("%d keys asked for" % n)


## What is written down comes back the same.
func _journey() -> void:
	var had := Save.read_journey()
	Game.fresh()
	Game.gain(700)
	Game.add_boon("leap")
	Game.learn("glide")
	Game.note("lamp", "village", Vector3(1, 2, 3))
	Game.burns(Vector3(1, 2, 3))
	Game.take("lens", 2)
	Game.lamp = "village"
	Game.store()
	var before := {}
	for k in Game.KEPT:
		before[k] = JSON.stringify(Game.get(k), "", true)
	Game.fresh()
	Game.recall()
	for k in Game.KEPT:
		# numbers come back from the file with a point; that is all that may differ
		if JSON.stringify(Game.get(k), "", true).replace(".0", "") != before[k].replace(".0", ""):
			bad("the journey forgets %s: %s became %s" % [k, before[k], JSON.stringify(Game.get(k), "", true)])
	Game.enter_mote("jar", "bottle", [1.0, 2.0, 3.0, 0.5])
	Game.finish_mote()
	Game.deeper("shell")
	Game.finish_mote()
	Game.store()
	if Save.read_journey().world != "isles":
		bad("a journey saved inside a mote opens in the mote")
	Game.leave_mote()
	if Game.world != "isles" or Game.depth != 2 or not Game.has("keep", "jar") or Game.lamp != "village":
		bad("coming out of a mote one is somewhere else")
	Game.fresh()
	if had.is_empty():
		Save.forget_journey()
	else:
		Save.write_journey(had)
