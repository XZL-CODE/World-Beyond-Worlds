extends World
## World 2, Celadon Valley: lake, pinnacles, terraces and bamboo in a glazed tray.

const Crowd := preload("res://worlds/celadon/crowd.gd")
const Waters := preload("res://worlds/celadon/waters.gd")
const Caravan := preload("res://worlds/celadon/passer.gd")
const MAINS: PackedInt32Array = [0, 4, 8, 12, 16]        ## which of the hill's levels are terrace_1 to terrace_5
const SANDS := 200.0                                     ## how far below the lake lies the desert the tray stands on
const SLEEPER := Vector3(-1170, -SANDS, 675)             ## one of the stone faces of that desert, over the south-western rim
const BAMBOO: Array[String] = ["celadon_bamboo_0", "celadon_bamboo_1", "celadon_bamboo_2"]
const TREES: Array[String] = ["celadon_tree_0", "celadon_tree_1", "celadon_tree_2", "celadon_tree_3"]
const PINES: Array[String] = ["celadon_pine_0", "celadon_pine_1", "celadon_pine_2"]
const SHRUBS: Array[String] = ["celadon_shrub_0", "celadon_shrub_1"]
const HANGING: Array[String] = ["celadon_hang_0", "celadon_hang_1"]
const WILLOWS: Array[String] = ["celadon_willow_0", "celadon_willow_1"]
const BLOSSOMS: Array[String] = ["celadon_osmanthus", "celadon_plum"]
const TEA: Array[String] = ["celadon_tea_0", "celadon_tea_1"]
const FERNS: Array[String] = ["celadon_fern_0", "celadon_fern_1"]
const RICE: Array[String] = ["celadon_rice_0", "celadon_rice_1"]
const REEDS: Array[String] = ["celadon_reed_0", "celadon_reed_1"]
const LOTUS: Array[String] = ["celadon_lotus_0", "celadon_lotus_1"]
const PILLARS: Array[String] = ["celadon_pillar_0", "celadon_pillar_1", "celadon_pillar_2"]
const SLABS: Array[String] = ["celadon_slab_0", "celadon_slab_1", "celadon_slab_2"]
const BOULDERS: Array[String] = ["boulder_0", "boulder_1", "boulder_2", "boulder_3", "boulder_4", "boulder_5"]

var crowd: Crowd
var passer: Caravan                                      ## the caravan of the next world, out on its sand
var fields: ShaderMaterial                               ## the water on the terraces
var spills: Array[MeshInstance3D] = []                   ## the thread of water below each sluice


## ------------------------------------------------------------------ the look

func props() -> Array[String]:
	return BAMBOO + TREES + PINES + SHRUBS + HANGING + WILLOWS + BLOSSOMS + TEA + FERNS + RICE + REEDS + LOTUS + PILLARS + SLABS + BOULDERS


## Pale limestone with dark stains, greens that lean to grey and blue, soft brown silt by the water.
func palette() -> Dictionary:
	return {
		rock_warm = Vector3(0.430, 0.440, 0.412), rock_cool = Vector3(0.120, 0.146, 0.150), rock_seam = Vector3(0.290, 0.305, 0.278),
		rock_mix = Vector4(0.55, 0.35, 0.3, 1.05),
		grass_a = Vector3(0.058, 0.108, 0.058), grass_b = Vector3(0.170, 0.245, 0.122), straw = Vector3(0.268, 0.292, 0.158),
		path_a = Vector3(0.235, 0.218, 0.180), path_b = Vector3(0.385, 0.365, 0.312),
		sand_a = Vector3(0.215, 0.206, 0.170), sand_b = Vector3(0.375, 0.362, 0.306),
		bed_a = Vector3(0.160, 0.190, 0.140), bed_b = Vector3(0.050, 0.082, 0.062),
	}


func stages() -> Array[String]:
	return ["mist", "rain", "clear", "dusk", "moon"]


