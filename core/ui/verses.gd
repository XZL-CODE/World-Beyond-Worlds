class_name Verses
extends Control
## Lines of a poem over the picture: columns from right to left in Chinese, centred lines in English.

signal finished

const HANG := "，。、；："              ## marks that sit in the upper right of their square

var busy := false

var _lines: Array[String] = []
var _time := 0.0
var _hold := 5.0


func _init() -> void:
	name = "Verses"
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false


func poem(keys: Array[String], seconds: float) -> void:
	while busy:
		await finished
	busy = true
	_lines.assign(keys.map(func(k: String) -> String: return Text.t(k)))
	_time = 0.0
	_hold = seconds
	visible = true
	while _time < _length():
		await get_tree().process_frame
	visible = false
	busy = false
	finished.emit()


func _letters() -> int:
	var n := 0
	for l in _lines:
		n += l.length()
	return n


func _pace() -> float:
	return 0.13 if Text.lang == "zh" else 0.035


func _length() -> float:
	return 1.2 + _letters() * _pace() + _hold + 1.6


func _process(delta: float) -> void:
	if busy:
		_time += delta
		queue_redraw()


func _draw() -> void:
	var out := clampf((_length() - _time) / 1.6, 0.0, 1.0)
	var n := 0
	var zh := Text.lang == "zh"
	var f := Ink.face("brush" if zh else "soft")
	var s := Ink.size(62.0 if zh else 45.0)
	if zh:
		var gap := s * 1.75
		var x := size.x * 0.5 + gap * (_lines.size() - 1) * 0.5
		var most := 0
		for l in _lines:
			most = maxi(most, l.length())
		var top := size.y * 0.44 - most * s * 1.12 * 0.5
		for k in _lines.size():
			var y := top + k * s * 0.55
			for c in _lines[k]:
				var hang := HANG.contains(c)
				var w := f.get_string_size(c, HORIZONTAL_ALIGNMENT_LEFT, -1, s).x
				var p := Vector2(x - w * 0.5, y + s * 0.86)
				if hang:
					p += Vector2(s * 0.5, -s * 0.62)
				_letter(f, p, c, s, _shown(n) * out)
				y += s * (0.5 if hang else 1.12)
				n += 1
			x -= gap
	else:
		var y := size.y * 0.4 - (_lines.size() - 1) * s * 0.75
		for l in _lines:
			var x := (size.x - f.get_string_size(l, HORIZONTAL_ALIGNMENT_LEFT, -1, s).x) * 0.5
			for i in l.length():
				var at := f.get_string_size(l.left(i), HORIZONTAL_ALIGNMENT_LEFT, -1, s).x
				_letter(f, Vector2(x + at, y), l[i], s, _shown(n) * out)
				n += 1
			y += s * 1.55


func _shown(n: int) -> float:
	return smoothstep(0.0, 1.0, (_time - 0.4 - n * _pace()) / 0.9)


func _letter(f: Font, p: Vector2, c: String, s: int, a: float) -> void:
	if a <= 0.0:
		return
	for k: Array in [[0.5, 0.07], [0.28, 0.11], [0.12, 0.2]]:
		draw_string_outline(f, p + Vector2(0, 1), c, HORIZONTAL_ALIGNMENT_LEFT, -1, s, int(s * k[0]), Color(Ink.INK, k[1] * a))
	draw_string(f, p, c, HORIZONTAL_ALIGNMENT_LEFT, -1, s, Color(Ink.PAPER, a))
