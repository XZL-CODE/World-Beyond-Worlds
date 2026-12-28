class_name Nest
extends Control
## The worlds as things that hold one another: float, tray, hourglass, snow globe, scroll, lantern. look moves through them
## without end: 0 shows the float large, 5 the lantern, and everything between.

## Where the next smaller one stands inside each: middle, and its size. The lantern is inside the float.
const HOLDS: Array[Array] = [
	[Vector2(0.06, 0.24), 0.10], [Vector2(0.40, 0.10), 0.17], [Vector2(0.0, 0.60), 0.24], [Vector2(0.06, 0.24), 0.30], [Vector2(-0.04, 0.24), 0.36], [Vector2(0.0, 0.10), 0.40],
]
const WASH: Array[Color] = [Color("7fa5a6"), Color("93ab94"), Color("d9b98a"), Color("8193ab"), Color("a9a59c"), Color("e2bf83")]

var look := 0.0: set = _set_look
var known: Array[bool] = [true, false, false, false, false, false]
var looped := false                  ## the traveller has seen that the lantern holds it all

var _at := Vector2.ZERO
var _big := 1.0
var _alpha := 1.0


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = true


func _set_look(v: float) -> void:
	look = v
	queue_redraw()


## Middle and size of each vessel measured in lanterns.
func _frames() -> Array[Array]:
	var out: Array[Array] = []
	out.resize(8)
	var p := Vector2.ZERO
	var s := 1.0
	for i in range(5, -3, -1):
		out[i + 2] = [p, s]
		var h: Array = HOLDS[posmod(i, 6)]
		p += (h[0] as Vector2) * s
		s *= h[1]
	return out


func _draw() -> void:
	var f := _frames()
	var lo := clampi(int(floorf(look)), 0, 5)
	var hi := mini(lo + 1, 5)
	var a: Array = f[lo + 2]
	var b: Array = f[hi + 2]
	var k := look - lo
	var s: float = exp(lerpf(log(a[1]), log(b[1]), k))
	var c: Vector2 = a[0]
	if hi != lo and not is_equal_approx(a[1], b[1]):
		c = (a[0] as Vector2).lerp(b[0], (s - a[1]) / (b[1] - a[1]))
	var unit := minf(size.x, size.y) * 0.44 / s
	for i in range(5, -3, -1):
		var big: float = unit * f[i + 2][1]
		if big < 3.0 or big > 9000.0 or (i < 0 and not looped):
			continue
		_at = size * 0.5 + ((f[i + 2][0] as Vector2) - c) * unit
		_big = big
		# those that hold what we look at step back
		_alpha = lerpf(1.0, 0.34, clampf(i - look, 0.0, 1.0))
		_vessel(posmod(i, 6), known[posmod(i, 6)])


func _vessel(i: int, seen: bool) -> void:
	match i:
		0: _float(seen)
		1: _tray(seen)
		2: _hourglass(seen)
		3: _globe(seen)
		4: _scroll(seen)
		5: _lantern(seen)


## ---- strokes in a vessel's own measure: 1 is half its height

func _on(pts: PackedVector2Array) -> PackedVector2Array:
	var out := PackedVector2Array()
	for p in pts:
		out.append(_at + p * _big)
	return out


func _ink(pts: PackedVector2Array, width := 1.0, taper := 0.0, alpha := 1.0) -> void:
	var w := clampf(sqrt(_big) * 0.17 * width, 0.7, 7.0)
	Ink.stroke(self, _on(pts), w, Color(Ink.INK, 0.9 * alpha * _alpha), taper)


func _loop(pts: PackedVector2Array, width := 1.0, alpha := 1.0) -> void:
	var p := pts.duplicate()
	p.append(p[0])
	var w := clampf(sqrt(_big) * 0.17 * width, 0.7, 7.0)
	Ink.stroke(self, _on(p), w, Color(Ink.INK, 0.9 * alpha * _alpha))


func _wash(pts: PackedVector2Array, c: Color, strength := 1.0) -> void:
	Ink.fill(self, _on(pts), Color(Ink.PAPER.lerp(c, strength), 1.0 if _alpha > 0.99 else 1.0))


