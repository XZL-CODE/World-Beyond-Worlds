extends World
## World 6, the Candlestar Sea: a mirror sea at the end of everything, inside a small paper lantern.

const Heavens := preload("res://worlds/candlestar/heavens.gd")
const Bearer := preload("res://worlds/candlestar/bearer.gd")
const TREES: Array[String] = ["candlestar_crystal_0", "candlestar_crystal_1", "candlestar_crystal_2", "candlestar_crystal_3"]
const REEDS: Array[String] = ["candlestar_reed_0", "candlestar_reed_1", "candlestar_reed_2"]
const FLOWERS: Array[String] = ["candlestar_flower_0", "candlestar_flower_1", "candlestar_flower_2"]
const SALT: Array[String] = ["candlestar_salt_0", "candlestar_salt_1", "candlestar_salt_2", "candlestar_salt_3"]
const SPIRES: Array[String] = ["candlestar_spire_0", "candlestar_spire_1", "candlestar_spire_2", "candlestar_spire_3"]
const LANTERN := "candlestar_lantern"
const BEGUN: Array[String] = ["whale", "crane", "dragon"]      ## the constellations still to be joined

var heavens: Heavens
var passer: Bearer                     ## the shadow on the paper, of whoever carries this world

var _afloat: Array[Node3D] = []
var _homes := PackedVector3Array()
var _rings := PackedVector4Array()
var _next := 0
var _since := 0.0


func props() -> Array[String]:
	return TREES + REEDS + FLOWERS + SALT + SPIRES + ([LANTERN, "candlestar_wick"] as Array[String])


## Salt for whatever still asks for rock, sand or grass here: no weed, no lichen, no tide line.
func palette() -> Dictionary:
	return {
		rock_warm = Vector3(0.70, 0.67, 0.62), rock_cool = Vector3(0.52, 0.55, 0.60), rock_seam = Vector3(0.62, 0.50, 0.40), rock_mix = Vector4(0.5, 0, 0, 1),
		grass_a = Vector3(0.20, 0.30, 0.30), grass_b = Vector3(0.40, 0.50, 0.48), straw = Vector3(0.55, 0.52, 0.42),
		path_a = Vector3(0.44, 0.41, 0.37), path_b = Vector3(0.58, 0.55, 0.50), sand_a = Vector3(0.60, 0.59, 0.57), sand_b = Vector3(0.72, 0.70, 0.67),
		bed_a = Vector3(0.52, 0.55, 0.56), bed_b = Vector3(0.40, 0.48, 0.52),
	}


func stages() -> Array[String]:
	return ["ember", "deep", "river", "lean", "morning"]


