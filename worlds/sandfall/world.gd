extends World
## World 3, the Sandfall: a desert inside an hourglass, around a thread of sand that falls out of the middle of the sky.

const Air := preload("res://worlds/sandfall/air.gd")
const Children := preload("res://worlds/sandfall/passer.gd")
const Clock := preload("res://worlds/sandfall/clock.gd")

const PALMS: Array[String] = ["sandfall_palm_0", "sandfall_palm_1", "sandfall_palm_2"]
const POPLARS: Array[String] = ["sandfall_poplar_0", "sandfall_poplar_1", "sandfall_poplar_2"]
const TAMARISKS: Array[String] = ["sandfall_tamarisk_0", "sandfall_tamarisk_1"]
const THORNS: Array[String] = ["sandfall_thorn_0", "sandfall_thorn_1"]
const REEDS: Array[String] = ["sandfall_reed_0", "sandfall_reed_1"]
const TUMBLE: Array[String] = ["sandfall_tumble"]
const CRAGS: Array[String] = ["sandfall_crag_0", "sandfall_crag_1", "sandfall_crag_2", "sandfall_crag_3"]
const SLABS: Array[String] = ["sandfall_slab_0", "sandfall_slab_1", "sandfall_slab_2", "sandfall_slab_3", "sandfall_slab_4"]
const HOODOOS: Array[String] = ["sandfall_hoodoo_0", "sandfall_hoodoo_1", "sandfall_hoodoo_2"]
const ARCHES: Array[String] = ["sandfall_arch_0", "sandfall_arch_1"]
const BRIDGE: Array[String] = ["sandfall_bridge"]
const POOL_REACH := 48.0

var air: Air
var passer: Children                  ## three children of the next world, on their way home past the glass


func props() -> Array[String]:
	return PALMS + POPLARS + TAMARISKS + THORNS + REEDS + TUMBLE + CRAGS + SLABS + HOODOOS + ARCHES + BRIDGE + (["hourglass_post", "rabbit_hand", "rabbit_stick", "clock_house"] as Array[String])


func stages() -> Array[String]:
	return ["noon", "gold", "red", "stars", "dawn"]


func has_sea() -> bool:
	return false


## Rose and ochre sand, red stone, pale river clay. No tide line and hardly any lichen.
func palette() -> Dictionary:
	return {
		rock_warm = Vector3(0.430, 0.190, 0.105), rock_cool = Vector3(0.235, 0.105, 0.085), rock_seam = Vector3(0.600, 0.400, 0.235),
		rock_mix = Vector4(1.0, 0.12, 0.0, 1.0),
		grass_a = Vector3(0.090, 0.135, 0.045), grass_b = Vector3(0.250, 0.290, 0.105), straw = Vector3(0.470, 0.370, 0.170),
		path_a = Vector3(0.430, 0.285, 0.190), path_b = Vector3(0.590, 0.425, 0.300),
		sand_a = Vector3(0.560, 0.355, 0.225), sand_b = Vector3(0.720, 0.510, 0.345),
		bed_a = Vector3(0.330, 0.270, 0.170), bed_b = Vector3(0.120, 0.135, 0.085),
	}


## Sand, red stone where none lies, and green only where there is water under it.
func seen_from_above(p: Vector3, up: Vector3, mask: Color) -> Color:
	var c := _own_colours()
	var out: Color = c.rock_warm.lerp(c.rock_cool, 0.35 + 0.25 * sin(p.y * 0.35)).lerp(c.sand_b, smoothstep(0.28, 0.62, mask.b) * smoothstep(0.55, 0.70, up.y))
	# the tufts stand apart, and red ground shows between them
	out = out.lerp(c.grass_a.lerp(c.grass_b, clampf(mask.g * 1.2, 0.0, 1.0)), smoothstep(0.80, 0.92, up.y) * smoothstep(0.10, 0.45, mask.g) * (1.0 - mask.r) * 0.55)
	return out.lerp(c.path_b, clampf(mask.r, 0.0, 1.0) * 0.6)


