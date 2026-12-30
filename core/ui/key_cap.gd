class_name KeyCap
extends Control
## A key, a button or the mouse, drawn for the device in use. what: an action, or a letter to print as it is.
## To look about, the mouse has the two arrow keys beside it that do the same.

const LEAST := 19                     ## smaller letters cannot be read in a small window

var what := "use": set = _set_what
var tall := 38.0
var force := ""                      ## "keys" or "pad" shows one device whatever is in use


static func make(action: String, height := 38.0, device := "") -> KeyCap:
	var k := KeyCap.new()
	k.force = device
	k.tall = height
	k.what = action
	return k


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size_flags_vertical = Control.SIZE_SHRINK_CENTER
	size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	add_to_group("inked")


func _ready() -> void:
	Keys.device_changed.connect(_on_device)
	refresh()


func _on_device(_now: bool) -> void:
	refresh()


func _set_what(w: String) -> void:
	what = w
	refresh()


func refresh() -> void:
	var h := tall * lerpf(1.0, Ink.text_size, 0.6)
	var w := h
	if _kind() == "mouse":
		w = h * (0.72 if what == "click" else 2.36)
	elif _kind() == "key" or _kind() == "shoulder":
		w = maxf(h, _width(_label(), h) + h * 0.62)
	custom_minimum_size = Vector2(w, h)
	size = custom_minimum_size
	queue_redraw()


func _pad() -> bool:
	return Keys.pad if force == "" else force == "pad"


func _label() -> String:
	if _pad() and Keys.PAD_CAPS.has(what):
		return Keys.PAD_CAPS[what]
	return Keys.key_cap(what)


func _kind() -> String:
	if not _pad():
		return "mouse" if what == "look" or what == "click" else "key"
	match what:
		"move", "look": return "stick"
		"guide", "help", "picture": return "cross"
		"sprint", "pulse", "page": return "shoulder"
		"map", "menu": return "small"
	return "button" if Keys.PAD_CAPS.has(what) else "key"


func _width(s: String, h: float) -> float:
	return Ink.face("strong").get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, _points(h)).x


func _points(h: float) -> int:
	return maxi(LEAST, int(h * (0.56 if _label().length() < 3 else 0.48)))


func _draw() -> void:
	var r := Rect2(Vector2.ZERO, size)
	var c := r.get_center()
	var h := size.y
	var kind := _kind()
	match kind:
		"mouse":
			var wide := h * 0.72
			_plate(_box(Rect2(0, 0, wide, h).grow(-1.5), h * 0.32))
			Ink.line(self, Vector2(1.5, h * 0.42), Vector2(wide - 1.5, h * 0.42), 1.2, Ink.INK)
			Ink.line(self, Vector2(wide * 0.5, 1.5), Vector2(wide * 0.5, h * 0.42), 1.2, Ink.INK)
			if what == "click":
				Ink.fill(self, PackedVector2Array([Vector2(wide * 0.5 - 1, h * 0.41), Vector2(wide * 0.5 - 1, 3), Vector2(wide * 0.2, h * 0.1), Vector2(3, h * 0.24), Vector2(3, h * 0.41)]), Ink.SEAL)
				return
			for i in 2:
				var key := Rect2(h * (0.96 + 0.72 * i), h * 0.18, h * 0.66, h * 0.66)
				_plate(_box(key, h * 0.1))
				var way := Vector2(i * 2 - 1, 0) * h * 0.13
				Ink.fill(self, PackedVector2Array([key.get_center() + way, key.get_center() - way + way.orthogonal() * 1.1, key.get_center() - way - way.orthogonal() * 1.1]), Ink.INK)
			return
		"stick", "button":
			_plate(Ink.oval(c, Vector2.ONE * (h * 0.5 - 1.5)))
			if kind == "stick":
				Ink.ring(self, c, Vector2.ONE * h * 0.31, 1.0, Color(Ink.INK, 0.6))
		"cross":
			var a := h * 0.17
			var b := h * 0.5 - 1.5
			_plate(PackedVector2Array([c + Vector2(-a, -b), c + Vector2(a, -b), c + Vector2(a, -a), c + Vector2(b, -a), c + Vector2(b, a), c + Vector2(a, a),
				c + Vector2(a, b), c + Vector2(-a, b), c + Vector2(-a, a), c + Vector2(-b, a), c + Vector2(-b, -a), c + Vector2(-a, -a)]))
			var way: Vector2 = {guide = Vector2.UP, help = Vector2.DOWN, picture = Vector2.LEFT}[what]
			var side := way.orthogonal() * a * 0.75
			Ink.fill(self, PackedVector2Array([c + way * b * 0.42 - side, c + way * b * 0.42 + side, c + way * b * 0.88]), Ink.SEAL)
			return
		"small":
			_plate(Ink.oval(c, Vector2.ONE * (h * 0.5 - 1.5)))
			var u := h * 0.15
			if what == "menu":
				for i in 3:
					Ink.line(self, c + Vector2(-u * 1.3, (i - 1) * u * 0.95), c + Vector2(u * 1.3, (i - 1) * u * 0.95), 1.6, Ink.INK)
			else:
				for d: Vector2 in [Vector2(-0.45, -0.4), Vector2(0.45, 0.4)]:
					_outline(PackedVector2Array([c + (d + Vector2(-1, -0.75)) * u, c + (d + Vector2(1, -0.75)) * u, c + (d + Vector2(1, 0.75)) * u, c + (d + Vector2(-1, 0.75)) * u]), 1.4)
			return
		"shoulder": _plate(_box(r.grow(-1.5), h * 0.3))
		_:
			var top := r.grow(-1.5)
			_plate(_box(top, h * 0.13))
			Ink.line(self, Vector2(h * 0.14, h - 5.0), Vector2(size.x - h * 0.14, h - 5.0), 1.0, Color(Ink.INK, 0.35))
	var s := _label()
	var p := _points(h)
	draw_string(Ink.face("strong"), Vector2(c.x - _width(s, h) * 0.5, c.y + p * (0.37 if s.unicode_at(0) > 0x2E80 else 0.32) - (1.0 if kind == "key" else 0.0)), s, HORIZONTAL_ALIGNMENT_LEFT, -1, p, Ink.INK)


func _plate(pts: PackedVector2Array) -> void:
	Ink.fill(self, pts, Ink.PAPER)
	_outline(pts, 1.7)


func _outline(pts: PackedVector2Array, w: float) -> void:
	var p := pts.duplicate()
	p.append(p[0])
	Ink.stroke(self, p, w, Ink.INK)


func _box(r: Rect2, bend: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	bend = minf(bend, minf(r.size.x, r.size.y) * 0.5 - 0.5)
	var q := r.grow(-bend)
	for k: Array in [[Vector2(q.end.x, q.position.y), -PI / 2], [q.end, 0.0], [Vector2(q.position.x, q.end.y), PI / 2], [q.position, PI]]:
		pts.append_array(Ink.oval(k[0], Vector2(bend, bend), k[1], k[1] + PI / 2, 5))
	return pts
