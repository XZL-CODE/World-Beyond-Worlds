class_name Ink
extends RefCounted
## The hand that draws the interface: its three colours, its lettering, and brush strokes with soft edges.

const PAPER := Color("e9e4d8")
const INK := Color("23262b")
const SEAL := Color("c8321e")            ## only for the traveller and for what matters
const FLAME := Color("f0b65c")
const NUMERALS := ["one", "two", "three", "four", "five", "six"]

## What is written straight on the picture is light, with dark edges; the other way round where the world itself is blank paper.
static var light := PAPER
static var dark := INK
static var text_size := 1.0
static var calm := false

static var _faces: Dictionary = {}
static var _wash: GradientTexture2D


## ---- lettering: text, strong, soft (slanted in English), brush

static func face(which: String) -> Font:
	if _faces.is_empty():
		for f: String in ["text", "strong", "soft", "brush"]:
			_faces[f] = FontVariation.new()
		_faces.brush.base_font = load("res://art/fonts/ma_shan_zheng.woff2")
		speak(true)
	return _faces[which]


## Chinese first or English first; the other language is always there as the fallback.
static func speak(zh: bool) -> void:
	face("text")
	for pair: Array in [["text", "newsreader_400", "noto_serif_sc_400"], ["strong", "newsreader_600", "noto_serif_sc_600"], ["soft", "newsreader_400_italic", "noto_serif_sc_400"]]:
		var latin: Font = load("res://art/fonts/%s.woff2" % pair[1])
		var han: Font = load("res://art/fonts/%s.woff2" % pair[2])
		var f: FontVariation = _faces[pair[0]]
		f.base_font = han if zh else latin
		f.fallbacks = [latin if zh else han] as Array[Font]


static func size(points: float) -> int:
	return roundi(points * text_size)


static func over(blank: bool) -> void:
	light = INK if blank else PAPER
	dark = PAPER if blank else INK


## ---- strokes

## A brush stroke through these points. taper: how much the ends thin out, 0..1.
static func stroke(on: CanvasItem, pts: PackedVector2Array, width: float, colour: Color, taper := 0.0) -> void:
	var n := pts.size()
	if n < 2 or colour.a <= 0.002:
		return
	if taper <= 0.0:
		on.draw_polyline(pts, colour, width, true)
		return
	var clear := Color(colour, 0.0)
	var verts := PackedVector2Array()
	var tints := PackedColorArray()
	var tris := PackedInt32Array()
	for i in n:
		var before := pts[maxi(i - 1, 0)]
		var after := pts[mini(i + 1, n - 1)]
		var side := (after - before).normalized().orthogonal()
		var t := i / float(n - 1)
		var half := width * 0.5
		half *= lerpf(1.0, pow(sin(PI * lerpf(0.06, 0.97, t)), 0.6), taper) * (1.0 + 0.16 * taper * sin(i * 1.9 + pts[0].x))
		var soft := minf(half, 0.55)
		verts.append_array([pts[i] - side * (half + 0.55), pts[i] - side * (half - soft), pts[i] + side * (half - soft), pts[i] + side * (half + 0.55)])
		tints.append_array([clear, colour, colour, clear])
		if i > 0:
			var k := i * 4
			for e in 3:
				tris.append_array([k - 4 + e, k - 3 + e, k + e, k - 3 + e, k + 1 + e, k + e])
	RenderingServer.canvas_item_add_triangle_array(on.get_canvas_item(), tris, verts, tints)


static func line(on: CanvasItem, a: Vector2, b: Vector2, width: float, colour: Color, taper := 0.0) -> void:
	var pts := PackedVector2Array()
	var n := clampi(int(a.distance_to(b) / 14.0), 1, 40)
	for i in n + 1:
		pts.append(a.lerp(b, i / float(n)))
	stroke(on, pts, width, colour, taper)


