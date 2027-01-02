extends Page
## Which version this is, whether there is a newer one, and the way to it.

const LEFT := 180.0
const WIDE := 1240.0
const LOW := 884.0                    ## where the choices end

var _list: Choices
var _doing: Array[String] = []
var _big: Words
var _small: Words
var _notes: Words
var _bar: Control
var _went := false                    ## the new version was asked for on this page and nobody has left since: it is taken as soon as it is here


func _init() -> void:
	super()
	name = "Update"


func _ready() -> void:
	paper("ui.update.head")
	_big = Words.make("", 36, "strong", "ink", WIDE)
	_big.position = Vector2(LEFT, 212)
	_small = Words.make("", 23, "text", "faint", WIDE)
	_notes = Words.make("", 25, "text", "ink", WIDE)
	_bar = Control.new()
	_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bar.draw.connect(_draw_bar)
	_list = Choices.new(4)
	_list.picked.connect(_on_pick)
	for c: Control in [_big, _small, _notes, _bar, _list]:
		leaf.add_child(c)
	foot([["menu", "ui.foot.back"]])
	var said := Words.make("ui.update.says", 21, "text", "faint").fit(1000)
	said.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	said.size.x = 1000
	said.position = Vector2(450, 912)
	leaf.add_child(said)
	add_to_group("inked")
	Updates.changed.connect(_show)
	_show()
	if Updates.now in [Updates.Now.QUIET, Updates.Now.NEWEST, Updates.Now.FAILED] and not Updates.found:
		Updates.ask()


func refresh() -> void:
	_show.call_deferred()


func _show() -> void:
	var n := Updates.now
	var f := Updates.found
	var v := {v = f.get("version", Updates.version())}
	var mb := ceili(f.get("size", 0) / 1e6)
	var doing: Array[String] = []
	_small.args = {}
	match n:
		Updates.Now.QUIET, Updates.Now.ASKING: _big.key = "ui.update.asking"
		Updates.Now.NEWEST:
			_big.key = "ui.update.newest"
			doing = ["again"]
		Updates.Now.FOUND:
			_big.key = "ui.update.found"
			doing = ["now", "later", "page"]
			if Updates.place == "" or mb == 0:
				doing = ["page", "later"]
		Updates.Now.LOADING:
			_big.key = "ui.update.loading"
			doing = ["stop"]
		Updates.Now.PROVING: _big.key = "ui.update.proving"
		Updates.Now.READY:
			_big.key = "ui.update.ready"
			doing = ["take"]
		Updates.Now.GOING: _big.key = "ui.update.going"
		Updates.Now.FAILED:
			_big.key = "ui.update.failed"
			doing = ["retry" if f else "again", "page"]
	_big.args = v
	if n == Updates.Now.FAILED:
		_small.args = {n = mb * 2}
		_small.key = "ui.update.why." + Updates.why
	elif n == Updates.Now.LOADING:
		_say_progress()
	elif f:
		_small.key = ""
		_small.text = "  ·  ".join([Text.t("ui.update.have", {v = Updates.version()}), "%d MB" % mb, str(f.get("date", ""))].filter(func(s: String) -> bool: return s != "" and s != "0 MB"))
	else:
		_small.key = "" if n == Updates.Now.NEWEST else "ui.update.have"
		_small.text = Text.t("ui.update.have", {v = Updates.version()}) if _small.key else ""
		_small.args = {v = Updates.version()}
	_notes.key = ""
	_notes.visible = f.size() > 0 and n in [Updates.Now.FOUND, Updates.Now.LOADING, Updates.Now.READY, Updates.Now.PROVING]
	doing.append("auto")
	if n == Updates.Now.GOING:
		doing = []
	if doing != _doing or n == Updates.Now.FOUND:
		_doing = doing
		_list.clear()
		for d in _doing:
			_list.add("ui.update.do." + (d if d != "auto" else "auto.on" if Save.prefs.updates else "auto.off"), 28)
	_lay.call_deferred()
	if n == Updates.Now.READY and _went:
		_take.call_deferred()


func _lay() -> void:
	_list.reset_size()
	_list.position = Vector2(LEFT - Choice.LEAD, LOW - _list.get_combined_minimum_size().y)
	_small.position = Vector2(LEFT, _big.position.y + high(_big) + 6)
	var y := _small.position.y + high(_small)
	_bar.position = Vector2(LEFT, y + 16)
	_bar.visible = Updates.now == Updates.Now.LOADING
	_bar.queue_redraw()
	if _notes.visible:
		_notes.position = Vector2(LEFT, y + 46)
		_notes.text = notes(Updates.found.get("notes", {}))
		_notes.points = 25
		while high(_notes) > _list.position.y - _notes.position.y - 16.0 and _notes.points > 12.0:
			_notes.points -= 1.0
			_notes.text = notes(Updates.found.get("notes", {}))
		_notes.reset_size()


## How tall a text is. The label itself only knows after the next picture.
static func high(w: Words) -> float:
	if w.text == "":
		return 0.0
	var lines := w.get_line_count()
	return lines * w.get_line_height() + (lines - 1) * w.label_settings.line_spacing


## What is new, in the language of the game; in the other one rather than not at all.
static func notes(all: Dictionary) -> String:
	var s: Variant = all.get(Text.lang, all.get("en", ""))
	return (s as String).strip_edges() if s is String else ""


func _say_progress() -> void:
	_small.key = ""
	_small.text = Text.t("ui.update.sofar", {n = floori(Updates.have / 1e6), of = ceili(Updates.found.size / 1e6)})


func _process(_delta: float) -> void:
	if Updates.now == Updates.Now.LOADING:
		_say_progress()
		_bar.queue_redraw()


func _draw_bar() -> void:
	if Updates.now != Updates.Now.LOADING:
		return
	var k := clampf(float(Updates.have) / maxf(Updates.found.size, 1.0), 0.0, 1.0)
	Ink.line(_bar, Vector2.ZERO, Vector2(WIDE, 0), 1.2, Color(Ink.INK, 0.4))
	if k > 0.0:
		Ink.line(_bar, Vector2.ZERO, Vector2(WIDE * k, 0), 4.0, Ink.INK, 0.3)
	Ink.fill(_bar, Ink.oval(Vector2(WIDE * k, 0), Vector2(5, 11)), Ink.INK)


func _on_pick(i: int) -> void:
	match _doing[i]:
		"now", "retry":
			_went = true
			Updates.load_it()
		"again": Updates.ask()
		"later": back()
		"page": OS.shell_open(Updates.HOME + "latest")
		"stop":
			_went = false
			Updates.stop()
		"take": _take()
		"auto":
			Save.prefs.updates = not Save.prefs.updates
			asked.emit("prefs", "updates")
			_list.lines[i].words.key = "ui.update.do.auto.on" if Save.prefs.updates else "ui.update.do.auto.off"
			_list.lines[i].refresh()


func _take() -> void:
	_went = false
	if await Updates.take():
		asked.emit("quit", "")


func move(by: Vector2i) -> void:
	if by.y != 0 and _list.lines:
		_list.move(by.y)


func accept() -> void:
	_list.accept()


func back() -> void:
	if Updates.now != Updates.Now.GOING:
		super()
