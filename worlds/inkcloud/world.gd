extends World
## World 5, Inkcloud Heights: a landscape of brush and ink on a hanging scroll. Black pinnacles over a white sea of cloud,
## a seal for a sun, brocade where the painting ends. Whoever falls is carried back up. Colour is where it has been brought:
## the story calls colour(at, radius), and the last hour gives it to the whole sheet.

const PINES: Array[String] = ["inkcloud_pine_0", "inkcloud_pine_1", "inkcloud_pine_2", "inkcloud_pine_3", "inkcloud_pine_4"]
const BARE: Array[String] = ["inkcloud_bare_0", "inkcloud_bare_1", "inkcloud_plum"]
const BAMBOO: Array[String] = ["inkcloud_bamboo_0", "inkcloud_bamboo_1", "inkcloud_bamboo_2"]
const ORCHIDS: Array[String] = ["inkcloud_orchid_0", "inkcloud_orchid_1"]
const DOTS: Array[String] = ["inkcloud_dots_0", "inkcloud_dots_1", "inkcloud_dots_2"]
const STEPS: Array[String] = ["inkcloud_step_0", "inkcloud_step_1", "inkcloud_step_2"]
const FLOES: Array[String] = ["inkcloud_floe_0", "inkcloud_floe_1", "inkcloud_floe_2", "inkcloud_floe_3"]
const SPANS: Array[String] = ["inkcloud_span_0", "inkcloud_span_1", "inkcloud_span_2"]
const CRAGS: Array[String] = ["crag_0", "crag_1", "crag_2", "crag_3", "crag_4", "crag_5"]
const BOULDERS: Array[String] = ["boulder_0", "boulder_1", "boulder_2", "boulder_3", "boulder_4", "boulder_5"]

var sheet: InkSheet
var colours: InkColours
var _stood := Vector3.ZERO           ## where the traveller last had ground under the feet
var _carry := Vector3.INF            ## where the cloud is taking the traveller, INF when it is not
var _carried := 0.0


func props() -> Array[String]:
	return PINES + BARE + BAMBOO + ORCHIDS + DOTS + STEPS + FLOES + SPANS + CRAGS + BOULDERS + (["inkcloud_face"] as Array[String])


## Ink on bare paper; the greens are ground malachite, the ochre is earth.
func palette() -> Dictionary:
	return {
		rock_mix = Vector4(0.9, 0.12, 0.0, 1.0),      # the stone itself is in colours.gd
		grass_a = Vector3(0.050, 0.092, 0.074), grass_b = Vector3(0.150, 0.222, 0.165), straw = Vector3(0.330, 0.285, 0.180),
		path_a = Vector3(0.420, 0.400, 0.350), path_b = Vector3(0.560, 0.535, 0.475), sand_a = Vector3(0.30, 0.29, 0.26), sand_b = Vector3(0.46, 0.44, 0.40),
	}


func stages() -> Array[String]:
	return ["wash", "inkrain", "goldleaf", "nightwash", "colour"]


