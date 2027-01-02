class_name Choices
extends VBoxContainer
## A list to choose from by keyboard, mouse or gamepad.

signal picked(index: int)

var at := 0
var lines: Array[Choice] = []


func _init(gap := 14) -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_theme_constant_override("separation", gap)


func add(key: String, points := 30.0, tone := "ink", wide := 0.0) -> Choice:
	var c := Choice.make(key, points, tone, wide)
	c.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	add_child(c)
	c.hovered.connect(_point.bind(c))
	c.picked.connect(_pick.bind(c))
	lines.append(c)
	c.chosen = lines.size() == 1
	return c


func clear() -> void:
	for c in lines:
		c.hide()                         # it takes no room any more, and is gone after this picture
		c.queue_free()
	lines.clear()
	at = 0


func show_at(i: int, aloud := true) -> void:
	if lines.is_empty():
		return
	if aloud and i != at:
		Sound.play("ui_move")
	at = i
	for k in lines.size():
		lines[k].chosen = k == at


func move(by: int) -> void:
	var i := at
	for k in lines.size():
		i = posmod(i + by, lines.size())
		if lines[i].live:
			break
	show_at(i)


func accept() -> void:
	if at < lines.size() and lines[at].live:
		Sound.play("ui_pick")
		picked.emit(at)


func _point(c: Choice) -> void:
	show_at(lines.find(c))


func _pick(c: Choice) -> void:
	show_at(lines.find(c), false)
	accept()
