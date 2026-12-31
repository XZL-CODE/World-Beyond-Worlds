extends RefCounted
## The looks a mote world may have. Each is a set that was put together by hand from what the big worlds are made of:
##   from      the worlds one must have seen
##   look      whose colours, grass and rock it takes;  ground: the shader of its ground
##   hour      [world, hour], and what is different about it;  dark: the hour for the night twist
##   around    what lies round the land: water, cloud, or land that goes on to the wall
##   grows     what the land maker plants, see _plant() in land.gd;  steep and shore things are rocks, way: beside the paths
##   marks     what stands at the landmark, tall enough to be seen from the shore: [prop, size, metres it is sunk]
##   living    see core/life.gd;  air: see Sound.ambience

const PINES := ["pine_0", "pine_1", "pine_2", "pine_3", "pine_4"]
const BUSHES := ["bush_0", "bush_1", "bush_2"]
const CRAGS := ["crag_0", "crag_2", "crag_3", "crag_4"]
const BOULDERS := ["boulder_4", "boulder_5"]
const FIRS := ["clockmoon_fir_0", "clockmoon_fir_1", "clockmoon_fir_2", "clockmoon_fir_3", "clockmoon_fir_4"]
const SNOW_ROCKS := ["clockmoon_boulder_0", "clockmoon_boulder_1", "clockmoon_boulder_2", "clockmoon_boulder_3", "clockmoon_boulder_4"]
const SNOW_CRAGS := ["clockmoon_crag_0", "clockmoon_crag_1", "clockmoon_crag_2", "clockmoon_crag_3"]
const INK_PINES := ["inkcloud_pine_0", "inkcloud_pine_1", "inkcloud_pine_2", "inkcloud_pine_3", "inkcloud_pine_4"]
const INK_ROCKS := ["inkcloud_boulder_0", "inkcloud_boulder_1", "inkcloud_boulder_2", "inkcloud_boulder_3"]
const INK_CRAGS := ["inkcloud_crag_0", "inkcloud_crag_2", "inkcloud_crag_3"]
const CRYSTALS := ["candlestar_crystal_0", "candlestar_crystal_1", "candlestar_crystal_2", "candlestar_crystal_3"]
const SALT := ["candlestar_salt_0", "candlestar_salt_1", "candlestar_salt_2", "candlestar_salt_3"]
const SPIRES := ["candlestar_spire_0", "candlestar_spire_1", "candlestar_spire_2", "candlestar_spire_3"]
const DESERT_ROCKS := ["sandfall_slab_3", "sandfall_slab_4", "sandfall_slab_1"]
const DESERT_CRAGS := ["sandfall_crag_0", "sandfall_crag_1", "sandfall_crag_3"]
const GROUND := "ground"

const SEA := Vector4(0.10, 0, 0.035, 0.10)     ## the water of a small land: hardly a ripple