## The arrival looks north over the cloud, so the seal hangs before the traveller, left of the range, and the rocks stand
## against the light: dark in front, paler and paler behind. Only the last hour lights them from the side, to show their colours.
## ink: how far the picture is brush and wash. mineral: how much azurite and malachite is in the rock. gold: leaf on the sky.
func hour(h: String) -> Dictionary:
	var paper := Vector3(0.80, 0.775, 0.71)
	match h:
		"wash": return Hours.make("dawn", {
			sun = Vector2(203, 17), sun_col = Vector3(2.7, 2.5, 2.2), zenith = Vector3(0.60, 0.585, 0.545), mid = Vector3(0.73, 0.71, 0.655), horizon = paper, glow = Vector3(0.16, 0.12, 0.08),
			haze = Vector4(0.00125, 0.0085, 17, 1.3), cloud = Vector3(0.20, 1.6, 2.3), cloud_sun = Vector3(1.0, 0.97, 0.90), cloud_amb = Vector3(0.48, 0.48, 0.47), cirrus = 0.55,
			amb_up = Vector3(0.74, 0.75, 0.76), amb_side = Vector3(0.50, 0.51, 0.52), amb_down = Vector3(0.20, 0.205, 0.21), wind = 0.16, exposure = 1.0, wet = 0.0, bloom = 0.05,
			shade = Vector3(0.96, 0.99, 1.04), tint = Vector3(1.02, 1.0, 0.97), saturation = 0.9, ink = 0.85, mineral = 0.0, gold = 0.0})
		"inkrain": return Hours.make("day", {
			sun = Vector2(158, 34), sun_col = Vector3(0.75, 0.78, 0.82), zenith = Vector3(0.20, 0.21, 0.225), mid = Vector3(0.34, 0.35, 0.355), horizon = Vector3(0.56, 0.56, 0.545), glow = Vector3.ZERO,
			haze = Vector4(0.0024, 0.012, 22, 1.4), cloud = Vector3(0.66, 1.1, 3.0), cloud_sun = Vector3(0.55, 0.56, 0.58), cloud_amb = Vector3(0.20, 0.21, 0.23), cirrus = 0.5,
			amb_up = Vector3(0.60, 0.63, 0.67), amb_side = Vector3(0.46, 0.48, 0.51), amb_down = Vector3(0.16, 0.17, 0.18), wind = 0.6, exposure = 1.0, wet = 1.0, fall = Vector2(1, 0), drift = 0.0, lamps = 0.6,
			shade = Vector3(0.94, 0.99, 1.07), tint = Vector3(0.99, 1.0, 1.0), saturation = 0.8, bloom = 0.06, ink = 0.9, mineral = 0.0, gold = 0.0})
		"goldleaf": return Hours.make("golden", {
			sun = Vector2(222, 15), sun_col = Vector3(3.6, 2.6, 1.45), zenith = Vector3(0.44, 0.30, 0.12), mid = Vector3(0.68, 0.47, 0.20), horizon = Vector3(0.93, 0.74, 0.44), glow = Vector3(0.5, 0.28, 0.08),
			haze = Vector4(0.0013, 0.0085, 17, 1.3), cloud = Vector3(0.0, 1.6, 2.2), cirrus = 0.0,
			amb_up = Vector3(0.70, 0.62, 0.48), amb_side = Vector3(0.55, 0.47, 0.36), amb_down = Vector3(0.24, 0.20, 0.15), wind = 0.2, exposure = 1.0, lamps = 0.5,
			shade = Vector3(0.97, 0.98, 1.02), tint = Vector3(1.03, 1.0, 0.95), saturation = 1.0, bloom = 0.07, ink = 0.42, mineral = 0.12, gold = 1.0})
		"nightwash": return Hours.make("night", {
			sun = Vector2(200, 19), sun_col = Vector3(0.40, 0.47, 0.58), zenith = Vector3(0.010, 0.020, 0.048), mid = Vector3(0.026, 0.050, 0.100), horizon = Vector3(0.085, 0.130, 0.200), glow = Vector3(0.05, 0.065, 0.085),
			haze = Vector4(0.0015, 0.0085, 17, 1.3), cloud = Vector3(0.18, 1.6, 2.3), cloud_sun = Vector3(0.24, 0.29, 0.37), cloud_amb = Vector3(0.04, 0.055, 0.085), cirrus = 0.35,
			amb_up = Vector3(0.105, 0.145, 0.215), amb_side = Vector3(0.072, 0.105, 0.165), amb_down = Vector3(0.024, 0.034, 0.055), stars = 0.25, wind = 0.12, exposure = 2.3, lamps = 1.0,
			shade = Vector3(0.88, 0.97, 1.14), tint = Vector3(1.0, 1.0, 1.0), saturation = 0.9, bloom = 0.10, ink = 0.30, mineral = 0.0, gold = 0.0})
		"colour": return Hours.make("morning", {
			sun = Vector2(118, 30), sun_col = Vector3(3.5, 3.15, 2.55), zenith = Vector3(0.40, 0.52, 0.55), mid = Vector3(0.62, 0.68, 0.64), horizon = Vector3(0.86, 0.80, 0.66), glow = Vector3(0.35, 0.24, 0.12),
			haze = Vector4(0.0010, 0.0075, 16, 1.2), cloud = Vector3(0.24, 1.6, 2.6), cloud_sun = Vector3(2.0, 1.85, 1.6), cloud_amb = Vector3(0.50, 0.55, 0.56), cirrus = 0.5,
			amb_up = Vector3(0.70, 0.80, 0.86), amb_side = Vector3(0.56, 0.62, 0.62), amb_down = Vector3(0.24, 0.26, 0.23), wind = 0.35, exposure = 1.0,
			shade = Vector3(0.95, 0.99, 1.05), tint = Vector3(1.02, 1.0, 0.96), saturation = 1.12, bloom = 0.05, ink = 0.10, mineral = 1.0, gold = 0.0})
	return Hours.make(h, {ink = 0.6, mineral = 0.0, gold = 0.0})


func arrival() -> Transform3D:
	return Transform3D(Basis(), place("arrival"))


## The cloud is not water: nobody swims in it.
func has_sea() -> bool:
	return false


## Short moss grass on the crowns of the rocks, bent like dry strokes, with the pale flowers of orchids in it.
func turf() -> Dictionary:
	return {
		height = 0.20, width = 0.010, density = 0.6, lean = 0.75,
		tip = Vector3(1.30, 1.34, 1.30),                        # on the ground's colour
		flowers = 0.35, petals = [Vector3(0.74, 0.73, 0.70), Vector3(0.40, 0.42, 0.55), Vector3(0.58, 0.54, 0.40)],
	}


func living() -> Dictionary:
	return {ink_birds = 18, paper_cranes = 6, petals = 0.25, petal_color = Color(0.13, 0.14, 0.16), mist = 0.6}