## The jetty looks north over the lake to the Cloud Terrace. The early sun stands low in the east and rakes the pinnacles from the
## side; after the rain it has gone to the south-west, behind the traveller; it sets beside the western peaks; the moon stands
## south-east, high enough to light the mist.
func hour(h: String) -> Dictionary:
	match h:
		"mist": return Hours.make("dawn", {
			sun = Vector2(112, 15), sun_col = Vector3(2.7, 2.15, 1.6),
			zenith = Vector3(0.150, 0.270, 0.330), mid = Vector3(0.390, 0.520, 0.520), horizon = Vector3(0.740, 0.740, 0.640), glow = Vector3(0.62, 0.42, 0.22),
			haze = Vector4(0.0021, 0.0105, 13, 1.2), cloud = Vector3(0.42, 1.4, 2.4), cloud_sun = Vector3(2.2, 1.85, 1.5), cloud_amb = Vector3(0.56, 0.62, 0.62), cirrus = 0.4,
			amb_up = Vector3(0.70, 0.84, 0.90), amb_side = Vector3(0.62, 0.68, 0.66), amb_down = Vector3(0.25, 0.29, 0.26),
			sea = Vector4(0.13, 0, 0.03, 0.10), sea_deep = Vector3(0.016, 0.052, 0.046), sea_clear = Vector3(0.75, 0.34, 0.36),
			wind = 0.10, exposure = 1.08, wet = 0.3, lamps = 0.35, shade = Vector3(0.93, 1.0, 1.06), tint = Vector3(1.03, 1.0, 0.95), saturation = 1.0, bloom = 0.09})
		"rain": return Hours.make("day", {
			sun = Vector2(80, 44), sun_col = Vector3(1.05, 1.08, 0.98),
			zenith = Vector3(0.330, 0.420, 0.430), mid = Vector3(0.450, 0.550, 0.530), horizon = Vector3(0.700, 0.770, 0.690), glow = Vector3(0.16, 0.15, 0.10),
			haze = Vector4(0.0019, 0.0046, 16, 1.4), cloud = Vector3(0.80, 1.1, 2.6), cloud_sun = Vector3(0.66, 0.70, 0.66), cloud_amb = Vector3(0.50, 0.58, 0.58), cirrus = 0.2,
			amb_up = Vector3(0.98, 1.14, 1.12), amb_side = Vector3(0.74, 0.86, 0.82), amb_down = Vector3(0.32, 0.38, 0.33),
			sea = Vector4(0.42, 0, 0.05, 0.12), sea_deep = Vector3(0.014, 0.052, 0.046), sea_clear = Vector3(0.8, 0.36, 0.38),
			wind = 0.26, exposure = 1.26, wet = 0.8, fall = Vector2(0.7, 0), lamps = 0.8, drift = 0.0, shade = Vector3(0.96, 1.0, 1.03), tint = Vector3(1.0, 1.01, 0.97), saturation = 1.04, bloom = 0.10})
		"clear": return Hours.make("day", {
			sun = Vector2(318, 41), sun_col = Vector3(3.9, 3.35, 2.6),
			zenith = Vector3(0.020, 0.130, 0.360), mid = Vector3(0.150, 0.420, 0.640), horizon = Vector3(0.690, 0.800, 0.720), glow = Vector3(0.50, 0.40, 0.24),
			haze = Vector4(0.0010, 0.0022, 9, 1), cloud = Vector3(0.56, 1.3, 5.0), cirrus = 0.35,
			amb_up = Vector3(0.88, 1.14, 1.28), amb_side = Vector3(0.76, 0.92, 0.88), amb_down = Vector3(0.34, 0.41, 0.33),
			sea = Vector4(0.28, 0, 0.035, 0.12), sea_deep = Vector3(0.010, 0.048, 0.048), sea_clear = Vector3(0.62, 0.24, 0.26),
			wind = 0.34, wet = 0.22, drift = 0.3, saturation = 1.06})
		"dusk": return Hours.make("sunset", {
			sun = Vector2(268, 5.5), sun_col = Vector3(2.8, 1.35, 0.72),
			zenith = Vector3(0.050, 0.070, 0.190), mid = Vector3(0.235, 0.255, 0.390), horizon = Vector3(0.740, 0.460, 0.350), glow = Vector3(1.5, 0.66, 0.28),
			haze = Vector4(0.0012, 0.0042, 9, 1.1), cloud = Vector3(0.44, 1.5, 3.2), cloud_sun = Vector3(3.1, 1.35, 0.85), cloud_amb = Vector3(0.30, 0.28, 0.42), cirrus = 0.7,
			amb_up = Vector3(0.44, 0.52, 0.78), amb_side = Vector3(0.46, 0.44, 0.54), amb_down = Vector3(0.21, 0.19, 0.21),
			sea = Vector4(0.16, 0, 0.03, 0.10), sea_deep = Vector3(0.010, 0.030, 0.040), sea_clear = Vector3(0.7, 0.30, 0.30),
			wind = 0.14, exposure = 1.22, lamps = 0.95, saturation = 1.04, bloom = 0.11})
		"moon", "night": return Hours.make("night", {
			sun = Vector2(38, 38), sun_col = Vector3(0.42, 0.52, 0.66),
			zenith = Vector3(0.0026, 0.0075, 0.0220), mid = Vector3(0.0090, 0.0250, 0.0560), horizon = Vector3(0.0420, 0.0740, 0.1050),
			haze = Vector4(0.0016, 0.0085, 12, 1.2), cloud = Vector3(0.3, 1.5, 2.6), cloud_sun = Vector3(0.075, 0.100, 0.145), cloud_amb = Vector3(0.022, 0.036, 0.062), cirrus = 0.12,
			amb_up = Vector3(0.125, 0.190, 0.290), amb_side = Vector3(0.105, 0.160, 0.230), amb_down = Vector3(0.050, 0.070, 0.088),
			sea = Vector4(0.14, 0, 0.03, 0.10), sea_deep = Vector3(0.004, 0.017, 0.024), sea_clear = Vector3(0.7, 0.30, 0.30), wind = 0.1})
	return Hours.make(h)


