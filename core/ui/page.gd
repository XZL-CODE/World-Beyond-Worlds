class_name Page
extends Control
## A page of the book: something that takes the whole screen and all the keys while it is open. Pages are laid out on a leaf of
## 1600 x 1000, which is always wholly visible and stands in the middle of wider or taller screens.

signal asked(what: String, about: String)   ## "back", "open", or something only this page can ask

const LEAF := Vector2(1600, 1000)

var leaf: Control


func _init() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	resized.connect(_centre)


## A page of plain paper with a heading and its rule.
func paper(heading: String) -> void:
	var s := Sheet.make(Vector4.ZERO)
	add_child(s)
	resized.connect(func() -> void: s.cover(Rect2(Vector2.ZERO, size)))
	s.cover(Rect2(Vector2.ZERO, size))
	add_leaf()
	var h := Words.make(heading, 58, "brush")
	h.position = Vector2(150, 84)
	leaf.add_child(h)
	var r := Rule.make(1300, 1.6)
	r.position = Vector2(150, 176)
	leaf.add_child(r)


func add_leaf() -> void:
	leaf = Control.new()
	leaf.size = LEAF
	leaf.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(leaf)
	_centre()


## Keys along the foot of the page: pairs of an action and what it does here.
func foot(pairs: Array) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	press(row, back)
	for p: Array in pairs:
		row.add_child(KeyCap.make(p[0], 32))
		var w := Words.make(p[1], 21, "text", "faint")
		row.add_child(w)
		var gap := Control.new()
		gap.custom_minimum_size.x = 22
		row.add_child(gap)
	row.position = Vector2(150, 910)
	leaf.add_child(row)
	return row


## Lets the mouse press this as well.
func press(what: Control, then: Callable) -> void:
	what.mouse_filter = Control.MOUSE_FILTER_STOP
	what.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	what.gui_input.connect(func(e: InputEvent) -> void:
		if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
			then.call())


func _centre() -> void:
	if leaf:
		leaf.position = ((size - LEAF) * 0.5).max(Vector2.ZERO)


func move(_by: Vector2i) -> void:
	pass


func accept() -> void:
	pass


## Side to side between parts of a page: the shoulder buttons, or Q and E where they mean nothing else.
func turn(_by: int) -> void:
	pass


func back() -> void:
	asked.emit("back", "")