func lay() -> void:
	sky.water_level = 0.0        # the low mist hangs over the cloud, though there is no water
	sky.apply()
	sheet = InkSheet.new()
	sheet.world = self
	add_child(sheet)
	colours = InkColours.new()
	add_child(colours)
	await breathe()
	scatter.add(land, "span", SPANS, 1400.0, 0.0)
	scatter.add(land, "step", STEPS, 700.0, 0.0)
	scatter.add(land, "floe", FLOES, 1400.0, 0.0)
	scatter.add(land, "face", ["inkcloud_face"], 1400.0, 0.0)
	await breathe()
	scatter.add(land, "pine", PINES, 1100.0, 0.18)
	scatter.add(land, "floe_pine", PINES, 1100.0, 0.18)
	await breathe()
	scatter.add(land, "bare", BARE, 700.0, 0.14)
	scatter.add(land, "bamboo", BAMBOO, 420.0)
	await breathe()
	sheet.sow("orchid", ORCHIDS, 1, 75.0)
	sheet.sow("dots", DOTS, 1, 280.0)
	await breathe()
	scatter.add(land, "crag", CRAGS, 1100.0, 0.0)
	scatter.add(land, "boulder", BOULDERS, 380.0, 0.0)
	await breathe()
	_stood = place("arrival")
	hush.cleared.connect(_on_cleared)


func tick(delta: float) -> void:
	var look := sky.now
	var here := colours.at(player.global_position) if player else 0.0
	post.ink = lerpf(post.ink, lerpf(look.get("ink", 0.85), 0.12, here * 0.85), minf(1.0, delta * 1.5)) if player else look.get("ink", 0.85)
	colours.follow(look.get("mineral", 0.0))
	sheet.follow(look)


func _physics_process(delta: float) -> void:
	super(delta)
	if player and player.mode != Player.Mode.RIDE:
		_watch(delta)


## Brings the colour back to a place, for good: the story calls this for whatever has been set right. A ring opens over `seconds`.
##   colour(place("studio"), 60.0)          colour(player.global_position, 25.0, 1.5)
func colour(where: Vector3, radius: float, seconds := 4.0) -> void:
	colours.open(where, radius, seconds)


## Where shades have been driven out, the pigments come back too.
func _on_cleared(place_id: String) -> void:
	var q: Hush.Quiet = hush.places[place_id]
	colour(Vector3(q.at.x, 0, q.at.y), q.radius * 1.6, Hush.RETURN)


## ------------------------------------------------------------------ falling

## Falling into the cloud is not the end: it closes under the feet and carries the traveller up to where there is rock again.
func _watch(delta: float) -> void:
	var p := player.global_position
	if _carry == Vector3.INF:
		if player.is_on_floor():
			_stood = p
		elif p.y < 1.0:
			_carry = _landing(p)
			_carried = 0.0
			player.held = true
		return
	_carried += delta
	var way := _carry - p
	var flat := Vector3(way.x, 0, way.z)
	if (flat.length() < 1.2 and way.y > -4.0) or _carried > 25.0:
		if _carried > 25.0:
			player.warp(_carry + Vector3.UP * 0.5, player.rotation.y)
		player.velocity = Vector3.ZERO
		player.held = false
		_carry = Vector3.INF
		return
	# up first, then over the edge, down softly
	var clear := smoothstep(-8.0, 2.5, p.y - _carry.y)
	var want := flat.limit_length(1.0) * lerpf(3.0, 13.0, clear) + Vector3.UP * clampf((_carry.y + 5.0 - p.y) * 1.2, -3.0, 16.0)
	if flat.length() < 40.0 and clear < 0.5:
		want -= flat.limit_length(1.0) * lerpf(3.0, 0.0, clear)
	var weight := Player.FALL if player.velocity.y < 0.0 else Player.RISE if player.velocity.y > 0.0 else 0.0
	player.velocity = player.velocity.lerp(want, minf(1.0, delta * 3.5))
	player.velocity.y += weight * delta
	sheet.puff(p)


## The nearest shore that is no higher than where the traveller came from. From the empty paper the cloud leads home.
func _landing(from: Vector3) -> Vector3:
	if _stood.distance_to(place("blank")) < 30.0:
		return place("arrival")
	var best := _stood
	var near := Vector2(from.x - _stood.x, from.z - _stood.z).length()
	for k: String in land.lines:
		if k.begins_with("steps") or k in ["cloud_stair", "spring", "brook"] or k.ends_with(".width"):
			continue
		for q: Vector3 in land.lines[k]:
			var d := Vector2(from.x - q.x, from.z - q.z).length()
			if q.y < _stood.y + 2.0 and d < near:
				near = d
				best = q
	return best


## Stones in the air have no body of their own to ask.
func footing(p: Vector3, floor_body: Object = null) -> String:
	if p.y > land.y_at(p.x, p.z) + 0.8:
		return "rock"
	return super(p, floor_body)