## One arrives looking north and the dunes turn their lee to the east. So the sun never stands behind the thread: it rakes the
## ripples from the west in the evening, from the east at dawn, and only at noon is it high, over the right shoulder.
func hour(h: String) -> Dictionary:
	match h:
		"noon": return Hours.make("day", {
			sun = Vector2(52, 56), sun_col = Vector3(4.3, 3.75, 3.0),
			zenith = Vector3(0.040, 0.190, 0.370), mid = Vector3(0.235, 0.500, 0.600), horizon = Vector3(0.880, 0.800, 0.640),
			glow = Vector3(0.40, 0.31, 0.20), haze = Vector4(0.00075, 0.0016, 9, 1),
			cloud = Vector3(0.22, 1.9, 2.8), cloud_sun = Vector3(3.2, 2.9, 2.5), cirrus = 0.75,
			amb_up = Vector3(0.70, 0.90, 1.12), amb_side = Vector3(0.78, 0.74, 0.70), amb_down = Vector3(0.52, 0.38, 0.27),
			wind = 0.42, drift = 0.12, exposure = 0.94, shade = Vector3(0.98, 0.96, 1.08), tint = Vector3(1.03, 1.0, 0.96), saturation = 1.08, bloom = 0.07})
		"gold": return Hours.make("golden", {
			sun = Vector2(286, 17), sun_col = Vector3(4.6, 2.85, 1.40),
			zenith = Vector3(0.030, 0.130, 0.270), mid = Vector3(0.270, 0.430, 0.450), horizon = Vector3(1.000, 0.700, 0.400),
			glow = Vector3(1.20, 0.60, 0.22), haze = Vector4(0.00095, 0.0030, 9, 1.1),
			cloud = Vector3(0.26, 1.8, 3.0), cloud_amb = Vector3(0.42, 0.42, 0.50), cirrus = 0.7,
			amb_up = Vector3(0.52, 0.62, 0.86), amb_side = Vector3(0.62, 0.55, 0.58), amb_down = Vector3(0.42, 0.29, 0.21),
			wind = 0.62, drift = 0.0, saturation = 1.04, shade = Vector3(0.98, 0.94, 1.12)})
		"red": return Hours.make("sunset", {
			sun = Vector2(262, 6.5), sun_col = Vector3(4.2, 1.55, 0.58),
			zenith = Vector3(0.028, 0.055, 0.190), mid = Vector3(0.260, 0.190, 0.330), horizon = Vector3(1.050, 0.400, 0.190),
			glow = Vector3(1.90, 0.62, 0.20), haze = Vector4(0.0012, 0.0045, 8, 1.2),
			cloud = Vector3(0.34, 1.7, 2.9), cirrus = 0.85,
			amb_up = Vector3(0.42, 0.50, 0.92), amb_side = Vector3(0.48, 0.44, 0.70), amb_down = Vector3(0.30, 0.21, 0.28),
			wind = 0.45, exposure = 1.18, saturation = 1.0, shade = Vector3(0.97, 0.92, 1.18)})
		"stars": return Hours.make("night", {
			sun = Vector2(308, 38), sun_col = Vector3(0.36, 0.45, 0.64),
			zenith = Vector3(0.0022, 0.0040, 0.0165), mid = Vector3(0.0085, 0.0145, 0.0480), horizon = Vector3(0.0420, 0.0480, 0.0900),
			glow = Vector3(0.020, 0.018, 0.030), haze = Vector4(0.0007, 0.0024, 8, 1.1), cloud = Vector3(0.08, 1.9, 2.4), cirrus = 0.10,
			amb_up = Vector3(0.056, 0.096, 0.215), amb_side = Vector3(0.050, 0.076, 0.170), amb_down = Vector3(0.034, 0.034, 0.056),
			wind = 0.16, wet = 0.0, exposure = 2.7, bloom = 0.13})
		"dawn": return Hours.make("dawn", {
			sun = Vector2(78, 11), sun_col = Vector3(3.6, 2.05, 1.30),
			zenith = Vector3(0.080, 0.150, 0.280), mid = Vector3(0.330, 0.370, 0.440), horizon = Vector3(0.900, 0.570, 0.450),
			glow = Vector3(0.95, 0.45, 0.28), haze = Vector4(0.0013, 0.0085, 6, 1.2),
			amb_up = Vector3(0.56, 0.64, 0.88), amb_side = Vector3(0.62, 0.55, 0.62), amb_down = Vector3(0.40, 0.29, 0.26),
			wind = 0.22, wet = 0.0, shade = Vector3(0.97, 0.95, 1.12)})
	return Hours.make(h)