## The sun is the flame. From the arrival it stands in the north, over the wick-stone, and seldom strays from there; so the white
## tables are seen from their shaded side, edged with light, and the mirror carries the flame to the traveller's feet.
##   heaven: river of stars, nebula, glow of the paper, gold dust     flame: size, brightness, lean, light in the lantern's mouth
func hour(h: String) -> Dictionary:
	match h:
		"ember": return Hours.make("night", {
			sun = Vector2(180, 11.5), sun_col = Vector3(1.75, 0.74, 0.27), moon = 0.0,
			zenith = Vector3(0.010, 0.012, 0.040), mid = Vector3(0.060, 0.034, 0.066), horizon = Vector3(0.34, 0.125, 0.075), glow = Vector3(0.62, 0.20, 0.055),
			haze = Vector4(0.0004, 0.0016, 3.0, 1), cloud = Vector3(0, 1.5, 2.6), cirrus = 0.0,
			amb_up = Vector3(0.17, 0.15, 0.24), amb_side = Vector3(0.23, 0.17, 0.22), amb_down = Vector3(0.09, 0.06, 0.07),
			stars = 0.55, sea = Vector4(0.07, 0, 0.03, 0.03), sea_deep = Vector3(0.004, 0.017, 0.034), sea_clear = Vector3(0.50, 0.20, 0.13),
			wind = 0.10, exposure = 1.45, lamps = 0.9, shade = Vector3(0.93, 0.95, 1.12), tint = Vector3(1.05, 0.985, 0.93), saturation = 1.05, bloom = 0.10,
			heaven = Vector4(0.45, 0.6, 0.42, 0.6), flame = Vector4(1.0, 1.15, 0.05, 0.0), paper = Vector3(1.0, 0.40, 0.15)})
		"deep": return Hours.make("night", {
			sun = Vector2(186, 35), sun_col = Vector3(0.44, 0.37, 0.33), moon = 0.0,
			zenith = Vector3(0.0022, 0.0050, 0.0210), mid = Vector3(0.0055, 0.0145, 0.0520), horizon = Vector3(0.0170, 0.0400, 0.0950), glow = Vector3(0.030, 0.018, 0.012),
			haze = Vector4(0.0005, 0.0016, 3.0, 1), cloud = Vector3(0, 1.5, 2.6), cirrus = 0.0,
			amb_up = Vector3(0.050, 0.082, 0.165), amb_side = Vector3(0.068, 0.100, 0.185), amb_down = Vector3(0.020, 0.030, 0.055),
			stars = 1.0, sea = Vector4(0.045, 0, 0.03, 0.03), sea_deep = Vector3(0.004, 0.022, 0.044), sea_clear = Vector3(0.50, 0.18, 0.11),
			wind = 0.07, exposure = 2.4, lamps = 1.0, shade = Vector3(0.88, 0.96, 1.18), tint = Vector3(1.03, 0.99, 0.95), saturation = 1.0, bloom = 0.13,
			heaven = Vector4(0.42, 0.42, 0.05, 1.0), flame = Vector4(0.78, 0.62, 0.0, 0.05), paper = Vector3(1.0, 0.56, 0.27)})
		"river": return Hours.make("night", {
			sun = Vector2(196, 30), sun_col = Vector3(0.40, 0.36, 0.42), moon = 0.0,
			zenith = Vector3(0.0040, 0.0060, 0.0260), mid = Vector3(0.0120, 0.0170, 0.0620), horizon = Vector3(0.0380, 0.0520, 0.1180), glow = Vector3(0.030, 0.018, 0.022),
			haze = Vector4(0.0005, 0.0018, 3.0, 1), cloud = Vector3(0, 1.5, 2.6), cirrus = 0.0,
			amb_up = Vector3(0.075, 0.096, 0.190), amb_side = Vector3(0.086, 0.098, 0.185), amb_down = Vector3(0.026, 0.034, 0.060),
			stars = 1.0, sea = Vector4(0.05, 0, 0.03, 0.03), sea_deep = Vector3(0.004, 0.026, 0.046), sea_clear = Vector3(0.50, 0.18, 0.11),
			wind = 0.10, exposure = 2.1, lamps = 1.0, shade = Vector3(0.90, 0.95, 1.17), tint = Vector3(1.03, 0.98, 0.97), saturation = 1.08, bloom = 0.14,
			heaven = Vector4(1.5, 0.9, 0.06, 1.6), flame = Vector4(0.82, 0.62, -0.06, 0.12), paper = Vector3(1.0, 0.54, 0.30)})
		"lean": return Hours.make("night", {
			sun = Vector2(178, 14.5), sun_col = Vector3(2.9, 1.66, 0.80), moon = 0.0,
			zenith = Vector3(0.020, 0.018, 0.042), mid = Vector3(0.100, 0.062, 0.072), horizon = Vector3(0.46, 0.25, 0.135), glow = Vector3(0.75, 0.33, 0.11),
			haze = Vector4(0.0004, 0.0015, 3.0, 1), cloud = Vector3(0, 1.5, 2.6), cirrus = 0.0,
			amb_up = Vector3(0.27, 0.23, 0.29), amb_side = Vector3(0.34, 0.26, 0.27), amb_down = Vector3(0.14, 0.10, 0.09),
			stars = 0.42, sea = Vector4(0.12, 0, 0.03, 0.04), sea_deep = Vector3(0.006, 0.024, 0.036), sea_clear = Vector3(0.48, 0.19, 0.13),
			wind = 0.16, exposure = 1.25, lamps = 0.85, shade = Vector3(0.95, 0.97, 1.08), tint = Vector3(1.05, 0.99, 0.92), saturation = 1.06, bloom = 0.11,
			heaven = Vector4(0.45, 0.6, 0.62, 0.8), flame = Vector4(1.75, 1.45, 0.34, 0.1), paper = Vector3(1.0, 0.50, 0.21)})
	return Hours.make("dawn", {
		sun = Vector2(158, 30), sun_col = Vector3(3.3, 2.55, 1.75), moon = 0.0,
		zenith = Vector3(0.22, 0.31, 0.42), mid = Vector3(0.46, 0.50, 0.50), horizon = Vector3(0.92, 0.70, 0.52), glow = Vector3(0.50, 0.28, 0.12),
		haze = Vector4(0.0006, 0.0022, 3.0, 1), cloud = Vector3(0, 1.5, 2.6), cirrus = 0.0,
		amb_up = Vector3(0.48, 0.55, 0.66), amb_side = Vector3(0.46, 0.50, 0.58), amb_down = Vector3(0.30, 0.27, 0.26),
		stars = 0.07, sea = Vector4(0.07, 0, 0.03, 0.04), sea_deep = Vector3(0.008, 0.050, 0.072), sea_clear = Vector3(0.55, 0.16, 0.10),
		wind = 0.18, exposure = 1.0, lamps = 0.2, wet = 0.0, shade = Vector3(0.94, 0.99, 1.08), tint = Vector3(1.03, 1.0, 0.95), saturation = 1.12, bloom = 0.09,
		heaven = Vector4(0.10, 0.12, 0.42, 0.2), flame = Vector4(0.95, 1.0, 0.0, 1.0), paper = Vector3(1.0, 0.74, 0.47)})


