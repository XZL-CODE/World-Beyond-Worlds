extends Page
## Every preference on one page. Each change is kept and takes effect at once.

var ROWS: Array[Array] = [
	["lang", ["zh", "en"]],
	["text_size", [0.9, 1.0, 1.15, 1.3]],
	["music", []],
	["effects", []],
	["sensitivity", []],
	["invert", [false, true]],
	["quality", ["auto", "low", "medium", "high"]],
	["fps", [60, 120, 0]],
	["fullscreen", [false, true]],
	["calm", [false, true]],
	["readout", [false, true]],
	["small_map", ["page"]],             # these two lead to pages of their own
	["version", ["page"]],
]
const RANGE := {music = Vector2(0, 1), effects = Vector2(0, 1), sensitivity = Vector2(0.3, 2.0)}
const TOP := 206.0
const STEP := 51.0
const RIGHT := 800.0
const LONG := 420.0
const PAGES := {version = "update", small_map = "corner"}

static var _left_by := ""              ## the row that led to another page: whoever comes back stands there again

var _at := 0
var _names: Array[Words] = []
var _values: Array[Words] = []
var _note: Words
var _marks: Control
var _pulling := -1


func _init() -> void:
	super()
	name = "Settings"


func _ready() -> void:
	paper(_heading())
	for i in ROWS.size():
		if _leads(i) and ROWS[i][0] == _left_by:
			_at = i
			_left_by = ""
	_marks = Control.new()
	_marks.size = LEAF
	_marks.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_marks.draw.connect(_draw_marks)
	leaf.add_child(_marks)
	for i in ROWS.size():
		var n := Words.make("ui.set." + ROWS[i][0], 28)
		n.position = Vector2(180, TOP + i * STEP)
		leaf.add_child(n)
		_names.append(n)
		var v := Words.make("", 28, "strong")
		v.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		leaf.add_child(v)
		_values.append(v)
	_note = Words.make("", 22, "soft", "faint", 1070)
	_note.position = Vector2(180, TOP + ROWS.size() * STEP + 2)
	leaf.add_child(_note)
	foot([["menu", "ui.foot.back"]])
	add_to_group("inked")
	_show()


func _heading() -> String:
	return "ui.menu.settings"


## Does this row lead to a page of its own?
func _leads(i: int) -> bool:
	return ROWS[i][1] == ["page"]


func refresh() -> void:
	_show.call_deferred()


func _show() -> void:
	for i in ROWS.size():
		var id: String = ROWS[i][0]
		var v := _values[i]
		if _leads(i):
			if id == "version":
				v.say(Updates.version() if Updates.found.is_empty() else "%s → %s" % [Updates.version(), Updates.found.version])
			else:
				v.key = "ui.set.%s.%s" % [id, Save.prefs[id]]
			v.position = Vector2(RIGHT, TOP + i * STEP)
			v.size.x = LONG
			continue
		var now: Variant = Save.prefs[id] if id != "lang" else Text.lang
		if (ROWS[i][1] as Array).is_empty():
			v.say("%d" % roundi(now * 100.0))
			v.position = Vector2(RIGHT + LONG - 60 + 78, TOP + i * STEP)
			v.size.x = 60
		else:
			var word := "ui.set.%s.%s" % [id, now]
			if now is bool:
				word = "ui.set.on" if now else "ui.set.off"
			elif id == "text_size":
				word = "ui.set.text_size.%d" % roundi(now * 100.0)
			v.key = word
			v.position = Vector2(RIGHT, TOP + i * STEP)
			v.size.x = LONG
	var hint := "ui.set.%s.note" % ROWS[_at][0]
	_note.key = hint if Text.has(hint) else ""
	_note.text = Text.t(hint) if Text.has(hint) else ""
	_marks.queue_redraw()