func _blank(pts: PackedVector2Array) -> void:
	Ink.fill(self, _on(pts), Ink.PAPER)


func _tint(i: int, seen: bool, strength := 1.0) -> Color:
	return Ink.PAPER.lerp(WASH[i], strength * lerpf(0.35, 1.0, _alpha)) if seen else Ink.PAPER


static func _c(pts: Array[Vector2], n := 8) -> PackedVector2Array:
	return Ink.curve(pts, n)


static func _box(a: Vector2, b: Vector2) -> PackedVector2Array:
	return PackedVector2Array([a, Vector2(b.x, a.y), b, Vector2(a.x, b.y)])


func _float(seen: bool) -> void:
	var ball := Ink.oval(Vector2(0, 0.06), Vector2(0.88, 0.88), 0, TAU, 64)
	Ink.fill(self, _on(ball), _tint(0, seen, 0.35))
	if seen:
		var sea := Ink.oval(Vector2(0, 0.06), Vector2(0.88, 0.88), 0.22, PI - 0.22, 40)
		Ink.fill(self, _on(sea), _tint(0, seen, 0.95))
		# islands
		Ink.fill(self, _on(_c([Vector2(-0.46, 0.25), Vector2(-0.3, 0.13), Vector2(-0.2, -0.1), Vector2(-0.12, -0.28), Vector2(-0.02, -0.06), Vector2(0.16, 0.12), Vector2(0.34, 0.25)])), _tint(1, seen, 0.9))
		_ink(_c([Vector2(-0.46, 0.25), Vector2(-0.3, 0.13), Vector2(-0.2, -0.1), Vector2(-0.12, -0.28), Vector2(-0.02, -0.06), Vector2(0.16, 0.12), Vector2(0.34, 0.25)]), 0.8, 0.7)
		_ink(_c([Vector2(0.46, 0.25), Vector2(0.52, 0.1), Vector2(0.6, 0.12), Vector2(0.66, 0.25)]), 0.7, 0.7)
		for k in 4:
			var y := 0.36 + k * 0.12
			_ink(_c([Vector2(-0.6 + k * 0.17, y), Vector2(-0.35 + k * 0.17, y - 0.02), Vector2(-0.1 + k * 0.13, y + 0.01)]), 0.45, 0.9, 0.6)
	# the net
	for k: float in [-0.62, 0.0, 0.62]:
		var pts: Array[Vector2] = [Vector2(0.0, -0.82), Vector2(k * 0.98, -0.4), Vector2(k * 1.32, 0.06), Vector2(k * 0.98, 0.54), Vector2(0.0, 0.94)]
		_ink(_c(pts), 1.5, 0.15, 0.75)
	for y: float in [-0.36, 0.44]:
		var w := sqrt(maxf(0.0, 0.88 * 0.88 - (y - 0.06) * (y - 0.06)))
		_ink(_c([Vector2(-w, y), Vector2(-w * 0.5, y + 0.10), Vector2(0, y + 0.13), Vector2(w * 0.5, y + 0.10), Vector2(w, y)]), 1.5, 0.15, 0.75)
	_loop(ball, 1.35)
	_ink(Ink.oval(Vector2(0, 0.06), Vector2(0.76, 0.76), 3.5, 4.3, 12), 0.8, 0.9, 0.5)
	_ink(_c([Vector2(-0.10, -0.80), Vector2(-0.06, -0.9), Vector2(0.07, -0.9), Vector2(0.10, -0.80)]), 1.8)
	_ink(_c([Vector2(0.0, -0.9), Vector2(0.05, -1.0), Vector2(-0.02, -1.12), Vector2(0.04, -1.3)]), 1.8, 0.2)