const ALL := {
	pine = {
		from = ["isles"], look = "isles", ground = GROUND, around = "water",
		hour = ["isles", "golden", {sun = Vector2(312, 20), sea = SEA}], dark = ["isles", "night"],
		grows = {
			pine = {props = PINES, n = 26, size = Vector2(0.55, 1.0), apart = 6.5, solid = 0.2, off = 2.2},
			bush = {props = BUSHES, n = 44, size = Vector2(0.7, 1.3), apart = 2.2},
			crag = {props = CRAGS, n = 9, on = "steep", size = Vector2(1.6, 3.4), apart = 9.0},
			boulder = {props = BOULDERS, n = 26, on = "shore", size = Vector2(0.6, 1.7), apart = 3.0}},
		marks = [["pavilion", 1.5, 0.0], ["pine_2", 1.7, 0.0], ["lighthouse", 0.6, 0.0], ["observatory", 0.8, 0.0]],
		living = {gulls = 14, butterflies = 12, pollen = 0.5}, air = {waves = 0.35, wind = 0.35}, lamp = "stone_lamp", stone = "rock"},
	maple = {
		from = ["isles"], look = "isles", ground = GROUND, around = "water",
		hour = ["isles", "dawn", {sun = Vector2(50, 13), sea = SEA, haze = Vector4(0.0019, 0.0085, 4.0, 1.2), wind = 0.2}], dark = ["isles", "blue"],
		palette = {grass_a = Vector3(0.115, 0.105, 0.035), grass_b = Vector3(0.300, 0.235, 0.080), straw = Vector3(0.480, 0.300, 0.110)},
		grows = {
			maple = {props = ["maple"], n = 15, size = Vector2(0.45, 0.85), apart = 9.0, solid = 0.22, off = 2.4},
			bush = {props = BUSHES, n = 26, size = Vector2(0.6, 1.1), apart = 2.4},
			crag = {props = CRAGS, n = 8, on = "steep", size = Vector2(1.5, 3.0), apart = 9.0},
			boulder = {props = BOULDERS, n = 26, on = "shore", size = Vector2(0.6, 1.7), apart = 3.0}},
		marks = [["maple", 1.35, 0.1], ["gate", 1.9, 0.0], ["bell_tower", 1.0, 0.0]],
		living = {leaves = 0.8, dragonflies = 14, paper_cranes = 5}, air = {wind = 0.4, waves = 0.2}, lamp = "stone_lamp", stone = "rock"},
	lantern = {
		from = ["isles"], look = "isles", ground = GROUND, around = "water",
		hour = ["isles", "blue", {sun = Vector2(276, -7), sea = Vector4(0.07, 0, 0.03, 0.08)}], dark = ["isles", "night"],
		grows = {
			pine = {props = PINES, n = 16, size = Vector2(0.5, 0.9), apart = 7.5, solid = 0.2, off = 2.2},
			post = {props = ["lantern_post"], n = 22, on = "way", size = Vector2(1.0, 1.15), apart = 12.0, glows = true},
			bush = {props = BUSHES, n = 44, size = Vector2(0.7, 1.3), apart = 2.2},
			boulder = {props = BOULDERS, n = 30, on = "shore", size = Vector2(0.6, 1.7), apart = 3.0}},
		marks = [["white_house", 1.4, 0.0], ["lighthouse", 0.6, 0.0], ["pavilion", 1.5, 0.0]],
		living = {fireflies = 160, white_moths = 8}, air = {crickets = 0.25, waves = 0.3}, lamp = "stone_lamp", stone = "rock"},
	bamboo = {
		from = ["celadon"], look = "celadon", ground = GROUND, around = "water",
		hour = ["celadon", "mist", {haze = Vector4(0.0026, 0.0125, 9, 1.2)}], dark = ["celadon", "moon"],
		grows = {
			bamboo = {props = ["celadon_bamboo_0", "celadon_bamboo_1", "celadon_bamboo_2"], n = 34, size = Vector2(0.55, 0.95), apart = 5.0, clump = 0.9, solid = 0.0, bodiless = true, off = 3.4},
			pillar = {props = ["celadon_pillar_0", "celadon_pillar_2"], n = 7, on = "steep", size = Vector2(1.5, 3.0), apart = 10.0},
			fern = {props = ["celadon_fern_0", "celadon_fern_1"], n = 70, size = Vector2(0.6, 1.2), apart = 1.8},
			slab = {props = ["celadon_slab_0", "celadon_slab_2"], n = 14, on = "shore", size = Vector2(0.5, 1.2), apart = 4.0},
			lotus = {props = ["celadon_lotus_0", "celadon_lotus_1"], n = 22, on = "shore", size = Vector2(0.5, 0.8), apart = 4.0}},
		marks = [["celadon_willow_1", 1.7, 0.1], ["celadon_gateway", 1.1, 0.2], ["pavilion", 1.5, 0.0]],
		living = {swallows = 10, dragonflies = 18, koi = 14, mist = 0.7}, air = {river = 0.12, wind = 0.25}, lamp = "stone_lamp", stone = "rock"},
	lotus = {
		from = ["celadon"], look = "celadon", ground = GROUND, around = "water",
		hour = ["celadon", "moon"], dark = ["celadon", "moon"],
		grows = {
			willow = {props = ["celadon_willow_0", "celadon_willow_1"], n = 14, size = Vector2(0.7, 1.15), apart = 9.0, solid = 0.2, off = 2.6},
			shrub = {props = ["celadon_shrub_0", "celadon_shrub_1"], n = 34, size = Vector2(0.7, 1.2), apart = 2.4},
			slab = {props = ["celadon_slab_0", "celadon_slab_1"], n = 10, on = "steep", size = Vector2(1.0, 2.4), apart = 8.0},
			lotus = {props = ["celadon_lotus_0", "celadon_lotus_1"], n = 60, on = "shore", size = Vector2(0.6, 1.1), apart = 3.0},
			reed = {props = ["celadon_reed_0", "celadon_reed_1"], n = 30, on = "shore", size = Vector2(0.6, 1.0), apart = 3.0}},
		marks = [["pavilion", 1.5, 0.0], ["celadon_plum", 2.0, 0.1], ["celadon_osmanthus", 1.9, 0.1]],
		living = {fireflies = 200, koi = 18, petals = 0.4}, air = {crickets = 0.35, waves = 0.2}, lamp = "stone_lamp", stone = "rock"},
	dune = {
		from = ["sandfall"], look = "sandfall", ground = "sandfall_ground", around = "land", dunes = 5.0, sand = 1.0, lush = 0.18, worn = 0.35, rough = 0.12, ledges = 0.5,
		hour = ["sandfall", "gold"], dark = ["sandfall", "stars"],
		grows = {
			palm = {props = ["sandfall_palm_0", "sandfall_palm_1", "sandfall_palm_2"], n = 14, size = Vector2(0.6, 1.0), apart = 6.0, clump = 0.9, solid = 0.18, off = 2.2},
			crag = {props = DESERT_CRAGS, n = 9, on = "steep", size = Vector2(1.6, 3.4), apart = 9.0},
			slab = {props = DESERT_ROCKS, n = 18, size = Vector2(0.6, 1.8), apart = 5.0, sink = 0.3},
			thorn = {props = ["sandfall_thorn_0", "sandfall_thorn_1"], n = 40, size = Vector2(0.7, 1.3), apart = 2.6}},
		marks = [["sandfall_arch_1", 0.62, 0.6], ["ruin_arch", 0.85, 0.2], ["sandfall_hoodoo_0", 1.5, 0.6]],
		living = {sand = 0.35, swallows = 8}, air = {wind = 0.5}, lamp = "stone_lamp", stone = "sandstone"},
	stars = {
		from = ["sandfall"], look = "sandfall", ground = "sandfall_ground", around = "land", dunes = 5.5, sand = 1.0, lush = 0.1, worn = 0.3, rough = 0.12, ledges = 0.5,
		hour = ["sandfall", "stars"], dark = ["sandfall", "stars"],
		grows = {
			poplar = {props = ["sandfall_poplar_0", "sandfall_poplar_1", "sandfall_poplar_2"], n = 8, size = Vector2(0.6, 1.0), apart = 9.0, solid = 0.2, off = 2.2},
			hoodoo = {props = ["sandfall_hoodoo_0", "sandfall_hoodoo_1", "sandfall_hoodoo_2"], n = 9, size = Vector2(0.6, 1.3), apart = 11.0, solid = 0.0, sink = 0.5},
			slab = {props = DESERT_ROCKS, n = 14, size = Vector2(0.6, 1.8), apart = 5.0, sink = 0.3}},
		marks = [["sandfall_poplar_2", 1.7, 0.2], ["whale_ribs", 1.7, 0.4], ["sandfall_arch_1", 0.62, 0.6]],
		living = {fireflies = 60, sand = 0.1}, air = {wind = 0.3, wind_high = 0.3}, lamp = "stone_lamp", stone = "sandstone"},
	fir = {
		from = ["clockmoon"], look = "clockmoon", ground = "clockmoon_ground", around = "land", lush = 0.12, worn = 0.9, rough = 0.35,
		hour = ["clockmoon", "sunrise", {fall = Vector2(0, 0.12)}], dark = ["clockmoon", "aurora"],
		grows = {
			fir = {props = FIRS, n = 38, size = Vector2(0.5, 1.0), apart = 5.5, clump = 0.8, solid = 0.28, off = 2.2},
			birch = {props = ["clockmoon_birch_0", "clockmoon_birch_1", "clockmoon_birch_2"], n = 14, size = Vector2(0.7, 1.0), apart = 4.0, solid = 0.16, off = 2.0},
			crag = {props = SNOW_CRAGS, n = 12, on = "steep", size = Vector2(1.6, 3.2), apart = 7.0},
			boulder = {props = SNOW_ROCKS, n = 24, size = Vector2(0.6, 1.8), apart = 5.0, sink = 0.2}},
		marks = [["clockmoon_great_plum", 1.05, 0.1], ["clock_house", 0.9, 0.0], ["clockmoon_fir_2", 1.7, 0.2]],
		living = {snow_up = 0.05}, air = {wind = 0.4, wind_high = 0.4}, lamp = "stone_lamp", stone = "clockmoon_rock"},
	plum = {
		from = ["clockmoon"], look = "clockmoon", ground = "clockmoon_ground", around = "land", lush = 0.1, worn = 0.9, rough = 0.35,
		hour = ["clockmoon", "moonlight", {fall = Vector2(0, 0.7), haze = Vector4(0.0014, 0.0045, 9, 1.0)}], dark = ["clockmoon", "aurora"],
		grows = {
			plum = {props = ["clockmoon_plum_0", "clockmoon_plum_1"], n = 24, size = Vector2(0.8, 1.35), apart = 5.5, clump = 0.7, solid = 0.2, off = 2.2},
			bush = {props = ["clockmoon_bush_0", "clockmoon_bush_1", "clockmoon_bush_2"], n = 26, size = Vector2(0.7, 1.2), apart = 2.6},
			crag = {props = SNOW_CRAGS, n = 11, on = "steep", size = Vector2(1.6, 3.2), apart = 7.0},
			boulder = {props = SNOW_ROCKS, n = 18, size = Vector2(0.6, 1.8), apart = 5.0, sink = 0.2}},
		marks = [["clockmoon_great_plum", 1.05, 0.1], ["bell_tower", 1.0, 0.0], ["pavilion", 1.5, 0.0]],
		living = {white_moths = 10}, air = {snowfall = 0.4, wind = 0.2}, lamp = "stone_lamp", stone = "clockmoon_rock"},
	ink = {
		from = ["inkcloud"], look = "inkcloud", ground = "inkcloud_ground", around = "cloud", lush = 0.7, worn = 0.8, rough = 0.5, ledges = 0.8,
		hour = ["inkcloud", "wash"], dark = ["inkcloud", "nightwash"],
		grows = {
			pine = {props = INK_PINES, n = 20, size = Vector2(0.6, 1.1), apart = 6.5, solid = 0.18, off = 2.2},
			bare = {props = ["inkcloud_bare_0", "inkcloud_bare_1"], n = 7, size = Vector2(0.7, 1.0), apart = 7.0, solid = 0.14, off = 2.0},
			crag = {props = INK_CRAGS, n = 12, on = "steep", size = Vector2(1.6, 3.4), apart = 8.0},
			boulder = {props = INK_ROCKS, n = 26, size = Vector2(0.6, 1.8), apart = 4.0, sink = 0.2},
			dots = {props = ["inkcloud_dots_0", "inkcloud_dots_1", "inkcloud_dots_2"], n = 40, size = Vector2(0.6, 1.1), apart = 2.6}},
		marks = [["inkcloud_pine_2", 1.7, 0.1], ["ink_pavilion", 1.3, 0.0], ["inkcloud_bare_1", 1.7, 0.1]],
		living = {ink_birds = 12, petals = 0.2, petal_color = Color(0.13, 0.14, 0.16), mist = 0.5}, air = {wind = 0.35}, lamp = "stone_lamp", stone = "inkrock"},
	inkmaple = {
		from = ["inkcloud", "isles"], look = "inkcloud", ground = "inkcloud_ground", around = "cloud", lush = 0.45, worn = 0.8, rough = 0.5, ledges = 0.8,
		hour = ["inkcloud", "wash", {ink = 0.55, saturation = 1.05}], dark = ["inkcloud", "nightwash"],
		grows = {
			maple = {props = ["maple"], n = 10, size = Vector2(0.45, 0.8), apart = 11.0, solid = 0.22, off = 2.4},
			bare = {props = ["inkcloud_bare_0", "inkcloud_bare_1"], n = 12, size = Vector2(0.7, 1.1), apart = 6.0, solid = 0.14, off = 2.0},
			crag = {props = INK_CRAGS, n = 12, on = "steep", size = Vector2(1.6, 3.4), apart = 8.0},
			boulder = {props = INK_ROCKS, n = 26, size = Vector2(0.6, 1.8), apart = 4.0, sink = 0.2}},
		marks = [["maple", 1.35, 0.1], ["gate", 1.9, 0.0]],
		living = {leaves = 0.55, ink_birds = 8, mist = 0.5}, air = {wind = 0.35}, lamp = "stone_lamp", stone = "inkrock"},
	goldleaf = {
		from = ["inkcloud"], look = "inkcloud", ground = "inkcloud_ground", around = "cloud", lush = 0.6, worn = 0.8, rough = 0.5, ledges = 0.8,
		hour = ["inkcloud", "goldleaf"], dark = ["inkcloud", "nightwash"],
		grows = {
			pine = {props = INK_PINES, n = 22, size = Vector2(0.6, 1.1), apart = 6.5, solid = 0.18, off = 2.2},
			bamboo = {props = ["inkcloud_bamboo_0", "inkcloud_bamboo_1", "inkcloud_bamboo_2"], n = 12, size = Vector2(0.8, 1.2), apart = 5.0, clump = 0.9, off = 3.0},
			crag = {props = INK_CRAGS, n = 12, on = "steep", size = Vector2(1.6, 3.4), apart = 8.0},
			boulder = {props = INK_ROCKS, n = 22, size = Vector2(0.6, 1.8), apart = 4.0, sink = 0.2}},
		marks = [["inkcloud_pine_2", 1.7, 0.1], ["ink_pavilion", 1.3, 0.0], ["inkcloud_plum", 2.0, 0.1]],
		living = {ink_birds = 16, mist = 0.4}, air = {wind = 0.35}, lamp = "stone_lamp", stone = "inkrock"},
	mirror = {
		from = ["candlestar"], look = "candlestar", ground = "candlestar_ground", around = "water", lush = 0.0, worn = 0.8, rough = 0.2, ledges = 0.7, pools = 1.0, heavens = true,
		hour = ["candlestar", "river"], dark = ["candlestar", "deep"],
		grows = {
			tree = {props = CRYSTALS, n = 14, size = Vector2(0.6, 1.1), apart = 8.0, solid = 0.0, off = 3.0},
			spire = {props = SPIRES, n = 14, size = Vector2(0.8, 1.7), apart = 5.0, solid = 0.0, off = 2.2},
			salt = {props = SALT, n = 34, on = "shore", size = Vector2(0.6, 1.5), apart = 2.6},
			reed = {props = ["candlestar_reed_0", "candlestar_reed_1", "candlestar_reed_2"], n = 30, on = "shore", size = Vector2(0.6, 1.1), apart = 2.4},
			flower = {props = ["candlestar_flower_0", "candlestar_flower_1", "candlestar_flower_2"], n = 70, size = Vector2(0.8, 1.6), apart = 1.8}},
		marks = [["candlestar_crystal_2", 1.7, 0.2], ["candlestar_wick", 0.75, 0.6], ["pavilion", 1.5, 0.0]],
		living = {glowing_fish = 40, white_moths = 14, paper_cranes = 6}, air = {stars = 0.5, wind = 0.1}, lamp = "candlestar_lantern", stone = "crystal"},
	salt = {
		from = ["candlestar"], look = "candlestar", ground = "candlestar_ground", around = "water", lush = 0.0, worn = 0.7, rough = 0.2, ledges = 0.7, pools = 1.0, heavens = true,
		hour = ["candlestar", "morning"], dark = ["candlestar", "deep"],
		grows = {
			tree = {props = CRYSTALS, n = 12, size = Vector2(0.6, 1.1), apart = 8.0, solid = 0.0, off = 3.0},
			spire = {props = SPIRES, n = 18, size = Vector2(0.8, 1.9), apart = 5.0, solid = 0.0, off = 2.2},
			salt = {props = SALT, n = 40, on = "shore", size = Vector2(0.6, 1.6), apart = 2.6},
			flower = {props = ["candlestar_flower_0", "candlestar_flower_1", "candlestar_flower_2"], n = 60, size = Vector2(0.8, 1.6), apart = 1.8}},
		marks = [["candlestar_wick", 0.75, 0.6], ["candlestar_crystal_1", 1.7, 0.2], ["pavilion", 1.5, 0.0]],
		living = {paper_cranes = 8}, air = {wind = 0.25}, lamp = "candlestar_lantern", stone = "crystal"},
	snowdune = {
		from = ["sandfall", "isles"], look = "sandfall", ground = "sandfall_ground", around = "land", dunes = 5.0, sand = 1.0, lush = 0.0, worn = 0.3, rough = 0.12, ledges = 0.5,
		hour = ["sandfall", "dawn", {fall = Vector2(0, 0.9), haze = Vector4(0.0030, 0.0075, 9, 1.2), sun_col = Vector3(2.3, 1.55, 1.15), cloud = Vector3(0.6, 1.4, 2.8), exposure = 1.0}], dark = ["sandfall", "stars", {fall = Vector2(0, 0.9)}],
		grows = {
			pine = {props = PINES, n = 20, size = Vector2(0.5, 0.95), apart = 8.0, solid = 0.2, off = 2.2},
			slab = {props = DESERT_ROCKS, n = 16, size = Vector2(0.6, 1.8), apart = 5.0, sink = 0.3},
			crag = {props = DESERT_CRAGS, n = 8, on = "steep", size = Vector2(1.6, 3.2), apart = 9.0}},
		marks = [["pine_2", 1.7, 0.1], ["whale_ribs", 1.7, 0.4], ["pavilion", 1.5, 0.0]],
		living = {}, air = {snowfall = 0.4, wind = 0.3}, lamp = "stone_lamp", stone = "sandstone"},
	plumsalt = {
		from = ["candlestar", "celadon"], look = "candlestar", ground = "candlestar_ground", around = "water", lush = 0.0, worn = 0.7, rough = 0.2, ledges = 0.7, pools = 1.0, heavens = true,
		hour = ["candlestar", "lean"], dark = ["candlestar", "deep"],
		grows = {
			plum = {props = ["celadon_plum"], n = 18, size = Vector2(0.8, 1.5), apart = 6.5, solid = 0.18, off = 2.4},
			spire = {props = SPIRES, n = 12, size = Vector2(0.8, 1.6), apart = 5.0, solid = 0.0, off = 2.2},
			salt = {props = SALT, n = 40, on = "shore", size = Vector2(0.6, 1.6), apart = 2.6}},
		marks = [["celadon_plum", 2.2, 0.1], ["celadon_gateway", 1.1, 0.2], ["pavilion", 1.5, 0.0]],
		living = {petals = 0.7, white_moths = 8, paper_cranes = 4}, air = {wind = 0.25}, lamp = "candlestar_lantern", stone = "crystal"},
	sandbamboo = {
		from = ["celadon", "sandfall"], look = "sandfall", ground = "sandfall_ground", around = "land", dunes = 3.5, sand = 1.0, lush = 0.0, worn = 0.4, rough = 0.12, ledges = 0.5,
		hour = ["celadon", "dusk", {haze = Vector4(0.0018, 0.0070, 9, 1.1)}], dark = ["sandfall", "stars"],
		palette = {sand_a = Vector3(0.520, 0.470, 0.390), sand_b = Vector3(0.700, 0.650, 0.560), rock_warm = Vector3(0.330, 0.300, 0.260), rock_cool = Vector3(0.150, 0.140, 0.135), rock_seam = Vector3(0.480, 0.430, 0.350)},
		grows = {
			bamboo = {props = ["celadon_bamboo_0", "celadon_bamboo_1", "celadon_bamboo_2"], n = 34, size = Vector2(0.5, 0.95), apart = 5.0, clump = 1.0, solid = 0.0, bodiless = true, off = 3.4},
			slab = {props = ["celadon_slab_0", "celadon_slab_1", "celadon_slab_2"], n = 16, size = Vector2(0.6, 1.7), apart = 7.0, sink = 0.3},
			crag = {props = ["celadon_pillar_0", "celadon_pillar_1"], n = 7, on = "steep", size = Vector2(1.6, 3.0), apart = 9.0}},
		marks = [["celadon_gateway", 1.1, 0.2], ["pavilion", 1.5, 0.0], ["celadon_pine_2", 1.2, 0.1]],
		living = {swallows = 10, leaves = 0.2, leaf_color = Color(0.45, 0.50, 0.25)}, air = {wind = 0.35}, lamp = "stone_lamp", stone = "rock"},
}


## The moods a traveller may meet who has seen these worlds.
static func known(seen: Array) -> Array[String]:
	var out: Array[String] = []
	for m: String in ALL:
		if (ALL[m].from as Array).all(func(w: String) -> bool: return w in seen):
			out.append(m)
	return out