func _draw_marks() -> void:
	for i in ROWS.size():
		var y := TOP + i * STEP + Ink.size(28) * 0.72
		var on := i == _at
		Ink.line(_marks, Vector2(180, TOP + (i + 1) * STEP - 8), Vector2(1250, TOP + (i + 1) * STEP - 8), 0.9, Color(Ink.INK, 0.16))
		if on:
			Ink.fill(_marks, Ink.diamond(Vector2(158, y), 6.5), Ink.SEAL)
		if (ROWS[i][1] as Array).is_empty():
			var a := Vector2(RIGHT + 6, y)
			var b := Vector2(RIGHT + LONG - 46, y)
			var r: Vector2 = RANGE[ROWS[i][0]]
			var k := inverse_lerp(r.x, r.y, Save.prefs[ROWS[i][0]])
			Ink.line(_marks, a, b, 1.2, Color(Ink.INK, 0.4))
			Ink.line(_marks, a, a.lerp(b, k), 4.0, Ink.INK, 0.3)
			Ink.fill(_marks, Ink.oval(a.lerp(b, k), Vector2(5, 11)), Ink.INK)
		else:
			for s: float in [-1.0, 1.0] if not _leads(i) else [1.0]:
				var c := Vector2(RIGHT + 6 if s < 0 else RIGHT + LONG - 6, y)
				Ink.stroke(_marks, PackedVector2Array([c + Vector2(-s * 5, -8), c + Vector2(s * 4, 0), c + Vector2(-s * 5, 8)]), 2.2, Color(Ink.INK, 0.9 if on else 0.4))


func _change(i: int, by: int) -> void:
	var id: String = ROWS[i][0]
	var many: Array = ROWS[i][1]
	if _leads(i):
		_left_by = id
		asked.emit("open", PAGES[id])
		return
	if many.is_empty():
		var r: Vector2 = RANGE[id]
		_set_to(id, clampf(snappedf(Save.prefs[id] + by * 0.1, 0.1), r.x, r.y))
	else:
		var now: Variant = Save.prefs[id] if id != "lang" else Text.lang
		var k := 0
		for j in many.size():
			if many[j] is float and is_equal_approx(many[j], now) or not many[j] is float and many[j] == now:
				k = j
		_set_to(id, many[posmod(k + by, many.size())])


func _set_to(id: String, v: Variant) -> void:
	if Save.prefs[id] is String or typeof(Save.prefs[id]) != TYPE_FLOAT or not is_equal_approx(Save.prefs[id], v):
		Save.prefs[id] = v
		asked.emit("prefs", id)
		Sound.play("ui_move")
	_show()


func move(by: Vector2i) -> void:
	if by.y != 0:
		_at = posmod(_at + by.y, ROWS.size())
		Sound.play("ui_move")
		_show()
	if by.x != 0 and (not _leads(_at) or by.x > 0):
		_change(_at, by.x)


func accept() -> void:
	if not (ROWS[_at][1] as Array).is_empty():
		_change(_at, 1)


func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouse:
		var p: Vector2 = e.position - leaf.position
		var i := int((p.y - TOP + 8) / STEP)
		var row := i if p.y > TOP - 8 and i < ROWS.size() and p.x > 140 and p.x < 1270 else -1
		if e is InputEventMouseMotion:
			if _pulling >= 0:
				_pull(p.x)
			elif row >= 0 and row != _at:
				_at = row
				_show()
		elif e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
			if not e.pressed:
				_pulling = -1
			elif row >= 0:
				_at = row
				if (ROWS[row][1] as Array).is_empty():
					if p.x > RIGHT - 20:
						_pulling = row
						_pull(p.x)
				else:
					_change(row, -1 if p.x > RIGHT - 20 and p.x < RIGHT + LONG * 0.4 else 1)


func _pull(x: float) -> void:
	var id: String = ROWS[_pulling][0]
	var r: Vector2 = RANGE[id]
	_set_to(id, snappedf(lerpf(r.x, r.y, clampf(inverse_lerp(RIGHT + 6, RIGHT + LONG - 46, x), 0.0, 1.0)), 0.05))