func _tray(seen: bool) -> void:
	# pinnacles behind, water, rim, foot
	var hills: Array[Array] = [[-0.62, 0.17, -0.42], [0.10, 0.15, -0.30], [-0.10, 0.19, -0.78], [-0.36, 0.20, -0.98], [0.52, 0.13, -0.40]]
	for h: Array in hills:
		var x: float = h[0]
		var w: float = h[1]
		var top: float = h[2]
		var shape := _c([Vector2(x - w, 0.2), Vector2(x - w * 0.92, lerpf(0.2, top, 0.5)), Vector2(x - w * 0.6, lerpf(0.2, top, 0.9)), Vector2(x, top), Vector2(x + w * 0.62, lerpf(0.2, top, 0.86)), Vector2(x + w * 0.9, lerpf(0.2, top, 0.45)), Vector2(x + w, 0.2)])
		Ink.fill(self, _on(shape), _tint(1, seen, 0.85))
		_ink(shape, 1.0, 0.4)
		if seen:
			_ink(_c([Vector2(x + w * 0.1, lerpf(0.2, top, 0.8)), Vector2(x + w * 0.3, lerpf(0.2, top, 0.5)), Vector2(x + w * 0.24, lerpf(0.2, top, 0.25))]), 0.6, 0.9, 0.55)
			_ink(_c([Vector2(x - w * 0.45, lerpf(0.2, top, 0.62)), Vector2(x - w * 0.4, lerpf(0.2, top, 0.4)), Vector2(x - w * 0.5, lerpf(0.2, top, 0.2))]), 0.5, 0.9, 0.45)
	var body := _c([Vector2(-1.02, 0.16), Vector2(-0.98, 0.36), Vector2(-0.8, 0.52), Vector2(-0.4, 0.58), Vector2(0.4, 0.58), Vector2(0.8, 0.52), Vector2(0.98, 0.36), Vector2(1.02, 0.16)])
	var lake := Ink.oval(Vector2(0, 0.17), Vector2(1.02, 0.17), 0, PI, 30)
	var all := body.duplicate()
	var front := Ink.oval(Vector2(0, 0.17), Vector2(1.0, 0.13), 0.0, PI, 30)
	all.append_array(front)
	Ink.fill(self, _on(_box(Vector2(-0.98, 0.14), Vector2(0.98, 0.2))), _tint(0, seen, 0.5))
	Ink.fill(self, _on(lake), _tint(0, seen, 0.5))
	Ink.fill(self, _on(body + PackedVector2Array([Vector2(0.8, 0.27), Vector2(0.4, 0.315), Vector2(0.0, 0.33), Vector2(-0.4, 0.315), Vector2(-0.8, 0.27)])), _tint(1, seen, 0.55))
	_ink(Ink.oval(Vector2(0, 0.16), Vector2(1.02, 0.17), 0, PI, 40), 1.4)
	_ink(body, 1.4)
	for x: float in [-0.62, 0.62]:
		_ink(PackedVector2Array([Vector2(x - 0.1, 0.55), Vector2(x - 0.08, 0.68), Vector2(x + 0.08, 0.68), Vector2(x + 0.1, 0.55)]), 1.3)
	if seen:
		for k in 5:
			var x := -0.7 + k * 0.31
			_ink(_c([Vector2(x, 0.36), Vector2(x + 0.06, 0.43), Vector2(x + 0.02, 0.5)]), 0.45, 0.6, 0.4)