func arrival() -> Transform3D:
	return Transform3D(Basis(Vector3.UP, land.places.arrival.yaw), place("arrival"))


## Soft and knee high, cooler than World 1's, with small white and blue flowers on the open slopes.
func turf() -> Dictionary:
	return {
		height = 0.35,                                   # metres, where the ground is lush
		width = 0.011,
		lean = 0.38,
		tip = Vector3(1.40, 1.42, 1.22),                 # what the ends of the blades add to the ground's colour
		flowers = 0.8,
		petals = [Vector3(0.80, 0.80, 0.76), Vector3(0.36, 0.42, 0.70), Vector3(0.46, 0.36, 0.62)],
	}


func living() -> Dictionary:
	return {swallows = 26, cranes_far = 7, dragonflies = 24, koi = 18, fireflies = 140, butterflies = 10, petals = 0.35, leaves = 0.15}


func skins() -> Dictionary:
	return {ground = "celadon_ground"}


## ------------------------------------------------------------------ the place

func lay() -> void:
	sea.mat.set_shader_parameter("u_shore", 0.12)
	_waters()
	# with all their height and breadth nearer than Sky3D.DOME, even from the far side of the valley: the sky would cut them to pieces.
	# At that distance the fronds of the finest palm are thinner than a point of the picture: the next one has fewer and broader leaves
	var palms: Array[Mesh] = [PropData.of("sandfall_palm_0").levels[1], PropData.of("sandfall_palm_1").levels[1]]
	var sands := ShaderMaterial.new()
	sands.shader = load("res://shaders/giant_sand.gdshader")
	sands.set_shader_parameter("u_level", -SANDS)
	sky.sands = SANDS
	sky.apply()
	var posts := PackedVector4Array()                # the columns and what is left of two, see celadon_colonnade in celadon_plants.py
	for p: Vector2 in [Vector2(-6.6, 12.0), Vector2(-2.2, 12.0), Vector2(2.2, 12.0), Vector2(6.6, 6.3), Vector2(11.0, 2.4)]:
		var foot := Vector2(350, -1400) + Vector2(cos(0.30), -sin(0.30)) * p.x * 63.0
		posts.append(Vector4(foot.x, foot.y, 45.0, p.y * 63.0))
	posts.append(Vector4(SLEEPER.x, SLEEPER.z, 300.0, 700.0))
	for m: ShaderMaterial in [sands, sky._sky_mat]:
		m.set_shader_parameter("u_posts", posts)
	for giant: MeshInstance3D in [
			beyond.stand("celadon_colonnade", Vector3(350, -SANDS, -1400), 0.30, 63.0),
			beyond.stand("ruin_arch", Vector3(-900, -SANDS, -1410), 0.62, 54.0),        # the very one one will walk through out there
			beyond.stand("stone_head", SLEEPER, -0.65, 100.0),                          # from below a hill like any other
			beyond.mesh(palms[0], Vector3(-1600, -SANDS, -320), 0.0, 68.0),
			beyond.mesh(palms[1], Vector3(1500, -SANDS, 575), 1.0, 62.0)]:
		giant.material_override = sands
		giant.set_instance_shader_parameter("i_leaf", 1.0 if giant.mesh in palms else 0.0)
		giant.set_instance_shader_parameter("i_haze", 0.42 if giant.mesh in palms else (0.34 if giant.position == SLEEPER else 0.5))
	passer = Caravan.new(self, SANDS, [sands, sky._sky_mat] as Array[ShaderMaterial])
	beyond.add_child(passer)
	await breathe()
	land.bare(["tree", "pine"], [Vector3(-36, 269, 4), Vector3(-330, 92, 9), Vector3(222, 437.8, 11), Vector3(448, -48, 13)])      # where pennants fly, see Peak
	scatter.add(land, "pillar", PILLARS, 1300.0, 0.0)
	scatter.add(land, "blossom", BLOSSOMS, 700.0, 0.15)
	await breathe()
	crowd = Crowd.new()
	add_child(crowd)
	crowd.add(land, "slab", SLABS, 1300.0, 0.0, true, 64.0, 2)
	await breathe()
	crowd.add(land, "tree", TREES, 1300.0, 0.16, true, 32.0, 1, 2)
	await breathe()
	crowd.add(land, "pine", PINES, 1300.0, 0.2, true, 64.0, 2)
	crowd.add(land, "willow", WILLOWS, 900.0, 0.2, true, 32.0, 2, 2)
	await breathe()
	crowd.add(land, "bamboo", BAMBOO, 420.0, 0.45, true, 16.0, 1, 2)
	await breathe()
	crowd.add(land, "tea", TEA, 800.0, 0.0, true, 16.0, 1, 1)
	await breathe()
	crowd.add(land, "shrub", SHRUBS, 300.0, -1.0, true, 32.0, 1, 1)
	crowd.add(land, "hang", HANGING, 700.0, -1.0, true, 32.0, 1, 1)
	await breathe()
	crowd.add(land, "fern", FERNS, 80.0, -1.0, false, 24.0)
	await breathe()
	crowd.add(land, "rice", RICE, 72.0, -1.0, false, 16.0)
	await breathe()
	crowd.add(land, "reed", REEDS, 340.0, -1.0, false)
	crowd.add(land, "lotus", LOTUS, 340.0, -1.0, false)
	await breathe()
	crowd.add(land, "boulder", BOULDERS, 260.0, 0.0, true, 48.0, 2)