## A filled shape with a soft edge.
static func fill(on: CanvasItem, pts: PackedVector2Array, colour: Color) -> void:
	if colour.a <= 0.002:
		return
	on.draw_colored_polygon(pts, colour)
	var rim := pts.duplicate()
	rim.append(pts[0])
	stroke(on, rim, 0.9, colour)


static func disc(on: CanvasItem, at: Vector2, radius: float, colour: Color) -> void:
	fill(on, oval(at, Vector2(radius, radius)), colour)


static func oval(at: Vector2, radius: Vector2, from := 0.0, to := TAU, n := 0) -> PackedVector2Array:
	var pts := PackedVector2Array()
	var steps := n if n > 0 else clampi(int(maxf(radius.x, radius.y) * absf(to - from) / 9.0), 10, 72)
	var whole := is_equal_approx(absf(to - from), TAU)
	for i in steps + (0 if whole else 1):
		var a := lerpf(from, to, i / float(steps))
		pts.append(at + Vector2(cos(a), sin(a)) * radius)
	return pts


static func ring(on: CanvasItem, at: Vector2, radius: Vector2, width: float, colour: Color) -> void:
	var pts := oval(at, radius)
	pts.append(pts[0])
	stroke(on, pts, width, colour)


## A smooth curve through a few points.
static func curve(pts: Array[Vector2], n := 8) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in pts.size() - 1:
		for k in n:
			out.append(pts[i].cubic_interpolate(pts[i + 1], pts[maxi(i - 1, 0)], pts[mini(i + 2, pts.size() - 1)], k / float(n)))
	out.append(pts[-1])
	return out


static func diamond(at: Vector2, r: float) -> PackedVector2Array:
	return PackedVector2Array([at + Vector2(0, -r * 1.25), at + Vector2(r, 0), at + Vector2(0, r * 1.25), at + Vector2(-r, 0)])


## A breath of thin ink under words that stand straight on the picture, so that they can be read before a bright sky.
## box is what the words fill; the wash runs out softly around it.
static func wash(on: CanvasItem, box: Rect2, strength: float, beyond := 34.0) -> void:
	if _wash == null:
		_wash = GradientTexture2D.new()
		_wash.fill = GradientTexture2D.FILL_RADIAL
		_wash.fill_from = Vector2(0.5, 0.5)
		_wash.fill_to = Vector2(1.0, 0.5)
		_wash.gradient = Gradient.new()
		_wash.gradient.offsets = PackedFloat32Array([0.0, 0.45, 0.75, 1.0])
		_wash.gradient.colors = PackedColorArray([Color.WHITE, Color(1, 1, 1, 0.72), Color(1, 1, 1, 0.24), Color(1, 1, 1, 0)])
	var wide := box.size.x * 0.25 + beyond
	var tall := box.size.y * 0.3 + beyond
	on.draw_texture_rect(_wash, box.grow_individual(wide, tall, wide, tall), false, Color(dark, strength))


## ---- small pictures

## A little flame, its foot at at. alive: 0 out, 1 burning; sway leans the tip.
static func flame(on: CanvasItem, at: Vector2, tall: float, alive: float, sway: float, alpha := 1.0) -> void:
	var outline := _flame_shape(at, tall, sway)
	outline.append(outline[0])
	if alive < 0.98:
		stroke(on, outline, 5.5, Color(INK, 0.14 * alpha))
		stroke(on, outline, 3.0, Color(INK, 0.3 * alpha))
		stroke(on, outline, 1.5, Color(PAPER, 0.9 * alpha * (1.0 - alive)))
	if alive > 0.02:
		stroke(on, outline, 5.0, Color(INK, 0.16 * alpha * alive))
		fill(on, _flame_shape(at, tall * lerpf(0.3, 1.0, alive), sway), Color(SEAL, alpha))
		fill(on, _flame_shape(at + Vector2(0, -tall * 0.05), tall * 0.5 * alive, sway * 0.7), Color(PAPER, 0.92 * alpha))