func arrival() -> Transform3D:
	return Transform3D(Basis(), place("arrival"))


## Grass grows only where the river and the pool still wet the ground.
func turf() -> Dictionary:
	return {
		height = 0.55, width = 0.006,                   # metres; thin, stiff, half dry
		density = 0.7,                                  # share of World 1's meadow
		dry = 0.6,                                      # how far the tips have turned to straw
		clump = 0.8,                                    # stands in tufts with bare ground between
		flowers = 0.02, flower_colors = [Vector3(0.62, 0.50, 0.70), Vector3(0.80, 0.74, 0.55)],
	}


## Small lives and weather, see core/life.gd.
func living() -> Dictionary:
	return {
		sand = 0.6,                                     # grains on the wind around the traveller
		swallows = 9, swallows_at = place("canyon_end", 24.0),
		dragonflies = 14, dragonflies_at = place("pool", 0.5),
	}


func lay() -> void:
	ground_mat.shader = load("res://shaders/sandfall_ground.gdshader")
	ground_mat.set_shader_parameter("u_ripples", 1.0)
	air = Air.new()
	air.name = "Air"
	add_child(air)
	air.setup(place("dune_top"), land.lists.plume)
	passer = Children.new(self)
	beyond.add_child(passer)
	beyond.add_child(Clock.new())
	_fill_pool()
	await breathe()
	for row: Array in [["palm", PALMS, 900.0, 0.2, true], ["poplar", POPLARS, 1100.0, 0.25, true], ["tamarisk", TAMARISKS, 500.0, -1.0, true],
			["thorn", THORNS, 240.0, -1.0, false], ["reed", REEDS, 260.0, -1.0, false], ["tumble", TUMBLE, 200.0, -1.0, true],
			["crag", CRAGS, 1300.0, 0.0, true], ["slab", SLABS, 420.0, 0.0, true], ["hoodoo", HOODOOS, 1300.0, 0.0, true],
			["arch", ARCHES, 1400.0, 0.0, true], ["bridge", BRIDGE, 1400.0, 0.0, true]]:
		if row[1].all(PropData.exists):
			scatter.add(land, row[0], row[1], row[2], row[3], row[4])
			await breathe()


func tick(_delta: float) -> void:
	air.glow(0.05 * sky.now.stars)


## The crescent pool under the wall of sand.
func _fill_pool() -> void:
	var sheet := PlaneMesh.new()
	sheet.size = Vector2.ONE * 124.0
	var water := MeshInstance3D.new()
	water.name = "Pool"
	water.mesh = sheet
	water.position = place("pool")
	water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/sandfall_pool.gdshader")
	m.set_shader_parameter("u_wave_a", load("res://art/wave_a.png"))
	m.set_shader_parameter("u_wave_b", load("res://art/wave_b.png"))
	water.material_override = m
	add_child(water)


func water_at(p: Vector3) -> float:
	var pool := place("pool")
	if Vector2(p.x - pool.x, p.z - pool.z).length() > POOL_REACH or land.y_at(p.x, p.z) > pool.y:
		return -INF
	return pool.y
