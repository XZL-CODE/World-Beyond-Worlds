extends World
## World 4, Clockmoon Ridge: snow, blue mountains and a frozen lake inside a snow globe. The moon is a clock.

const FIRS: Array[String] = ["clockmoon_fir_0", "clockmoon_fir_1", "clockmoon_fir_2", "clockmoon_fir_3", "clockmoon_fir_4"]
const BIRCHES: Array[String] = ["clockmoon_birch_0", "clockmoon_birch_1", "clockmoon_birch_2"]
const PLUMS: Array[String] = ["clockmoon_plum_0", "clockmoon_plum_1"]
const BUSHES: Array[String] = ["clockmoon_bush_0", "clockmoon_bush_1", "clockmoon_bush_2"]
const BAMBOO: Array[String] = ["clockmoon_bamboo_0", "clockmoon_bamboo_1"]
const STONES: Array[String] = ["clockmoon_stone_0", "clockmoon_stone_1", "clockmoon_stone_2", "clockmoon_stone_3"]
const CRAGS: Array[String] = ["clockmoon_crag_0", "clockmoon_crag_1", "clockmoon_crag_2", "clockmoon_crag_3", "clockmoon_crag_4"]
const BOULDERS: Array[String] = ["clockmoon_boulder_0", "clockmoon_boulder_1", "clockmoon_boulder_2", "clockmoon_boulder_3", "clockmoon_boulder_4"]

const LIGHT := Vector2(228, 38)                     ## where the moonlight comes from: over the traveller's left, so that ridges have a bright and a dark side
const MOON := Vector3(-150, 440, -780)              ## the clock hangs just outside the glass
const PEAK := Vector3(-112, 284, -478)              ## and keeps itself above the highest peak, wherever one looks from
const MOON_WIDTH := 7.0                             ## degrees, seen from the arrival terrace

var moon_time := 715.0                              ## what the clock says, minutes after twelve

var _sky_things: Node3D
var _moon: MeshInstance3D
var _veil: MeshInstance3D
var _aurora: MeshInstance3D
var _ice: ShaderMaterial


func props() -> Array[String]:
	return FIRS + BIRCHES + PLUMS + BUSHES + BAMBOO + STONES + CRAGS + BOULDERS + (["clockmoon_great_plum", "clockmoon_icicles", "clockmoon_icefall"] as Array[String])


func palette() -> Dictionary:
	return {
		rock_warm = Vector3(0.125, 0.128, 0.142), rock_cool = Vector3(0.060, 0.074, 0.098), rock_seam = Vector3(0.150, 0.140, 0.136),
		rock_mix = Vector4(1.0, 0.25, 0.0, 1.0),
		grass_a = Vector3(0.17, 0.14, 0.09), grass_b = Vector3(0.30, 0.25, 0.15), straw = Vector3(0.40, 0.33, 0.20),
	}


func stages() -> Array[String]:
	return ["snowfall", "moonlight", "aurora", "before", "sunrise"]