static func _flame_shape(at: Vector2, tall: float, sway: float) -> PackedVector2Array:
	var w := tall * 0.31
	var tip := at + Vector2(sway * tall * 0.16, -tall)
	var out := curve([at, at + Vector2(-w * 0.72, -tall * 0.09), at + Vector2(-w, -tall * 0.33), at + Vector2(-w * 0.55 + sway * tall * 0.05, -tall * 0.64), tip], 5)
	out.append_array(curve([tip, at + Vector2(w * 0.42 + sway * tall * 0.06, -tall * 0.7), at + Vector2(w, -tall * 0.35), at + Vector2(w * 0.72, -tall * 0.09), at], 5))
	out.remove_at(out.size() - 1)
	return out


## A small paper lantern, hung at its middle. full 0..1 fills it with light.
static func lantern(on: CanvasItem, at: Vector2, r: float, full: float, tone: Color, light := FLAME) -> void:
	var body := oval(at, Vector2(r * 0.82, r), 0.0, TAU, 20)
	if full > 0.01:
		fill(on, body, Color(light, light.a * full * tone.a))
	body.append(body[0])
	stroke(on, body, maxf(1.2, r * 0.14), tone)
	line(on, at + Vector2(-r * 0.42, -r), at + Vector2(r * 0.42, -r), maxf(1.6, r * 0.24), tone)
	line(on, at + Vector2(-r * 0.42, r), at + Vector2(r * 0.42, r), maxf(1.6, r * 0.24), tone)
	line(on, at + Vector2(0, -r), at + Vector2(0, -r * 1.45), maxf(1.0, r * 0.1), tone)


## The vermilion seal with one character cut out of it.
static func seal(on: CanvasItem, box: Rect2, what: String, alpha := 1.0) -> void:
	var pts := PackedVector2Array()
	var c := [box.position, Vector2(box.end.x, box.position.y), box.end, Vector2(box.position.x, box.end.y)]
	for i in 4:
		for k in 5:
			var p: Vector2 = c[i].lerp(c[(i + 1) % 4], (k + 0.12) / 5.0)
			pts.append(p + Vector2(sin(i * 5.1 + k * 2.3), cos(i * 3.7 + k * 4.1)) * box.size.x * 0.012)
	fill(on, pts, Color(SEAL, alpha))
	var f := face("brush")
	var s := int(box.size.x * 0.84)
	var w := f.get_string_size(what, HORIZONTAL_ALIGNMENT_LEFT, -1, s).x
	on.draw_string(f, Vector2(box.get_center().x - w * 0.5, box.get_center().y + s * 0.36), what, HORIZONTAL_ALIGNMENT_LEFT, -1, s, Color(PAPER, alpha))


## ---- coming and going

## Fades a thing in or out and lets it slide a little. Hides it when it is gone.
static func fade(what: Control, on: bool, seconds := 0.3, slide := Vector2.ZERO) -> Tween:
	if what.has_meta("fade"):
		var old: Tween = what.get_meta("fade")
		if old:
			old.kill()
	if not what.has_meta("home"):
		what.set_meta("home", what.position)
	var home: Vector2 = what.get_meta("home")
	var t := what.create_tween().set_parallel().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	what.set_meta("fade", t)
	if on and not what.visible:
		what.modulate.a = 0.0
		what.visible = true
		if slide != Vector2.ZERO and not calm:
			what.position = home + slide
	t.tween_property(what, "modulate:a", 1.0 if on else 0.0, seconds)
	if slide != Vector2.ZERO and not calm:
		t.tween_property(what, "position", home if on else home + slide, seconds)
	if not on:
		t.chain().tween_callback(what.hide)
	return t


## Where a thing rests, for fade(): call after laying it out.
static func rest(what: Control, at: Vector2) -> void:
	what.set_meta("home", at)
	what.position = at
