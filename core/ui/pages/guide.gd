extends Page
## What this game is, on one page: three pictures and three sentences. It opens by itself once, before the first journey, while the
## world behind it is got ready, see Ui.before_setting_out(); any key goes on from there.

const PICTURES := 3
const WIDE := 412.0
const TALL := 480.0
const GAP := 32.0
const TOP := 214.0

var _first := false                   ## it lies between the title and the first picture of the journey
var _gone := false
var _open_for := 0.0
var _far: Words                       ## how much of the world is there


func _init() -> void:
	super()
	name = "Guide"


func _ready() -> void:
	_first = Ui.setting_out
	paper("ui.menu.guide")
	var said: Array[Words] = []
	for i in PICTURES:
		var x := 150.0 + i * (WIDE + GAP)
		var at := Rect2(x, TOP, WIDE, TALL)
		var p := TextureRect.new()
		p.texture = load("res://art/guide/%d.webp" % (i + 1))
		p.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		p.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		p.mouse_filter = Control.MOUSE_FILTER_IGNORE
		p.position = at.position
		p.size = at.size
		leaf.add_child(p)
		var w := Words.make("ui.guide.%d" % (i + 1), 25, "text", "ink", WIDE)
		w.position = Vector2(x, TOP + TALL + 18.0)
		leaf.add_child(w)
		said.append(w)
	# large letters: they must not reach the small line below, and all three are written alike. A label does not know its height yet
	var line := 1.68 if Text.lang == "zh" else 1.48
	while said[0].points > 16.0 and said.any(func(w: Words) -> bool: return (w.text.count("\n") + 1) * Ink.size(w.points) * line > 128.0):
		for w in said:
			w.points -= 1.0
	_more()
	if not _first:
		foot([["menu", "ui.foot.back"]])
		return
	foot([["jump", "ui.foot.begin"]])
	_far = Words.make("ui.waiting.1", 21, "text", "faint", 600)
	_far.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_far.position = Vector2(850, 912)
	leaf.add_child(_far)
	_tell()


## The small line below them, with the key in it.
func _more() -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	row.add_child(Words.make("ui.guide.more", 22).fit(980))
	row.add_child(KeyCap.make("guide", 32))
	row.add_child(Words.make("ui.guide.way", 22).fit(230))
	row.position = Vector2(150, 846)
	leaf.add_child(row)


func _tell() -> void:
	_far.visible = Main.it != null and Main.it.progress < 1.0
	if _far.visible:
		var n := floori(clampf(Main.it.progress, 0.0, 1.0) * 100.0)
		if _far.args.get("n") != n:
			_far.args = {n = n}


func _process(delta: float) -> void:
	_open_for += delta
	if _first:
		_tell()


## Any key, button or click goes on, but not the second click of whoever clicked twice on "New journey".
func _input(e: InputEvent) -> void:
	if not _first or not e.is_pressed() or e.is_echo() or _open_for < 0.6:
		return
	if e is InputEventKey and (e.meta_pressed or e.keycode in [KEY_SHIFT, KEY_CTRL, KEY_ALT, KEY_META, KEY_CAPSLOCK]):
		return
	if e is InputEventMouseButton and e.button_index > MOUSE_BUTTON_MIDDLE:
		return                              # the wheel
	if e is InputEventKey or e is InputEventMouseButton or e is InputEventJoypadButton:
		back()


func accept() -> void:
	if not _first:
		back()


func back() -> void:
	if _gone or (_first and _open_for < 0.6):
		return
	_gone = true
	super()
