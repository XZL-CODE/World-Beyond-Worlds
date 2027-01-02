class_name Chart
extends RefCounted
## What the map in the book and the small one in the corner have in common: the printed land, the signs on it, and the way drawn over them.

## low ground, high ground, water
const INKS := {
	isles = [Color("b9bd93"), Color("b8a88c"), Color("7c9da6")],
	celadon = [Color("a3b89a"), Color("a9ad9a"), Color("88a9a2")],
	sandfall = [Color("dcc198"), Color("c69a78"), Color("8fa8a0")],
	clockmoon = [Color("dadcd8"), Color("aab2bd"), Color("7f92a8")],
	inkcloud = [Color("cfcbc0"), Color("a3a19b"), Color("d9d4c7")],
	candlestar = [Color("e2dccb"), Color("cdbfae"), Color("8b8fae")],
}
const RIM := 0.965                    ## where in the picture the ring lies, from the middle to the edge
const REACH := 620.0                  ## metres from the middle to the ring
const SMALL := 116.0                  ## the same in a small world: beyond that is only the wall of the thing it lies in


## The whole of a world, pixels wide with its ring.
static func whole() -> float:
	return REACH if Game.mote.is_empty() else SMALL


## reach: metres from the middle to the ring.
static func land(w: World, pixels: float, reach: float) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/ui_map.gdshader")
	m.set_shader_parameter("u_height", World._height)
	m.set_shader_parameter("u_mask", World._mask)
	m.set_shader_parameter("u_noise", load("res://art/noise.png"))
	m.set_shader_parameter("u_land", Vector4(w.land.span, w.land.size, w.land.low, w.land.high - w.land.low))
	m.set_shader_parameter("u_reach", reach / RIM)
	m.set_shader_parameter("u_pixels", pixels)
	m.set_shader_parameter("u_water", 1.0 if w.has_sea() else 0.0)
	var inks: Array = INKS.get(Game.world, INKS.isles)
	for k in 3:
		m.set_shader_parameter(["u_low", "u_high", "u_sea"][k], inks[k])
	return m


## All there is to see on the map: {kind, id, at, on}. What nobody has found yet is not on it.
static func signs(w: World) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for r: Room in w.rooms.values():
		out.append({kind = "home", id = r.id, at = w.road.place_of("home", r.id), on = Game.has("home", r.id)})
	for v: Vista in w.vistas.values():
		if Game.has("vista", v.id):
			out.append({kind = "vista", id = v.id, at = v.global_position, on = true})
	for k: Peak in w.peaks.values():
		if k.found:
			out.append({kind = "peak", id = k.id, at = k.global_position, on = true})
	for l: Lamp in w.lamps.values():
		out.append({kind = "lamp", id = l.id, at = l.global_position, on = l.lit})
	for b: Beacon in w.beacons.values():
		out.append({kind = "beacon", id = b.id, at = b.global_position, on = b.lit})
	for f: Folk in w.people.values():
		out.append({kind = "folk", id = f.id, at = f.global_position, on = Game.has("folk", f.id)})
	return out


## One sign. on: kindled, seen, been in, or helped. k: how large.
static func sign(at: CanvasItem, kind: String, where: Vector2, on: bool, k := 1.0) -> void:
	at.draw_set_transform(where, 0.0, Vector2.ONE * k)
	var pale := Color(Ink.INK, 0.5)
	match kind:
		"lamp":
			Ink.disc(at, Vector2.ZERO, 12.5, Color(Ink.PAPER, 0.85))
			Ink.lantern(at, Vector2.ZERO, 7.5, 1.0 if on else 0.0, Ink.INK if on else pale)
		"beacon":
			Ink.disc(at, Vector2.ZERO, 15.0, Color(Ink.PAPER, 0.85))
			Ink.fill(at, PackedVector2Array([Vector2(-9, 1), Vector2(9, 1), Vector2(4, 10), Vector2(-4, 10)]), Ink.INK)
			if on:
				Ink.flame(at, Vector2(0, 1), 15.0, 1.0, 0.0)
			else:
				Ink.line(at, Vector2(-9, -3), Vector2(9, -3), 1.6, Ink.INK)
		"vista":
			var hills := PackedVector2Array([Vector2(-10, 7), Vector2(-3, -7), Vector2(1, 0), Vector2(4, -4), Vector2(11, 7)])
			Ink.fill(at, hills, Ink.PAPER)
			Ink.stroke(at, hills, 2.0, Ink.INK)
		"peak":
			Ink.stroke(at, PackedVector2Array([Vector2(-9, 9), Vector2(-1, -1), Vector2(8, 9)]), 5.0, Ink.PAPER)
			Ink.fill(at, PackedVector2Array([Vector2(-9, 9), Vector2(-1, -1), Vector2(8, 9)]), Ink.INK)
			Ink.line(at, Vector2(-1, 0), Vector2(-1, -13), 1.6, Ink.INK)
			Ink.fill(at, PackedVector2Array([Vector2(0, -13), Vector2(11, -10), Vector2(0, -6)]), Ink.SEAL)
		"folk":
			# red while they wait
			var c := pale if on else Ink.SEAL
			Ink.disc(at, Vector2.ZERO, 12.0 if on else 14.0, Color(Ink.PAPER, 0.85 if on else 0.95))
			Ink.disc(at, Vector2(0, -5), 3.8, c)
			Ink.fill(at, PackedVector2Array([Vector2(-2, 0), Vector2(2, 0), Vector2(7, 9), Vector2(-7, 9)]), c)
		"home":
			var walls := PackedVector2Array([Vector2(-11, -1), Vector2(0, -10), Vector2(11, -1), Vector2(7, -1), Vector2(7, 9), Vector2(-7, 9), Vector2(-7, -1)])
			if on:
				Ink.fill(at, walls, Ink.INK)
				Ink.fill(at, PackedVector2Array([Vector2(-2.5, 2), Vector2(2.5, 2), Vector2(2.5, 9), Vector2(-2.5, 9)]), Ink.PAPER)
			else:
				Ink.fill(at, walls, Color(Ink.PAPER, 0.8))
				Ink.stroke(at, walls + PackedVector2Array([walls[0]]), 1.5, Color(Ink.INK, 0.7))
		"goal":
			Ink.fill(at, Ink.diamond(Vector2.ZERO, 11.0), Ink.PAPER)
			Ink.fill(at, Ink.diamond(Vector2.ZERO, 8.0), Ink.SEAL)
	at.draw_set_transform(Vector2.ZERO)