func tick(_delta: float) -> void:
	crowd.follow(get_viewport().get_camera_3d().global_position)


## How far the water has come down the terraces: 0 only the first is flooded, 4 all five.
func fill_terraces(sluices_open: float) -> void:
	fields.set_shader_parameter("u_fill", sluices_open)
	for i in spills.size():
		spills[i].visible = sluices_open > i + 0.05


func _waters() -> void:
	var stream := _water("celadon_river")
	_show(Waters.river(land, "river"), stream)
	var veil := _water("celadon_river")
	veil.set_shader_parameter("u_veil", 1.0)
	veil.render_priority = 1
	_show(Waters.river(land, "river", 1.3), veil)
	var thread := _water("celadon_river")
	thread.set_shader_parameter("u_speed", 2.4)
	for i in 4:
		spills.append(_show(Waters.river(land, "spill_%d" % (i + 1)), thread))
	fields = _water("celadon_paddy")
	_show(Waters.paddies(land, MAINS), fields)
	_show(Waters.rim(land, SANDS), _water("celadon_glaze"))
	var mist := MultiMeshInstance3D.new()
	mist.multimesh = Waters.mist(land)
	mist.material_override = _water("celadon_mist")
	mist.material_override.render_priority = 2
	mist.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mist.custom_aabb = AABB(Vector3(-600, 0, -600), Vector3(1200, 200, 1200))
	add_child(mist)


func _water(shader: String) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/%s.gdshader" % shader)
	m.set_shader_parameter("u_wave_a", load("res://art/wave_a.png"))
	m.set_shader_parameter("u_wave_b", load("res://art/wave_b.png"))
	return m


func _show(mesh: Mesh, mat: Material) -> MeshInstance3D:
	var i := MeshInstance3D.new()
	i.mesh = mesh
	i.material_override = mat
	i.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(i)
	return i
