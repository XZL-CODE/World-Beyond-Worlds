class_name Rule
extends Control
## A thin ink line, drawn from its middle or from its left end when it appears.

var weight := 1.6
var tone := Ink.INK
var middle := false
var drawn := 1.0: set = _set_drawn


static func make(length: float, thick := 1.6, colour := Ink.INK, from_middle := false) -> Rule:
	var r := Rule.new()
	r.size = Vector2(length, 8)
	r.custom_minimum_size = r.size
	r.weight = thick
	r.tone = colour
	r.middle = from_middle
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r


func _set_drawn(d: float) -> void:
	drawn = d
	queue_redraw()


func _draw() -> void:
	var half := size.x * 0.5 * drawn
	var a := Vector2(size.x * 0.5 - half if middle else 0.0, 4)
	var b := Vector2(size.x * 0.5 + half if middle else size.x * drawn, 4)
	var on_picture := tone == Ink.PAPER
	if on_picture:
		Ink.line(self, a, b, weight + 5.0, Color(Ink.dark, 0.14), 0.4)
		Ink.line(self, a, b, weight + 2.0, Color(Ink.dark, 0.2), 0.4)
	Ink.line(self, a, b, weight, Ink.light if on_picture else tone, 0.5)