## A mark of the traveller's own: its number on vermilion.
static func mark(at: CanvasItem, where: Vector2, number: int, k := 1.0) -> void:
	at.draw_set_transform(where, 0.0, Vector2.ONE * k)
	Ink.disc(at, Vector2.ZERO, 14.0, Ink.PAPER)
	Ink.disc(at, Vector2.ZERO, 12.0, Ink.SEAL)
	var f := Ink.face("strong")
	var s := str(number)
	var wide := f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, 17).x
	at.draw_string(f, Vector2(-wide * 0.5, 6.0), s, HORIZONTAL_ALIGNMENT_LEFT, -1, 17, Ink.PAPER)
	at.draw_set_transform(Vector2.ZERO)


## The traveller, and how far they see to either side. ahead and sight: where they face and where they look.
static func traveller(at: CanvasItem, p: Vector2, ahead: Vector2, sight: Vector2, far: float, k := 1.0) -> void:
	var fan := PackedVector2Array([p])
	for i in 9:
		fan.append(p + sight.rotated(lerpf(-0.55, 0.55, i / 8.0)) * far)
	at.draw_colored_polygon(fan, Color(Ink.SEAL, 0.14))
	var side := ahead.orthogonal()
	var arrow := PackedVector2Array([p + ahead * 17 * k, p - ahead * 10 * k + side * 10 * k, p - ahead * 4 * k, p - ahead * 10 * k - side * 10 * k])
	Ink.stroke(at, arrow + PackedVector2Array([arrow[0]]), 6.0 * k, Ink.PAPER)
	Ink.fill(at, arrow, Ink.SEAL)


## The way in dashes, from the traveller on. Only what lies within far of the middle.
static func way(at: CanvasItem, pts: PackedVector2Array, middle: Vector2, far: float, k := 1.0) -> void:
	var on := true
	var left := 9.0 * k
	for i in range(1, pts.size()):
		var a := pts[i - 1]
		var b := pts[i]
		var whole_ := a.distance_to(b)
		var gone := 0.0
		while gone < whole_ - 0.01:
			var step := minf(left, whole_ - gone)
			var p := a.lerp(b, gone / whole_)
			var q := a.lerp(b, (gone + step) / whole_)
			if on and p.distance_to(middle) < far and q.distance_to(middle) < far:
				at.draw_line(p, q, Color(Ink.PAPER, 0.85), 6.0 * k, true)
				at.draw_line(p, q, Ink.SEAL, 2.8 * k, true)
			gone += step
			left -= step
			if left <= 0.01:
				on = not on
				left = (9.0 if on else 6.0) * k


## North, east, south and west round a ring. turn: how far the land is turned.
static func winds(at: CanvasItem, middle: Vector2, radius: float, turn: float, points: int, colour: Color) -> void:
	var f := Ink.face("strong")
	for i in 4:
		var s := Text.t("ui.map.wind.%d" % i)
		var p := middle + Vector2.UP.rotated(i * PI * 0.5 + turn) * radius
		var wide := f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, points)
		at.draw_string(f, p + Vector2(-wide.x * 0.5, points * 0.36), s, HORIZONTAL_ALIGNMENT_LEFT, -1, points, colour if i == 0 else Color(colour, 0.6 * colour.a))
