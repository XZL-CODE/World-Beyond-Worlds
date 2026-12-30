class_name Choice
extends Control
## One line that can be chosen: a brush stroke runs under it and a small vermilion mark stands before it.

signal picked
signal hovered

const LEAD := 30.0

var words: Words
var live := true: set = _set_live
var chosen := false: set = _set_chosen

var _stroke := 0.0


static func make(key: String, points := 30.0, tone := "ink", wide := 0.0) -> Choice:
	var c := Choice.new()
	c.words = Words.make(key, points, "text", tone, wide)
	c.words.position.x = LEAD
	c.add_child(c.words)
	return c


func _init() -> void:
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	mouse_entered.connect(func() -> void: if live: hovered.emit())
	add_to_group("inked")


func _ready() -> void:
	refresh.call_deferred()


func refresh() -> void:
	words.refresh()
	words.reset_size()
	custom_minimum_size = Vector2(words.get_combined_minimum_size().x + LEAD + 14.0, maxf(words.get_combined_minimum_size().y, Ink.size(words.points) * 1.5) + 8.0)
	words.position.y = (custom_minimum_size.y - 8.0 - words.get_combined_minimum_size().y) * 0.5
	size = custom_minimum_size
	queue_redraw()


func _gui_input(e: InputEvent) -> void:
	if live and e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
		accept_event()
		picked.emit()


func _process(delta: float) -> void:
	var to := 1.0 if chosen else 0.0
	if _stroke != to:
		_stroke = move_toward(_stroke, to, delta * 5.0)
		queue_redraw()


func _draw() -> void:
	if _stroke <= 0.0:
		return
	var k := 1.0 - pow(1.0 - _stroke, 2.0)
	var on_picture := words.tone == "paper"
	var line := Color(Ink.light.lerp(Ink.INK, words.inked) if on_picture else Ink.INK, 0.75)
	var y := size.y - 4.0
	if on_picture:
		Ink.line(self, Vector2(LEAD - 4, y + 1), Vector2(LEAD + (size.x - LEAD) * k, y), 5.0, Color(Ink.dark, 0.22), 0.8)
	Ink.line(self, Vector2(LEAD - 4, y + 1), Vector2(LEAD + (size.x - LEAD) * k, y), 2.4, line, 0.8)
	Ink.fill(self, Ink.diamond(Vector2(10, size.y * 0.5 - 1), 6.0 * k), Ink.SEAL)


func _set_live(on: bool) -> void:
	live = on
	mouse_filter = Control.MOUSE_FILTER_STOP if on else Control.MOUSE_FILTER_IGNORE
	words.self_modulate.a = 1.0 if on else 0.42


func _set_chosen(on: bool) -> void:
	chosen = on
