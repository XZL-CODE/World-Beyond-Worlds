extends Page
## Every control, drawn as key caps for both devices.

## action, the note of how it is pressed ("" for plain), text
const ROWS: Array[Array] = [
	["move", "move"], ["look", "look"], ["jump", "jump"], ["jump", "glide"], ["move", "climb"], ["sprint", "sprint"], ["use", "use"], ["pulse", "pulse"],
	["ability", "ability"], ["guide", "guide"], ["map", "map"], ["boon", "boon"], ["picture", "picture"], ["help", "help"], ["menu", "menu"],
]


func _init() -> void:
	super()
	name = "Help"


func _ready() -> void:
	paper("ui.menu.help")
	var heads := Control.new()
	leaf.add_child(heads)
	for k in 2:
		var h := Words.make(["ui.help.keys", "ui.help.pad"][k], 21, "text", "faint", 360)
		h.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		h.position = Vector2([640, 1090][k] - 180, 186)
		leaf.add_child(h)
	for i in ROWS.size():
		var y := 222.0 + i * 45.5
		var action: String = ROWS[i][0]
		var w := Words.make(_line("ui.help." + ROWS[i][1]), 25)
		w.position = Vector2(152, y)
		leaf.add_child(w)
		_caps(action, "keys", Vector2(640, y + 19))
		_caps(action, "pad", Vector2(1090, y + 19))
		var r := Rule.make(1300, 0.8, Color(Ink.INK, 0.14))
		r.position = Vector2(150, y + 37)
		leaf.add_child(r)
	foot([["menu", "ui.foot.back"]])


## What a key does changes with what has been learned.
func _line(key: String) -> String:
	for a: String in ["leap2", "dash", "gale"]:
		if Game.can(a) and Text.has(key + "." + a):
			return key + "." + a
	return World.winged(key)


func _caps(action: String, device: String, at: Vector2) -> void:
	var row: Array[KeyCap] = [KeyCap.make(action, 35, device)]
	if device == "keys" and action == "pulse":
		row.append(KeyCap.make("click", 35, device))
	if device == "keys" and action == "map":
		row.append(KeyCap.make("Tab", 35, device))
	var wide := 14.0 * (row.size() - 1)
	for c in row:
		wide += c.size.x
	var x := at.x - wide * 0.5
	for c in row:
		c.position = Vector2(x, at.y - c.size.y * 0.5)
		x += c.size.x + 14.0
		leaf.add_child(c)


func accept() -> void:
	back()