func _hourglass(seen: bool) -> void:
	var glass := _c([Vector2(-0.46, -0.84), Vector2(-0.5, -0.5), Vector2(-0.34, -0.2), Vector2(-0.05, -0.02), Vector2(-0.05, 0.02), Vector2(-0.34, 0.2), Vector2(-0.5, 0.5), Vector2(-0.46, 0.84)])
	var right := PackedVector2Array()
	for p in glass:
		right.append(Vector2(-p.x, p.y))
	var whole := glass.duplicate()
	var back := right.duplicate()
	back.reverse()
	whole.append_array(back)
	for x: float in [-0.22, 0.22]:
		_ink(PackedVector2Array([Vector2(x, -0.84), Vector2(x, 0.84)]), 1.6, 0.0, 0.35)
	Ink.fill(self, _on(whole), _tint(0, seen, 0.18))
	if seen:
		Ink.fill(self, _on(_c([Vector2(-0.43, -0.36), Vector2(-0.2, -0.42), Vector2(0.1, -0.33), Vector2(0.43, -0.4), Vector2(0.33, -0.2), Vector2(0.05, -0.02), Vector2(-0.05, -0.02), Vector2(-0.33, -0.2), Vector2(-0.43, -0.36)])), _tint(2, seen))
		Ink.fill(self, _on(_c([Vector2(-0.46, 0.82), Vector2(-0.49, 0.62), Vector2(-0.22, 0.58), Vector2(0.0, 0.3), Vector2(0.24, 0.58), Vector2(0.49, 0.64), Vector2(0.46, 0.82)])), _tint(2, seen))
		_ink(_c([Vector2(-0.49, 0.62), Vector2(-0.22, 0.58), Vector2(0.0, 0.3), Vector2(0.24, 0.58), Vector2(0.49, 0.64)]), 0.7, 0.5)
		_ink(PackedVector2Array([Vector2(0, 0.0), Vector2(0, 0.16), Vector2(0, 0.3)]), 0.8)
		_ink(_c([Vector2(-0.43, -0.36), Vector2(-0.2, -0.42), Vector2(0.1, -0.33), Vector2(0.43, -0.4)]), 0.7, 0.5)
	_ink(glass, 1.3)
	_ink(right, 1.3)
	for x: float in [-0.62, 0.62]:
		Ink.fill(self, _on(_box(Vector2(x - 0.035, -0.86), Vector2(x + 0.035, 0.86))), _tint(2, seen, 0.8))
		_ink(PackedVector2Array([Vector2(x - 0.035, -0.86), Vector2(x - 0.035, 0.86)]), 1.0)
		_ink(PackedVector2Array([Vector2(x + 0.035, -0.86), Vector2(x + 0.035, 0.86)]), 1.0)
	for y: float in [-0.92, 0.92]:
		var plate := _box(Vector2(-0.76, y - 0.075), Vector2(0.76, y + 0.075))
		Ink.fill(self, _on(plate), _tint(2, seen, 0.9))
		_loop(plate, 1.3)


func _globe(seen: bool) -> void:
	var ball := Ink.oval(Vector2(0, -0.16), Vector2(0.82, 0.82), 0, TAU, 64)
	Ink.fill(self, _on(ball), _tint(3, seen, 0.75))
	if seen:
		Ink.fill(self, _on(Ink.oval(Vector2(0.36, -0.56), Vector2(0.15, 0.15), 0, TAU, 28)), Ink.PAPER)
		_loop(Ink.oval(Vector2(0.36, -0.56), Vector2(0.15, 0.15), 0, TAU, 28), 0.7)
		_ink(PackedVector2Array([Vector2(0.36, -0.56), Vector2(0.345, -0.68)]), 0.7)
		_ink(PackedVector2Array([Vector2(0.36, -0.56), Vector2(0.32, -0.64)]), 0.7)
		var ridge := _c([Vector2(-0.80, 0.02), Vector2(-0.56, -0.24), Vector2(-0.36, -0.44), Vector2(-0.18, -0.2), Vector2(0.06, -0.08), Vector2(0.36, -0.22), Vector2(0.6, -0.06), Vector2(0.80, 0.04)])
		var snow := ridge.duplicate()
		snow.append_array(Ink.oval(Vector2(0, -0.16), Vector2(0.82, 0.82), 0.25, PI - 0.25, 30))
		Ink.fill(self, _on(snow), Ink.PAPER)
		_ink(ridge, 0.9, 0.5)
		for k in 22:
			var a := k * 2.399
			var r := sqrt((k + 0.5) / 22.0) * 0.72
			Ink.disc(self, _at + (Vector2(cos(a), sin(a)) * r + Vector2(0, -0.16)) * _big, clampf(_big * 0.012, 0.6, 4.0), Color(Ink.PAPER, 0.95))
	_loop(ball, 1.35)
	_ink(Ink.oval(Vector2(0, -0.16), Vector2(0.70, 0.70), 3.5, 4.3, 12), 0.8, 0.9, 0.5)
	var foot := PackedVector2Array([Vector2(-0.52, 0.52), Vector2(0.52, 0.52), Vector2(0.66, 0.92), Vector2(-0.66, 0.92)])
	Ink.fill(self, _on(foot), _tint(2, seen, 0.75))
	_loop(foot, 1.35)
	_ink(PackedVector2Array([Vector2(-0.6, 0.76), Vector2(0.6, 0.76)]), 0.8, 0.3, 0.6)


