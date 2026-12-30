class_name Waiting
extends Control
## What there is to see while a world is being made: a small lantern on the blank paper and, when it takes longer, how far things are.
## Whoever sets out for the first time finds the keys below, to read meanwhile. On the title page it is one line at the foot.

const LONG := 2.5                     ## seconds before anything is said: most waits are shorter
const KEYS: Array[Array] = [["move", "move"], ["look", "look"], ["jump", "jump"], ["jump", "glide"], ["use", "use"], ["guide", "guide"]]
const WIDE := 380.0                   ## of the line that fills

var _for := 0.0                       ## seconds it has been waited for
var _where := ""                      ## "paper" or "title"
var _keys: Control


func _init() -> void:
	name = "Waiting"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false


func _process(delta: float) -> void:
	var where := ""
	if Main.it and is_instance_valid(Main.it):
		if Ui.page and Ui._stack[-1] == "title":
			where = "title" if Main.it.progress < 1.0 else ""
		elif Ui.page == null and Ui.on_paper() > 0.99 and not Ui.verses.busy:
			where = "paper"
		elif _where == "title" and Main.it.travelling:
			visible = false             # whoever sets out while the title is still waiting has waited already: that goes on on the paper
			return
	if where != _where:
		_for = _for if where == "paper" and _where == "title" and _for > LONG else 0.0
		_where = where
	visible = where != ""
	if not visible:
		return
	_for += delta
	var room := get_viewport_rect().size
	position = Vector2(room.x * 0.5, room.y * 0.5 if where == "paper" else room.y - 104.0)
	var first := where == "paper" and _for > LONG and not Save.has_journey()
	if first and _keys == null:
		_lay_keys()
	if _keys:
		_keys.visible = first
		_keys.modulate.a = move_toward(_keys.modulate.a, 1.0 if first else 0.0, delta * 1.5)
	queue_redraw()


func _draw() -> void:
	var paper := Ui.on_paper()
	var tone := Ink.light.lerp(Ink.INK, paper)
	var late := smoothstep(LONG, LONG + 1.2, _for)
	var y := 0.0
	if _where == "paper":
		y = -230.0 if not Save.has_journey() else -40.0
		Ink.lantern(self, Vector2(0, y), 20.0, 0.5 + 0.4 * sin(_for * 2.0), Color(Ink.INK, smoothstep(0.4, 1.4, _for)))
		y += 84.0
	if late <= 0.0:
		return
	var far := clampf(Main.it.progress, 0.0, 1.0)
	y = _line(Text.t("ui.waiting.1", {n = floori(far * 100.0)}), y, 26.0, tone, late, paper)
	var a := Vector2(-WIDE * 0.5, y - 6.0)
	if paper < 0.5:
		Ink.line(self, a, a + Vector2(WIDE, 0), 8.0, Color(Ink.dark, 0.25 * late), 0.2)
	Ink.line(self, a, a + Vector2(WIDE, 0), 1.6, Color(tone, 0.35 * late))
	if far > 0.0:
		Ink.line(self, a, a + Vector2(WIDE * far, 0), 4.0, Color(Ink.SEAL if paper > 0.5 else Ink.FLAME, late))
	_line(Text.t("ui.waiting.title" if _where == "title" else "ui.waiting.2"), y + 26.0, 21.0, tone, late * 0.85, paper)


## Written across the middle; returns where the next one goes.
func _line(words: String, y: float, points: float, tone: Color, alpha: float, paper: float) -> float:
	var f := Ink.face("text")
	var s := Ink.size(points)
	var at := Vector2(-f.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, s).x * 0.5, y)
	if paper < 1.0:
		for k: Array in [[18, 0.10], [8, 0.22]]:
			draw_string_outline(f, at, words, HORIZONTAL_ALIGNMENT_LEFT, -1, s, k[0], Color(Ink.dark, k[1] * alpha * (1.0 - paper)))
	draw_string(f, at, words, HORIZONTAL_ALIGNMENT_LEFT, -1, s, Color(tone, alpha))
	return y + s * 1.0


func _lay_keys() -> void:
	_keys = Control.new()
	_keys.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_keys.modulate.a = 0.0
	add_child(_keys)
	for i in KEYS.size():
		var y := 20.0 + i * 52.0
		var cap := KeyCap.make(KEYS[i][0], 36.0)
		_keys.add_child(cap)
		cap.resized.connect(func() -> void: cap.position = Vector2(-60.0 - cap.size.x, y - cap.size.y * 0.5))
		cap.position = Vector2(-60.0 - cap.size.x, y - cap.size.y * 0.5)
		var w := Words.make("ui.help." + KEYS[i][1], 25.0)
		w.position = Vector2(-24.0, y - w.get_combined_minimum_size().y * 0.5)
		_keys.add_child(w)