## The four night hours keep one light, so the shadows of the bowl stay where they are; the sun comes up through the gap in the south-east.
func hour(h: String) -> Dictionary:
	match h:
		"snowfall": return Hours.make("snow", {
			sun = LIGHT, moon = 0.0, sun_col = Vector3(0.24, 0.29, 0.39),
			haze = Vector4(0.0024, 0.0035, 14, 1.4), cloud = Vector3(0.52, 1.3, 2.7), wind = 0.18, stars = 0.35})
		"moonlight": return Hours.make("night", {
			sun = LIGHT, moon = 0.0, snow = 1.0, sun_col = Vector3(0.34, 0.41, 0.56),
			zenith = Vector3(0.0016, 0.0052, 0.0230), mid = Vector3(0.0050, 0.0205, 0.0700), horizon = Vector3(0.0260, 0.0640, 0.1350),
			haze = Vector4(0.00055, 0.0022, 9, 1.0), stars = 0.7, cloud = Vector3(0.24, 1.5, 2.4),
			amb_up = Vector3(0.036, 0.070, 0.155), amb_side = Vector3(0.032, 0.060, 0.125), amb_down = Vector3(0.026, 0.042, 0.080),
			exposure = 2.2, saturation = 1.02})
		"aurora": return Hours.make("night", {
			sun = LIGHT, moon = 0.0, snow = 1.0, sun_col = Vector3(0.17, 0.25, 0.34),
			zenith = Vector3(0.0014, 0.0060, 0.0190), mid = Vector3(0.0034, 0.0230, 0.0490), horizon = Vector3(0.0130, 0.0640, 0.0880),
			glow = Vector3(0.004, 0.050, 0.034),
			haze = Vector4(0.0007, 0.0025, 9, 1.0), cloud = Vector3(0.12, 1.5, 2.2), cirrus = 0.0,
			amb_up = Vector3(0.034, 0.096, 0.142), amb_side = Vector3(0.040, 0.100, 0.125), amb_down = Vector3(0.026, 0.055, 0.080),
			exposure = 2.3, saturation = 1.0})
		"before": return Hours.make("night", {
			sun = LIGHT, moon = 0.0, snow = 1.0, sun_col = Vector3(0.15, 0.20, 0.34),
			zenith = Vector3(0.0030, 0.0100, 0.0480), mid = Vector3(0.0130, 0.0440, 0.1500), horizon = Vector3(0.1500, 0.1500, 0.2350),
			glow = Vector3(0.014, 0.018, 0.030),
			haze = Vector4(0.0010, 0.0055, 8, 1.0), cloud = Vector3(0.2, 1.5, 2.3), cirrus = 0.35,
			amb_up = Vector3(0.070, 0.115, 0.250), amb_side = Vector3(0.070, 0.098, 0.190), amb_down = Vector3(0.045, 0.062, 0.115),
			exposure = 1.9, saturation = 1.0})
		"sunrise": return Hours.make("dawn", {
			sun = Vector2(62, 13), snow = 1.0, wet = 0.0, sun_col = Vector3(3.5, 1.75, 1.02),
			zenith = Vector3(0.050, 0.130, 0.300), mid = Vector3(0.270, 0.330, 0.450), horizon = Vector3(0.800, 0.470, 0.400),
			glow = Vector3(1.00, 0.42, 0.24), haze = Vector4(0.0009, 0.0050, 7, 1.1), cloud = Vector3(0.34, 1.5, 2.6),
			cloud_sun = Vector3(2.8, 1.45, 1.05), cloud_amb = Vector3(0.44, 0.44, 0.56),
			amb_up = Vector3(0.44, 0.56, 0.84), amb_side = Vector3(0.50, 0.48, 0.60), amb_down = Vector3(0.30, 0.30, 0.38),
			exposure = 0.86, wind = 0.12, lamps = 0.35})
	return Hours.make(h, {snow = 1.0})


func arrival() -> Transform3D:
	return Transform3D(Basis(Vector3.UP, land.places.arrival.yaw), place("arrival"))


func has_sea() -> bool:
	return false


func living() -> Dictionary:
	return {snow = 1.0, snow_up = 0.05, moths = 8, moth_color = Color(0.93, 0.95, 1.0)}


## Only a little dry grass stands out of the snow, by the lake and in sheltered places; where, the cover map says.
func turf() -> Dictionary:
	return {height = 0.40, width = 0.009, density = 0.22, lean = 0.45, tip = Vector3(1.6, 1.5, 1.3), flowers = 0.0}


func lay() -> void:
	ground_mat.shader = load("res://shaders/clockmoon_ground.gdshader")
	_hang_sky()
	_freeze_lake()
	_fill_springs()
	await breathe()
	scatter.add(land, "fir", FIRS, 1300.0, 0.28)
	await breathe()
	scatter.add(land, "birch", BIRCHES, 700.0, 0.16)
	scatter.add(land, "bush", BUSHES, 260.0)
	await breathe()
	scatter.add(land, "cliff", CRAGS, 900.0, 0.0)
	await breathe()
	scatter.add(land, "boulder", BOULDERS, 380.0, 0.0)
	await breathe()
	scatter.add(land, "stone", STONES, 260.0, 0.0)
	scatter.add(land, "bamboo", BAMBOO, 500.0)
	scatter.add(land, "plum_small", PLUMS, 700.0, 0.2)
	scatter.add(land, "plum", ["clockmoon_great_plum"], 1300.0, 0.5)
	scatter.add(land, "icefall", ["clockmoon_icefall"], 1300.0)


func tick(_delta: float) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam:
		_follow(cam.global_position)


## Turns the hands of the moon to a new time, in minutes after twelve (720 is midnight again: dawn).
func turn_hands(to: float, seconds := 6.0) -> void:
	create_tween().tween_property(self, "moon_time", to, seconds).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)


## What feet land on: the lake is bare ice, the springs are warm water, all else is snow.
func footing(p: Vector3, floor_body: Object = null) -> String:
	if floor_body and floor_body != terrain.collider:
		return "wood"
	if p.y < 0.2 and land.y_at(p.x, p.z) < 0.0:
		return "rock"
	for q: Vector3 in land.lines.pools:
		if Vector2(p.x - q.x, p.z - q.z).length() < 9.0 and p.y < q.y - 0.05:
			return "water"
	return "rock" if land.mask_at(p.x, p.z).b > 0.5 else "snow"


## ------------------------------------------------------------------ the sky's own things

func _hang_sky() -> void:
	_sky_things = Node3D.new()
	_sky_things.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(_sky_things)
	var wall := CylinderMesh.new()
	wall.top_radius = 2400.0
	wall.bottom_radius = 2400.0
	wall.height = 5000.0
	wall.cap_top = false
	wall.cap_bottom = false
	_aurora = _hang(wall, "clockmoon_aurora", 0)
	_veil = _hang(QuadMesh.new(), "clockmoon_veil", 1)
	_moon = _hang(QuadMesh.new(), "clockmoon_moon", 2)