func _scroll(seen: bool) -> void:
	var cloth := _box(Vector2(-0.72, -0.86), Vector2(0.72, 0.86))
	Ink.fill(self, _on(cloth), _tint(4, seen, 0.7))
	_loop(cloth, 1.2)
	var picture := _box(Vector2(-0.58, -0.62), Vector2(0.58, 0.70))
	_blank(picture)
	if seen:
		for m: Array in [[-0.34, 0.12, -0.42, 0.35], [-0.16, 0.10, -0.12, 0.55], [0.34, 0.13, -0.28, 0.7]]:
			var x: float = m[0]
			var w: float = m[1]
			var top: float = m[2]
			var peak := _c([Vector2(x - w, 0.1), Vector2(x - w * 0.7, lerpf(0.1, top, 0.55)), Vector2(x - w * 0.1, top), Vector2(x + w * 0.5, lerpf(0.1, top, 0.7)), Vector2(x + w, 0.1)])
			Ink.fill(self, _on(peak), Ink.PAPER.lerp(Ink.INK, m[3] * 0.55 * lerpf(0.4, 1.0, _alpha)))
			_ink(peak, 0.8, 0.7)
		Ink.fill(self, _on(Ink.oval(Vector2(0.30, -0.44), Vector2(0.075, 0.075), 0, TAU, 20)), Color(Ink.SEAL, _alpha))
	_loop(picture, 0.8)
	for y: float in [-0.90, 0.90]:
		var rod := _box(Vector2(-0.80, y - 0.05), Vector2(0.80, y + 0.05))
		Ink.fill(self, _on(rod), _tint(2, seen, 0.8))
		_loop(rod, 1.2)
		for x: float in [-0.85, 0.85]:
			_loop(_box(Vector2(x - 0.05, y - 0.07), Vector2(x + 0.05, y + 0.07)), 1.0)
	_ink(PackedVector2Array([Vector2(-0.4, -0.95), Vector2(0.0, -1.16), Vector2(0.4, -0.95)]), 1.0)


func _lantern(seen: bool) -> void:
	var left := _c([Vector2(-0.40, -0.72), Vector2(-0.66, -0.52), Vector2(-0.76, -0.1), Vector2(-0.72, 0.36), Vector2(-0.44, 0.72)])
	var body := left.duplicate()
	for i in range(left.size() - 1, -1, -1):
		body.append(Vector2(-left[i].x, left[i].y))
	Ink.fill(self, _on(body), _tint(5, seen, 0.75))
	for k: float in [-0.55, 0.0, 0.55]:
		var rib := PackedVector2Array()
		for p in left:
			rib.append(Vector2(p.x * k, p.y))
		_ink(rib, 0.8, 0.0, 0.45)
	_loop(body, 1.4)
	if seen:
		var fire := _c([Vector2(0, -0.34), Vector2(-0.07, -0.42), Vector2(-0.05, -0.54), Vector2(0.0, -0.66), Vector2(0.06, -0.52), Vector2(0.07, -0.42), Vector2(0, -0.34)])
		Ink.fill(self, _on(fire), Ink.PAPER.lerp(Ink.SEAL, _alpha))
	for y: float in [-0.78, 0.78]:
		var ring := _box(Vector2(-0.46, y - 0.07), Vector2(0.46, y + 0.07))
		Ink.fill(self, _on(ring), _tint(2, seen, 1.0))
		_loop(ring, 1.4)
	_ink(_c([Vector2(-0.36, -0.86), Vector2(-0.22, -1.06), Vector2(0, -1.12), Vector2(0.22, -1.06), Vector2(0.36, -0.86)]), 1.5)