func arrival() -> Transform3D:
	return Transform3D(Basis(), place("arrival"))


## Nothing here grows as grass: the salt is bare, reeds and flowers are props.
func turf() -> Dictionary:
	return {bare = true}


## For core/life.gd: how many of each.
func living() -> Dictionary:
	return {
		stars = 0.04,                 # falling stars a second; slow, long, gold
		glowing_fish = 40,            # small blue-white lights under the mirror
		white_moths = 24,             # among the crystal trees
		white_moths_at = [place("garden", 2.4), place("garden", 3.6) + Vector3(9, 0, -7), place("garden", 3.0) + Vector3(-11, 0, 6), place("first_keeper", 2.0)],
		paper_cranes = 9,             # folded cranes gliding round the wick-stone, high up
	}


func lay() -> void:
	# this world's own salt, water and sky
	ground_mat.shader = load("res://shaders/candlestar_ground.gdshader")
	sea.mat.shader = load("res://shaders/candlestar_sea.gdshader")
	heavens = Heavens.new(land)
	add_child(heavens)
	heavens.tell(ground_mat)
	heavens.tell(sea.mat)
	heavens.apply(sky.now)
	passer = Bearer.new(self)
	add_child(passer)
	for s in BEGUN:
		heavens.set_sign(s, 0.4, 0.0)
	await breathe()
	scatter.add(land, "tree", TREES, 900.0, 0.0)
	await breathe()
	scatter.add(land, "salt", SALT, 320.0, 0.0)
	scatter.add(land, "spire", SPIRES, 900.0, 0.0)
	await breathe()
	scatter.add(land, "reed", REEDS, 240.0, -1.0, false)
	await breathe()
	scatter.add(land, "flower", FLOWERS, 110.0, -1.0, false)
	await breathe()
	put("candlestar_wick", place("wick_top"), -1.5)      # so that no leg of it stands where the trail comes up
	_float_lanterns()
	_rings.resize(8)


## Paper lanterns let go on the water: a loose procession beside the first sandbar, a few strays further out.
func _float_lanterns() -> void:
	var g := RandomNumberGenerator.new()
	g.seed = 6
	var way := PackedVector2Array([Vector2(-16, 440), Vector2(-26, 390), Vector2(-10, 320), Vector2(-22, 250), Vector2(-20, 170), Vector2(-36, 100)])
	while _homes.size() < 30:
		var p := Vector2.from_angle(g.randf() * TAU) * sqrt(g.randf()) * 420.0
		if _homes.size() < 20:
			var k := g.randi_range(0, way.size() - 2)
			p = way[k].lerp(way[k + 1], g.randf()) + Vector2(g.randfn(0, 9), g.randfn(0, 9))
		if land.y_at(p.x, p.y) > -0.14:
			continue
		var l := put(LANTERN, Vector3(p.x, 0, p.y), g.randf() * TAU, g.randf_range(0.9, 1.35), false)
		l.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF      # they drift in _process
		_afloat.append(l)
		_homes.append(l.position)


func tick(delta: float) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam:
		heavens.follow(cam.global_position)
	heavens.apply(sky.now)
	var t := Sea.clock()
	for i in _afloat.size():
		var a := t * 0.05 + i * 1.7
		_afloat[i].position = _homes[i] + Vector3(sin(a) * 1.6, sin(t * 0.8 + i) * 0.012, cos(a * 0.8) * 1.6)
	_wade(delta)


## Every step in the shallows sends a ring over the mirror.
func _wade(delta: float) -> void:
	var live := false
	for i in _rings.size():
		if _rings[i].w > 0.0:
			_rings[i].z += delta
			live = true
			if _rings[i].z > 6.0:
				_rings[i].w = 0.0
	if player:
		var p := player.global_position
		var pace := Vector2(player.velocity.x, player.velocity.z).length()
		_since += delta * pace
		if _since > 1.5 and p.y < 0.05 and p.y > -2.0:
			_since = 0.0
			_rings[_next] = Vector4(p.x, p.z, 0.0, minf(0.45 + pace * 0.09, 1.0))
			_next = (_next + 1) % _rings.size()
			live = true
	if live:
		sea.mat.set_shader_parameter("u_rings", _rings)


func footing(p: Vector3, floor_body: Object = null) -> String:
	if floor_body and floor_body != terrain.collider:
		return "rock"
	if p.y < 0.0 or land.mask_at(p.x, p.z).b > 0.5:
		return "water"
	return "path" if land.mask_at(p.x, p.z).r > 0.45 else "sand"