func _hang(mesh: Mesh, shader: String, order: int) -> MeshInstance3D:
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/%s.gdshader" % shader)
	m.render_priority = order
	var i := MeshInstance3D.new()
	i.mesh = mesh
	i.material_override = m
	i.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	i.ignore_occlusion_culling = true
	_sky_things.add_child(i)
	return i


func _follow(eye: Vector3) -> void:
	_sky_things.position = eye
	var to := MOON - eye
	var peak := PEAK - eye
	var over := maxf(atan2(to.y, Vector2(to.x, to.z).length()), minf(atan2(peak.y, Vector2(peak.x, peak.z).length()) + 0.075, 1.0))
	var toward := Vector3(to.x, 0, to.z).normalized() * cos(over) + Vector3.UP * sin(over)
	var arrival_far := MOON.distance_to(place("arrival"))
	# it grows as one walks towards it, but only half as fast as it should
	var wide := deg_to_rad(MOON_WIDTH) * sqrt(arrival_far / to.length())
	_face(_moon, toward, wide / 0.32)
	_face(_veil, Hours.sun_dir(sky.now.sun), 0.09)
	var day: float = smoothstep(0.5, 2.5, sky.now.sun_col.x)
	var m: ShaderMaterial = _moon.material_override
	m.set_shader_parameter("u_time", moon_time)
	m.set_shader_parameter("u_light", lerpf(1.0 / sky.now.exposure, 0.95, day))
	m.set_shader_parameter("u_halo", 1.0 - day)
	_ice.set_shader_parameter("u_moon", toward)
	_ice.set_shader_parameter("u_day", day)
	_ice.set_shader_parameter("u_moonlight", lerpf(2.1 / sky.now.exposure, 0.5, day))
	# only the hour of the northern lights glows green, so the curtains follow the glow when hours blend
	var green: float = clampf((sky.now.glow.y - 1.6 * sky.now.glow.x) * 23.0, 0.0, 1.0)
	_aurora.visible = green > 0.01 and day < 0.5
	(_aurora.material_override as ShaderMaterial).set_shader_parameter("u_strength", green * 0.34)


## Places a square in the sky: toward a direction, so many radians wide.
func _face(i: MeshInstance3D, toward: Vector3, wide: float) -> void:
	i.basis = Basis.looking_at(toward) * Basis.from_scale(Vector3.ONE * 2.0 * 2300.0 * tan(wide * 0.5))
	i.position = toward * 2300.0


## ------------------------------------------------------------------ ice and hot water

func _freeze_lake() -> void:
	_ice = ShaderMaterial.new()
	_ice.shader = load("res://shaders/clockmoon_ice.gdshader")
	var mid := place("lake_mid")
	_sheet(mid, 250.0, _ice)


func _fill_springs() -> void:
	var water := ShaderMaterial.new()
	water.shader = load("res://shaders/clockmoon_pool.gdshader")
	water.set_shader_parameter("u_wave_a", load("res://art/wave_a.png"))
	water.set_shader_parameter("u_wave_b", load("res://art/wave_b.png"))
	var wide: PackedFloat32Array = land.lines["pools.width"]
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var at: Array[Transform3D] = []
	for i in wide.size():
		var c: Vector3 = land.lines.pools[i]
		_sheet(c, wide[i] * 2.0 + 2.4, water)
		for k in int(wide[i] * 1.3):
			var a := rng.randf() * TAU
			var r := sqrt(rng.randf()) * wide[i] * 0.85
			var size := Vector3(rng.randf_range(3.0, 5.5), rng.randf_range(4.0, 9.0), 1.0)
			at.append(Transform3D(Basis.from_scale(size), c + Vector3(cos(a) * r, -0.05, sin(a) * r)))
	var puff := QuadMesh.new()
	puff.center_offset = Vector3(0, 0.5, 0)
	var steam := ShaderMaterial.new()
	steam.shader = load("res://shaders/clockmoon_steam.gdshader")
	var crowd := MultiMesh.new()
	crowd.transform_format = MultiMesh.TRANSFORM_3D
	crowd.mesh = puff
	crowd.instance_count = at.size()
	for i in at.size():
		crowd.set_instance_transform(i, at[i])
	var m := MultiMeshInstance3D.new()
	m.multimesh = crowd
	m.material_override = steam
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	m.visibility_range_end = 420.0
	add_child(m)


func _sheet(at: Vector3, side: float, mat: Material) -> void:
	var plane := PlaneMesh.new()
	plane.size = Vector2(side, side)
	var i := MeshInstance3D.new()
	i.mesh = plane
	i.position = at
	i.material_override = mat
	i.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(i)
