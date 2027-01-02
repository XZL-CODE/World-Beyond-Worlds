extends "res://worlds/sandfall/world.gd"
## Who lives in the Sandfall and what happens there: a map the wind rubs out, a ring that turns the sun, a coal carried through
## gusts, bells over running sand, and a ray that swims in the dunes.

const Sundial := preload("res://worlds/sandfall/sundial.gd")
const Ember := preload("res://worlds/sandfall/ember.gd")
const Canyon := preload("res://worlds/sandfall/canyon.gd")
const Slide := preload("res://worlds/sandfall/slide.gd")
const Devil := preload("res://worlds/sandfall/devil.gd")

const Caravan := preload("res://worlds/celadon/passer.gd")

const PEOPLE := {
	shasha = {robe = 0xB98E4E, under = 0xE6DCC4, trim = 0x6F5B7A, hat = "buns", size = 0.72, age = 0.0, eyes = "wide", cheeks = 0xD99A7E, freckles = true, cut = "short", scarf = 0x5F7F86, hold = "staff"},
	tuoling = Caravan.LOOK,
	laotuo = {beast = "camel_lying", size = 1.4},
	jing = {robe = 0x9A7E5C, under = 0xC9B898, hat = "bald", beard = 0.12, age = 0.7, wrinkles = true, eyes = "smile", brows = "soft", cut = "short", girth = 1.08, nose = true, cheeks = 0xCF9A7A},
	liu = {robe = 0x4E6468, under = 0xD8CDB4, trim = 0xA9804A, hat = "bun", hair = 0x3A241C, apron = 0x6A4630, eyes = "dot", brows = "stern", age = 0.35, sleeve = 0.02, sash = 0x3C332C},
}
const PLACES := {sundial = ["sundial"], ember = ["ember_start", "ember_2", "ember_4", "ember_5", "ember_end"], canyon = ["canyon_in", "canyon_2", "canyon_3", "canyon_4", "canyon_5", "canyon_6", "hall"]}
const RED := Color(1.04, 0.88, 0.80)    ## makes pale stone belong to the canyon
const PALE := Color(1.20, 1.03, 0.82)    ## and to the pale rock in the west
const COURT := Vector3(0, 27.83, 399.4)
const DEVILS := [[Vector3(326, 0, -327), 52.0], [Vector3(30, 0, -176), 84.0]]      ## where sand is whirled up, and how far
const STONES: Array[String] = ["stone_a", "stone_b", "stone_c"]
const HOME := Vector3(-311, 0, 174.5)  ## the clay house at the oasis: on level ground, for one can go in

var sundial: Sundial
var ember: Ember
var canyon: Canyon
var slide: Slide
var court: Prop
var hall: Prop
var well: Prop
var kiln: Prop
var _map: MeshInstance3D
var _map_mat: ShaderMaterial
var _map_at: Vector3
var _plinth: Vector3
var _words: Spot
var _bell: Node3D
var _tolls := 0.0
var devils: Array[Devil] = []
var _borne := 0                       ## how many of them have carried the traveller up
var _awake := false
var _riding := false
var _wind := 0.0


func props() -> Array[String]:
	return super() + (["ruin_court", "ruin_hall", "ruin_arch", "ruin_column", "ruin_column_broken", "ruin_column_fallen", "stone_table", "tray", "stone_head", "stone_head_b", "stone_head_c", "camel_whole", "tent_a", "tent_b",
		"camel", "camel_lying", "camel_head", "camel_tail", "camel_bell", "sundial_floor", "sundial_gnomon", "sundial_ring", "shelter", "coal", "canyon_slab", "glass_kiln", "glass_rack",
		"well_dig", "bucket_old", "map_stone", "carpet", "oasis_house", "bell", "bell_frame", "manta"] as Array[String])


func lay() -> void:
	await super()
	_court()
	await breathe()
	_oasis()
	await breathe()
	_sundial()
	await breathe()
	_ember_road()
	await breathe()
	_canyon()
	await breathe()
	_dune()
	_dust_devils()
	_corners()
	await breathe()
	_lights()
	_people()


## ------------------------------------------------------------------ places

## The walled court where the valley stands on its table, and the map on the ground beside the first lamp.
func _court() -> void:
	court = put("ruin_court", COURT, 0.0)
	put("stone_table", _table(), 0.0)
	put("ruin_column_fallen", at(-15, 372), 0.7)
	put("ruin_column_broken", at(9, 374), 0.2)
	put("ruin_column", at(-9.5, 377), 0.0)
	_map_at = COURT + Vector3(2.7, 0.0, -9.6)
	_map_at.y = land.y_at(_map_at.x, _map_at.z) + 0.14
	var m := PlaneMesh.new()
	m.size = Vector2.ONE * 3.7
	_map_mat = ShaderMaterial.new()
	_map_mat.shader = load("res://shaders/sandfall_story_map.gdshader")
	_map = MeshInstance3D.new()
	_map.mesh = m
	_map.material_override = _map_mat
	_map.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_map.position = _map_at
	add_child(_map)
	if Game.has("folk", "shasha"):
		_weigh_down()


func _table() -> Vector3:
	return COURT + Vector3(0, 0.125, 3.5)


## The three stones lie on the map, and it stays.
func _weigh_down() -> void:
	for i in 3:
		var a := -0.6 + TAU * i / 3.0
		put("map_stone", _map_at + Vector3(sin(a), 0.0, cos(a)) * 1.72, a, 1.0, false)


func _oasis() -> void:
	var o := place("oasis")
	put("oasis_house", at(HOME.x, HOME.z, 0.1), toward(HOME, o))
	put("tent_a", at(-288.5, 177.5, 0.2), toward(Vector3(-288.5, 0, 177.5), o))
	put("tent_b", at(-300, 174.5, 0.1), toward(Vector3(-300, 0, 174.5), o))
	_strings(rooms.oasis_house, [1.0, 1.125, 1.5, 1.6875, 1.5, 1.125] as Array[float], 0.24)
	_strings(rooms.tent_a, [1.5, 1.25, 1.125, 1.0, 0.75, 1.0] as Array[float], 0.36)
	put("carpet", at(-293.2, 183.6, 0.03), 0.4, 1.0, false)
	put("camel_whole", at(-279, 183), 1.9)
	put("camel_whole", at(-276.5, 188), 2.3)
	put("camel_whole", at(-280, 192.5), 1.4)
	put("pot_tall", at(-294.4, 177.6), 0.4)
	put("pot_tall", at(-294.0, 176.6), 1.9)
	put("basket", at(-296, 172), 1.0)
	put("crate", at(-283.4, 179.6), 0.6)
	put("ruin_arch", place("arch"), PI * 0.5)
	put("ruin_column_broken", at(-150, 201), 0.6)
	put("ruin_column_fallen", at(-172, 224), 1.9)
	for i in 3:
		var h := place("head_%d" % (i + 1))
		put(["stone_head_b", "stone_head", "stone_head_c"][i], h, toward(h, at(-146, 340)) + [0.18, -0.05, -0.22][i], [0.92, 1.08, 0.86][i])
	well = put("well_dig", place("well"), toward(place("well"), place("lamp_3")))
	kiln = put("glass_kiln", place("glassblower"), toward(place("glassblower"), at(220, 146)))
	put("glass_rack", at(218.5, 156), toward(Vector3(218.5, 0, 156), at(222, 148)))


## An instrument somebody left in a room: a few notes, as many as one finds without having learned it.
func _strings(r: Room, notes: Array[float], beat: float) -> void:
	r.does("play_n_pluck", func() -> void:
		var s: Spot = r.spots["play_n_pluck"]
		r._face(player, s.global_position)
		player.figure.play("pulse")
		for n in notes:
			Sound._voice("n_pluck", Sound._pick("n_pluck"), s.global_position + Vector3.UP, -3.0, n)        # play() would put it out of tune
			await get_tree().create_timer(beat, false).timeout
			if not is_inside_tree():
				return)


func _sundial() -> void:
	var here := place("sundial") + Vector3.UP * 0.13
	var yaw := 0.0
	var floor_ := put("sundial_floor", here, yaw)
	sundial = Sundial.new()
	add_child(sundial)
	var found := 0
	while found < 3 and Game.has("story", "sandfall.sign_%d" % (found + 1)):
		found += 1
	sundial.setup(self, floor_, yaw, found, found >= 3 or Game.has("story", "sandfall.sundial") or Game.has("beacon", "sundial"))
	sundial.read = Game.has("story", "sandfall.plinth")
	sundial.solved.connect(_on_sundial)
	_plinth = floor_.at("read").origin
	beacon("sundial", floor_.at("beacon").origin, floor_.at("beacon").basis.get_euler().y, sundial.done)
	_words = Spot.new("sandfall.use.read", 2.2, _read_plinth)
	_words.rank = -1 if sundial.read or sundial.done else 2
	_words.position = _plinth
	add_child(_words)


func _read_plinth() -> void:
	player.hold(true)
	await Ui.talk(null, ["sandfall.plinth.1", "sandfall.plinth.2", "sandfall.plinth.3"] as Array[String])
	player.hold(false)
	sundial.read = true
	_words.rank = -1
	Game.note("story", "sandfall.plinth", Vector3.INF, 0)


func _on_sundial() -> void:
	Game.note("story", "sandfall.sundial", Vector3.INF, 25)
	Ui.toast("sandfall.toast.sundial")
	beacons.sundial.open()


func _ember_road() -> void:
	var over := Game.has("story", "sandfall.ember") or Game.has("beacon", "ember")
	var far := 0
	for i in range(1, 6):
		if Game.has("story", "sandfall.ember_%d" % i):
			far = i
	ember = Ember.new()
	add_child(ember)
	ember.setup(self, [_stone(-262, 16, 0.3), _stone(-318, -17, 1.4), _stone(-379, -57, 2.2), _stone(-421, -119, 0.8), _stone(-416, -176, 1.8),
		_stone(-405, -233, 0.4), _stone(-414, -262, 2.6)], far, over)
	ember.reached.connect(func(_i: int) -> void: Ui.toast("sandfall.toast.brazier"))
	ember.arrived.connect(_on_coal)
	_plank_road(land.lines.ember_end, place("ember_end"), -1.0, PALE)
	beacon("ember", place("ember_end"), 0.6, over)
	# the way down from the fire passes a cleft in the rock: fallen slabs lead out of it again
	for q: Array in [[Vector3(-327.0, 37.0, -287.6), 0.3], [Vector3(-328.6, 38.1, -286.3), 0.9], [Vector3(-326.4, 38.3, -285.9), -0.4]]:
		put("canyon_slab", q[0], q[1]).set_tint(PALE)


## A slab standing on the road's windward side.
func _stone(x: float, z: float, yaw: float) -> Array:
	var p := Vector3(x, 0, z) - Ember.WIND * 1.7
	return ["sandfall_slab_%d" % [1, 4, 3][int(absf(x)) % 3], at(p.x, p.z, 0.7), yaw, 2.3]


func _on_coal() -> void:
	Game.note("story", "sandfall.ember", Vector3.INF, 25)
	var b: Beacon = beacons.ember
	await ember.give(b.global_position + Vector3.UP * 1.5)
	if not is_inside_tree():
		return
	Fx.burst("light", b.global_position + Vector3.UP * 1.6, {size = 1.5})
	b.open()
	# over the great fire to the small ones along the road one has come
	await _pause(0.9)
	if not is_inside_tree():
		return
	var h := b.global_position
	var back := ember.hearth(5) - h
	back.y = 0.0
	back = back.normalized()
	player.hold(true)
	Ui.quiet(true)
	player.cam.shot(view(h - back * 13.0 + Vector3.UP * 5.0, h + back * 20.0 + Vector3.UP * 3.0), view(h - back * 19.0 + Vector3.UP * 13.0, h + back * 40.0), 4.8, 54.0)
	for i in range(5, -1, -1):
		await _pause(0.45)
		if not is_inside_tree():
			return
		Fx.burst("sparks", ember.hearth(i), {size = 2.4})
		Sound.note("n_bell", (5 - i) * 2, h, -4.0 - i)
	await _pause(1.6)
	Ui.quiet(false)
	player.hold(false)
	player.cam.release(1.4)


func _canyon() -> void:
	var h := place("hall")
	hall = put("ruin_hall", h, toward(h, place("canyon_6")))
	var bells := {}
	for i in range(1, 6):
		if Game.has("story", "sandfall.bell_%d" % i):
			bells[i] = true
	canyon = Canyon.new()
	add_child(canyon)
	canyon.setup(self, bells)
	canyon.rung.connect(_on_bell)
	for i in 5:
		var s := canyon.steps(i)
		for k in s.size() - 1:
			way.bridge(s[k], s[k + 1], 1.0)
	_plank_road(land.lines.hall, place("hall"), 1.0, RED)
	beacon("canyon", hall.at("beacon").origin, hall.rotation.y, bells.size() >= 5 or Game.has("beacon", "canyon"))
	if bells.size() >= 5:
		_warm_hall(0.0)


## From the canyon's rim back into the west one is carried: rising sand at the rim, and more of it halfway.
func _dust_devils() -> void:
	for i in DEVILS.size():
		var foot: Vector3 = DEVILS[i][0]
		var d := Devil.new(4.5, DEVILS[i][1])
		d.position = at(foot.x, foot.z)
		add_child(d)
		way.lift(d.position, d.height)
		devils.append(d)
		var up: Array[Vector3] = []
		for k in 13:
			var a := k * 0.9
			up.append(d.position + Vector3(cos(a) * 1.8, d.height * (0.10 + 0.066 * k), sin(a) * 1.8))
		glimmers_along("devil_%d" % i, up, 7)


## The dust devil that is next on the way west, for whoever stands at the first or hangs in the air. Nobody is sent back to one.
func _carried(most: int) -> Dictionary:
	if Game.can("fly") or _borne >= most:
		return {}
	var d := devils[_borne]
	var off := player.global_position - d.global_position
	var far := Vector2(off.x, off.z).length()
	if far < d.radius + 2.0 and off.y > d.height * 0.72:
		_borne += 1
		return _carried(most)
	var aloft := player.mode in [Player.Mode.GLIDE, Player.Mode.AIR] and player.global_position.y > land.y_at(player.global_position.x, player.global_position.z) + 6.0      # a hop is not a flight
	if off.x < -30.0 or far > (75.0 if _borne == 0 else 400.0 if aloft else 90.0):
		return {}
	return {text = "sandfall.goal.devil.first" if _borne == 0 else "sandfall.goal.devil.next", at = d.global_position + Vector3.UP * (1.0 if _borne == 0 or not aloft else 26.0)}


## Where a way has come away from its rock, slabs on beams let into the wall carry it on. wall: 1 when the rock is on the far side from mid, -1 when mid lies in it.
func _plank_road(p: PackedVector3Array, mid: Vector3, wall: float, stone: Color) -> void:
	var c := Curve3D.new()
	c.bake_interval = 0.5
	for q in p:
		c.add_point(q)
	var s := 0.0
	var last := Vector3.INF
	var over := false
	while s < c.get_baked_length() - 2.0:
		var a := c.sample_baked(s)
		var out := Vector3(a.x - mid.x, 0, a.z - mid.z).normalized() * wall
		var bare := a.y - land.y_at(a.x, a.z) > 0.25
		var rim := a - out * 0.95
		var gap := bare or a.y - land.y_at(rim.x, rim.z) > 0.8          # or a trail narrower than a slab
		if gap or over:
			var ahead := (c.sample_baked(s + 1.2) - c.sample_baked(maxf(s - 1.2, 0.0))).normalized()
			var b := Basis.looking_at(ahead) * Basis(Vector3.UP, PI * 0.5)
			var slab := put("canyon_slab", a if bare else a + Vector3.UP * 0.07, 0.0)
			slab.basis = b
			slab.set_tint(stone)
			var beam := MeshInstance3D.new()
			var box := BoxMesh.new()
			box.size = Vector3(0.26, 0.26, 3.6)
			beam.mesh = box
			beam.material_override = Mats.of("wood")
			beam.set_instance_shader_parameter("i_tint", Color(0.60, 0.46, 0.34))
			add_child(beam)
			beam.look_at_from_position(a + Vector3.DOWN * 0.62 + out * 0.5, a + Vector3.DOWN * 0.62 + out * 4.0)
			# what fell from here lies below, so that nobody looks for a way up through it
			var fell := a - out * 2.7
			if bare:
				put("sandfall_slab_%d" % (1 + int(s) % 4), at(fell.x, fell.z, 0.5), s, 2.1).set_tint(stone)
		if last.is_finite():
			way.bridge(last, a, 0.0, true)
		over = gap
		last = a
		s += 2.3


func _on_bell(n: int) -> void:
	if n < 5:
		Ui.toast("sandfall.toast.bells", {n = n})
		return
	Ui.toast("sandfall.toast.hall")
	_answer()


## The hall glows from within, so that one sees it from afar in the red shade.
func _warm_hall(seconds: float) -> void:
	for q: Vector3 in [Vector3(0, 4.2, 0), Vector3(0, 2.4, 7.0)]:
		var l := OmniLight3D.new()
		l.position = hall.at("beacon") * q
		l.light_color = Color(1.0, 0.68, 0.34)
		l.omni_range = 19.0
		l.omni_attenuation = 1.2
		l.light_specular = 0.2
		l.light_volumetric_fog_energy = 2.0
		add_child(l)
		l.light_energy = 0.0
		var t := l.create_tween()
		t.tween_property(l, "light_energy", 5.0, seconds).set_trans(Tween.TRANS_SINE)


## The hall answers the last bell: a short look at it, over the canyon's rim.
func _answer() -> void:
	await until(func() -> bool: return not is_inside_tree() or player.is_on_floor() and not player.held)
	if not is_inside_tree():
		return
	var b: Beacon = beacons.canyon
	var h := b.global_position
	player.hold(true)
	Ui.quiet(true)
	var down := (place("canyon_6") - h).normalized()
	var up := down.cross(Vector3.UP)
	player.cam.shot(view(h + down * 46.0 + Vector3.UP * 26.0 + up * 6.0, h + Vector3.UP * 3.0), view(h + down * 22.0 + Vector3.UP * 9.0 + up * 5.0, h + Vector3.UP * 3.5), 5.0, 50.0)
	_warm_hall(2.2)
	for i in 5:
		Sound.note("n_bell", i * 2, h, -2.0 - i)
		await _pause(0.22)
	await _pause(0.6)
	b.open()
	await _pause(2.6)
	Ui.quiet(false)
	player.hold(false)
	player.cam.release(1.2)


## The top of the great dune: a bell, a drum, a carpet to go down on, and the thread itself.
func _dune() -> void:
	var post := put("bell_frame", _top(6.5, 7.5), 0.5, 1.1, false)
	_bell = Node3D.new()
	_bell.position = post.position + Vector3.UP * post.data.marks.bell.origin.y * 1.1
	_bell.rotation.y = 0.5
	add_child(_bell)
	var bronze := Prop.make("bell", false)
	bronze.scale = Vector3.ONE * 2.1
	_bell.add_child(bronze)
	var s := Spot.new("sandfall.use.bell", 2.4, _toll)
	s.position = post.position
	add_child(s)
	var t := Spot.new("sandfall.use.touch", 5.2, _touch)
	t.position = _top(0, 0)
	add_child(t)
	slide = Slide.new()
	add_child(slide)
	slide.setup(self, _top(-5.0, 8.5), PI)
	keepsake("hand_drum", "hand_drum", _top(9.0, -3.0), 1.0)


func _top(x: float, z: float) -> Vector3:
	return at(x, z)


func _toll() -> void:
	player.figure.play("pick")
	await _pause(0.3)
	_tolls = 1.0
	var b := _bell.global_position
	Sound.note("n_bell", 0, b, 5.0)
	Sound.note("n_bell", 4, b, 0.0)
	Fx.ring(land.ground(b.x, b.z) + Vector3.UP * 0.3, 40.0, Color(0.95, 0.78, 0.52), 3.2)
	for i in 6:
		var a := TAU * i / 6.0
		Fx.burst("sand", at(b.x + cos(a) * 5.0, b.z + sin(a) * 5.0, 0.3), {size = 1.6, dir = Vector3(cos(a), 0.5, sin(a))})
	if Game.note("story", "sandfall.toll", b, 20):
		await Ui.talk(null, ["sandfall.dune.bell"] as Array[String])
	await _pause(0.8)


func _touch() -> void:
	player.hold(true)
	player.figure.play("point")
	var p := _top(0, 0) + Vector3.UP * 1.3
	player.figure.gaze = p + Vector3.UP * 14.0
	await _pause(0.5)
	Sound.play("step_sand_3", p, 2.0, 0.8)
	Sound.note("n_chime", 6, p, -4.0)
	Fx.burst("sand", player.figure.point("right"), {size = 1.0, dir = Vector3.UP})
	Fx.burst("light", player.figure.point("right"), {size = 0.8})
	var eye := player.global_position
	var out := (eye - _top(0, 0)).normalized()
	player.cam.shot(player.cam.global_transform, view(eye + out * 3.4 + Vector3.UP * 0.7, p + Vector3.UP * 5.5), 1.6, 56.0)
	await Ui.talk(null, ["sandfall.dune.touch.1", "sandfall.dune.touch.2"] as Array[String])
	Game.note("story", "sandfall.touch", p, 20)
	player.figure.gaze = Vector3.INF
	player.cam.release(1.4)
	player.hold(false)


func _on_stone(_id: String) -> void:
	Ui.toast("sandfall.toast.stones", {"n": Game.bag.get("map_stone", 0)})


## Things that lie where one would otherwise not look.
func _corners() -> void:
	for q: Array in [["stone_a", at(-326, 249, 0.02)], ["stone_b", at(279.5, -99, 0.02)], ["stone_c", at(110, -341, 0.02)]]:
		if not Game.has("item", q[0]):
			pickup(q[0], "map_stone", "map_stone", q[1], 0.7).picked.connect(_on_stone)
	if not Game.has("item", "camel_bell"):
		pickup("camel_bell", "camel_bell", "camel_bell", at(-142, 203.5, 0.05), 0.4)
	if not Game.has("item", "bucket"):
		pickup("bucket", "bucket", "bucket_old", at(-147, 361.5, 0.05), 0.4)
	keepsake("bottle", "bottle", at(219.5, 151.5), 0.4)
	keepsake("shell", "shell", at(-98, -318), 0.4)
	keepsake("teacup", "teacup", hall.at("altar").origin, hall.rotation.y)
	# for whoever climbs: the dune behind the oasis, a needle, a table of stone, the horn over the canyon, the roof of the rocks
	peak("dune", at(-265, 129, -0.1), 0.8, 1.2).with("camel_bell", 1.0, 0.7, 0.5)
	peak("needle", Vector3(345.6, 39.3, 317.0), 0.0, 1.2).hang("hand_lantern", 2.2)
	peak("table", Vector3(-389.6, 43.0, 352.2), 2.4, 1.3).with("pot", 1.2, 0.5)
	peak("horn", Vector3(426.3, 83.4, -304.5), 1.0, 1.4).hang("wind_chime", 2.6)
	peak("roof", at(448.5, -46.5, -0.1), 0.4, 1.4).with("bench", 1.8, 0.6, 1.2)
	vista("a", place("vista_a"), at(-298, 228, 4))
	vista("b", place("vista_b"), Vector3(350, 30, -110))
	vista("c", place("vista_c"), Vector3(180, 90, -900))
	vista("d", at(198, 268.5), Vector3(584, 73, 165))            # the sundial, and right beside it the clock in the sky


## ------------------------------------------------------------------ lamps, silence, light

func _lights() -> void:
	for i in range(1, 13):
		var p := place("lamp_%d" % i)
		if i == 1:
			p = at(6.6, 390.6, 0.03)
		lamp(str(i), p, toward(p, Vector3.ZERO))
	hush.add("court", at(228, 243), 17.0, 4, 1)
	hush.add("ember", place("ember_start") + Vector3(4, 0, 3), 19.0, 4, 1)
	hush.add("gorge", canyon.bank(0), 18.0, 4, 1)
	hush.add("heads", place("heads") + Vector3(4, 0, -8), 17.0, 3, 1)

	glimmers_on("first", 8, 0.10, 0.98)
	glimmers_on("sundial", 7, 0.06, 0.92)
	glimmers_on("glassblower", 5, 0.15, 0.9)
	glimmers_on("summit", 8, 0.12, 0.98)
	glimmers_on("oasis", 5, 0.1, 0.9)
	glimmers_on("rim", 6, 0.1, 0.95)
	glimmers_on("ember_0", 5, 0.2, 0.9)
	# where a dash is wanted: long low arcs over the running sand
	for i in 5:
		var s := canyon.steps(i)
		var k := maxi(Canyon.ROWS[i].find("-"), 0) + 1
		var a := s[k]
		var b := s[k + 1]
		glimmers_along("dash_%d" % i, [a + Vector3.UP * 1.5, a.lerp(b, 0.5) + Vector3.UP * 2.5, b + Vector3.UP * 1.5] as Array[Vector3], 4)
	# up the last rock, once the wind is behind
	glimmers_on("ember_end", 7, 0.45, 0.97)
	glimmers_round("pool", place("pool"), 41.0, 7, 1.2)
	glimmers_along("arch", [place("arch") + Vector3(0, 4, 7), place("arch") + Vector3(0, 17.5, 0), place("arch") + Vector3(0, 4, -7)] as Array[Vector3], 5)
	glimmers_along("down", [_top(-7, 14) + Vector3.UP, at(-22, 40, 1.1), at(-34, 72, 1.1), at(-44, 108, 1.1)] as Array[Vector3], 6)


## ------------------------------------------------------------------ people

func _people() -> void:
	var here := _map_at + Vector3(-1.0, 0, -2.3)
	here.y = land.y_at(here.x, here.z) + 0.05
	var shasha := folk("shasha", PEOPLE.shasha, here, toward(here, _map_at))
	shasha.on_talk = _talk_shasha
	shasha.does = "work"
	shasha.gesture = "point"
	var o := place("oasis")
	var tuoling := folk("tuoling", PEOPLE.tuoling, at(-293, 182), toward(Vector3(-293, 0, 182), o))
	tuoling.on_talk = _talk_tuoling
	tuoling.does = "sit"
	tuoling.routine = [{at = at(-293, 182), wait = 34.0, does = "sit", yaw = toward(Vector3(-293, 0, 182), Vector3(-280, 0, 200))},
		{at = at(-306, 190), wait = 26.0, does = "stand", yaw = toward(Vector3(-306, 0, 190), place("pool"))}]
	var laotuo := folk("laotuo", PEOPLE.laotuo, at(-285, 184.5), toward(Vector3(-285, 0, 184.5), Vector3(-296, 0, 192)))
	laotuo.on_talk = _talk_laotuo
	var w := place("well")
	var jing := folk("jing", PEOPLE.jing, well.at("inside").origin + Vector3.DOWN * 0.72, toward(w, place("lamp_3")))
	jing.on_talk = _talk_jing
	jing.does = "work"
	jing.gesture = "wave"
	var g := kiln.at("bench").origin - kiln.basis.z * 1.0
	g.y = land.y_at(g.x, g.z)
	var liu := folk("liu", PEOPLE.liu, g, toward(g, kiln.at("bench").origin))
	liu.on_talk = _talk_liu
	liu.does = "work"
	_marks()


## Who needs something now.
func _marks() -> void:
	people.shasha.wants = Game.count("lamp") > 0 and (not Game.can("dash") or not Game.has("folk", "shasha") and Game.bag.get("map_stone", 0) >= 3)
	people.tuoling.wants = Game.can("dash") and not Game.has("folk", "tuoling")
	people.jing.wants = Game.can("dash") and not Game.has("folk", "jing")
	people.liu.wants = Game.can("dash") and not Game.has("folk", "liu")


## Is the one within earshot of the other?
func near_folk(a: String, b: String) -> bool:
	return people[a].global_position.distance_to(people[b].global_position) < 13.0


## Lines that belong to a time: the first meeting in a later round, and the day the beacons all burn.
func _said_already(f: Folk) -> bool:
	if Game.cycle > 1 and not Game.has("story", "sandfall.again_" + f.id):
		Game.note("story", "sandfall.again_" + f.id, Vector3.INF, 0)
		await f.say("sandfall.%s.again." % f.id)
	if may_leave() and Text.has("sandfall.%s.late.1" % f.id) and not Game.has("story", "sandfall.late_" + f.id):
		Game.note("story", "sandfall.late_" + f.id, Vector3.INF, 0)
		await f.say("sandfall.%s.late." % f.id)
		return true
	return false


func _talk_shasha() -> void:
	var f: Folk = people.shasha
	if Game.count("lamp") == 0:
		await f.say("sandfall.shasha.dark.")
	elif not Game.can("dash"):
		if Game.cycle > 1:
			await f.say("sandfall.shasha.again.")
		await f.say("sandfall.shasha.hello.")
		await _rub_out()
		await f.say("sandfall.shasha.gone.")
		f.figure.play("pick")
		await f.say("sandfall.shasha.gift.")
		await gift("dash")
		await f.say("sandfall.shasha.after.")
		_draw_again()
	elif not Game.has("folk", "shasha") and Game.bag.get("map_stone", 0) >= 3:
		_weigh_down()
		Sound.play("step_rock_1", _map_at)
		create_tween().tween_method(_worn, _wind, 0.0, 1.2)
		await f.say("sandfall.shasha.thanks.")
		f.figure.play("cheer")
		Game.give("map_stone", 3)
		f.thank()
	elif Game.cycle > 1 and not Game.has("folk", "shasha") and not Game.has("story", "sandfall.shasha"):
		# the thread is round the ankle already, but the wind still takes the map, and it still wants its stones
		await _said_already(f)
		await f.say("sandfall.shasha.hello.")
		await _rub_out()
		await f.say("sandfall.shasha.gone.")
		await f.say("sandfall.shasha.after.")
		_draw_again()
		Game.note("story", "sandfall.shasha", Vector3.INF, 0)
	elif await _said_already(f):
		pass
	elif not Game.has("folk", "shasha") and f.get_meta("asked", 0) % 2 == 0:
		f.set_meta("asked", 1)
		await f.say("sandfall.shasha.wait.")
	else:
		f.set_meta("asked", 0)
		await f.chat()
	_marks()


func _worn(k: float) -> void:
	_wind = k
	_map_mat.set_shader_parameter("u_gone", k)


## The wind takes the map while they look at it.
func _rub_out() -> void:
	Sound.play("gale", _map_at, -9.0, 0.9)
	for i in 5:
		Fx.burst("sand", _map_at + Vector3(-1.6 + i * 0.7, 0.25, 0.3 * (i % 3) - 0.3), {dir = Vector3(1, 0.15, 0.2), speed = 1.5, size = 0.8})
		_map_mat.set_shader_parameter("u_gone", (i + 1) / 5.0)
		await _pause(0.28)
	_worn(1.0)


func _draw_again() -> void:
	create_tween().tween_method(_worn, 1.0, 0.0, 9.0)


func _talk_tuoling() -> void:
	var f: Folk = people.tuoling
	if Game.has("folk", "tuoling"):
		if not await _said_already(f):
			await f.chat()
	elif Game.bag.has("camel_bell"):
		Sound.note("n_bell", 7, people.laotuo.global_position)
		Sound.play("camel", people.laotuo.global_position)
		people.laotuo.figure.play("cheer")
		await f.say("sandfall.tuoling.thanks.")
		Game.give("camel_bell")
		f.thank()
	else:
		if not Game.has("story", "sandfall.tuoling") and Game.cycle > 1:
			await f.say("sandfall.tuoling.again.")
			Game.note("story", "sandfall.again_tuoling", Vector3.INF, 0)
		await f.say("sandfall.tuoling.wait." if Game.has("story", "sandfall.tuoling") else "sandfall.tuoling.hello.")
		Game.note("story", "sandfall.tuoling", Vector3.INF, 0)
	_marks()


## It only talks when nobody is there to hear that it does.
func _talk_laotuo() -> void:
	var f: Folk = people.laotuo
	Sound.play("camel", f.global_position, -6.0, 0.9)
	if near_folk("laotuo", "tuoling"):
		await f.say("sandfall.laotuo.shy.")
	elif not Game.has("folk", "laotuo"):
		if Game.cycle > 1:
			await f.say("sandfall.laotuo.again.")
		await f.say("sandfall.laotuo.hello.")
		f.thank()
	else:
		await f.chat()
	_marks()


func _talk_jing() -> void:
	var f: Folk = people.jing
	if Game.has("folk", "jing"):
		if not await _said_already(f):
			await f.chat()
	elif Game.bag.has("bucket"):
		await f.say("sandfall.jing.thanks.")
		Sound.play("cave", f.global_position, -10.0)
		Game.give("bucket")
		f.thank()
	else:
		if not Game.has("story", "sandfall.jing") and Game.cycle > 1:
			await f.say("sandfall.jing.again.")
			Game.note("story", "sandfall.again_jing", Vector3.INF, 0)
		await f.say("sandfall.jing.wait." if Game.has("story", "sandfall.jing") else "sandfall.jing.hello.")
		Game.note("story", "sandfall.jing", Vector3.INF, 0)
	_marks()


func _talk_liu() -> void:
	var f: Folk = people.liu
	if Game.has("folk", "liu"):
		if not await _said_already(f):
			await f.chat()
	elif Game.has("keep", "bottle"):
		await f.say("sandfall.liu.thanks.")
		f.thank()
	else:
		if not Game.has("story", "sandfall.liu") and Game.cycle > 1:
			await f.say("sandfall.liu.again.")
			Game.note("story", "sandfall.again_liu", Vector3.INF, 0)
		await f.say("sandfall.liu.wait." if Game.has("story", "sandfall.liu") else "sandfall.liu.hello.")
		Game.note("story", "sandfall.liu", Vector3.INF, 0)
	_marks()


## ------------------------------------------------------------------ the world below, and this one from outside

## The valley one has come out of, on its table in the middle of the court.
func cradle() -> Dictionary:
	var table := PropData.of("stone_table")
	var tray := PropData.of("tray")
	return {world = "celadon", prop = "tray", at = _table() + Vector3.UP * table.bounds.end.y, yaw = 0.0, size = 1.0, inside = tray.marks.land.origin, radius = 0.82, reach = 3.4}


func landmarks() -> Array:
	return few("palm", PALMS, 1, 2.0) + few("tamarisk", TAMARISKS, 4, 2.0) + [["ruin_court", COURT, PI, 1.0], ["ruin_arch", place("arch"), PI * 0.5, 1.6], ["stone_head", place("head_2"), 0.0, 1.8], ["ruin_hall", place("hall"), 0.0, 1.2],
		["sundial_gnomon", place("sundial"), 0.0, 2.4], ["oasis_house", Vector3(HOME.x, INF, HOME.z), 0.0, 1.5]]


## ------------------------------------------------------------------ what happens

func begin(_first: bool) -> void:
	Game.noted.connect(_on_note)
	_teach()
	stir()


func _on_note(_kind: String, _what: String) -> void:
	_marks()


func _teach() -> void:
	await until(func() -> bool: return not is_inside_tree() or Game.can("dash") and not player.held)
	if is_inside_tree():
		await lesson("dash", "sprint", func() -> bool: return player.mode == Player.Mode.DASH)


func tick(delta: float) -> void:
	super(delta)
	if player == null:
		return
	ember.step(delta)
	canyon.step(delta)
	people.laotuo.wants = Game.has("story", "sandfall.tuoling") and not Game.has("folk", "laotuo") and not near_folk("laotuo", "tuoling")
	if _tolls > 0.01:
		_tolls *= exp(-delta * 0.7)
		_bell.rotation.x = sin(Sky3D.clock * 4.4) * 0.45 * _tolls


func goals() -> Array[Dictionary]:
	var out: Array[Dictionary] = [
		{text = "sandfall.goal.lamp", at = lamps["1"].global_position + Vector3.UP, done = func() -> bool: return Game.count("lamp") > 0},
		{text = "sandfall.goal.shasha", at = people.shasha.global_position, done = func() -> bool: return Game.can("dash")},
	]
	var never := func() -> bool: return false
	var b := _beacon_goal()
	if not b.is_empty():
		b.merge({done = never, have = Game.count.bind("beacon"), most = 3})
		out.append(b)
	elif not Game.finished() and not _riding:
		var waits: bool = great != null and great.get("lying")
		var by_air := _carried(1) if not waits else {}
		by_air.merge({text = "sandfall.goal.manta" if waits else "sandfall.goal.basin", at = great.seat.global_position if waits else place("manta_basin") + Vector3(14, 0, 22), done = never})
		out.append(by_air)
	return out


func request(who: String) -> Dictionary:
	match who:
		"shasha":
			if Game.bag.get("map_stone", 0) >= 3:
				return back_to(who)
			if Game.can("dash"):
				return {text = "sandfall.goal.shasha.stones", at = nearest(["stone_a", "stone_b", "stone_c"].map(thing)), have = func() -> int: return Game.bag.get("map_stone", 0), most = 3}
		"tuoling":
			if Game.bag.has("camel_bell"):
				return back_to(who)
			if Game.has("story", "sandfall.tuoling"):
				return {text = "sandfall.goal.tuoling.bell", at = thing("camel_bell")}
		"laotuo":
			if near(people.laotuo.global_position, 40.0) and near_folk("laotuo", "tuoling"):
				return {text = "sandfall.goal.laotuo.alone", at = people.laotuo.global_position}
		"jing":
			if Game.bag.has("bucket"):
				return back_to(who)
			if Game.has("story", "sandfall.jing"):
				return {text = "sandfall.goal.jing.bucket", at = thing("bucket")}
		"liu":
			if Game.has("keep", "bottle"):
				return back_to(who)
			if Game.has("story", "sandfall.liu"):
				return {text = "sandfall.goal.liu.bottle", at = at(219.5, 151.5, 0.4)}
	return {}


## The beacon whose places are nearest, so that nobody is sent away in the middle of a canyon.
func nearest_beacon() -> String:
	if ember.carrying:
		return "ember"
	if chosen != "" and not Game.has("beacon", chosen):
		return chosen
	var far := {}
	for k: String in PLACES:
		if not Game.has("beacon", k):
			far[k] = PLACES[k].map(func(q: String) -> float: return player.global_position.distance_to(place(q))).min()
	bound_for = stay(bound_for, far) if far else ""
	return bound_for


func _beacon_goal() -> Dictionary:
	match nearest_beacon():
		"sundial": return _sundial_goal()
		"ember": return _ember_goal()
		"canyon": return _canyon_goal()
	return {}


func _silent(which: String, name_of: String) -> Dictionary:
	var at := shade_in(which)
	return {text = "sandfall.goal.%s.%s" % [name_of, "hush" if near(at, 60.0) else "way"], at = at}


func _sundial_goal() -> Dictionary:
	if not sundial.done:
		if not Game.has("hush", "court") and not sundial.turning:
			return _silent("court", "sundial")
		if sundial.turning:
			return {text = "sandfall.goal.sundial.sign_%d" % mini(sundial.found + 1, 3), at = sundial.place_of(sundial.found) + Vector3.UP * 0.4, have = func() -> int: return sundial.found}
		if not sundial.read:
			return {text = "sandfall.goal.sundial.plinth", at = _plinth + Vector3.UP}
		return {text = "sandfall.goal.sundial.ring", at = sundial.middle() + Vector3.UP * 1.2, have = func() -> int: return sundial.found}
	return {text = "sandfall.goal.sundial.kindle", at = beacons.sundial.global_position}


func _ember_goal() -> Dictionary:
	if ember.done:
		return {text = "sandfall.goal.ember.kindle", at = beacons.ember.global_position}
	if not Game.has("hush", "ember"):
		var by_air := _carried(2)
		return by_air if by_air else _silent("ember", "ember")
	if ember.carrying:
		return {text = "sandfall.goal.ember.up" if ember.last >= 5 else "sandfall.goal.ember.run", at = ember.next() + Vector3.UP, have = func() -> int: return ember.last, most = 5}
	return {text = "sandfall.goal.ember.coal", at = ember.hearth(ember.last)}


func _canyon_goal() -> Dictionary:
	var k := canyon.next()
	if k == 0:
		return {text = "sandfall.goal.canyon.hall", at = beacons.canyon.global_position}
	if not Game.has("hush", "gorge"):
		return _silent("gorge", "canyon")
	return {text = "sandfall.goal.canyon.bells", at = canyon.bell(k), to = canyon.bank(k), have = func() -> int: return canyon.bells.size(), most = 5}


## ------------------------------------------------------------------ the manta

const NECK := 640.0                   ## where the glass is narrowest
const BASIN_YAW := -2.3


## All beacons burn: the ground of the northern hollow begins to move, and what swims in it comes up.
func warden() -> void:
	if _awake:
		return
	_awake = true
	var again := Game.has("story", "warden")
	great = Warden.of("manta")
	great.world = self
	add_child(great)
	var here := place("manta_basin")
	if not again:
		await _pause(6.0)
		await until(func() -> bool: return not is_inside_tree() or not player.held and not Ui.speech.busy())
		if not is_inside_tree():
			return
		Sound.music("warden", 4.0)
		player.cam.shake(0.3, 2.4)
		player.cam.face(here + Vector3.UP * 12.0, 1.6)
		await Ui.poem(["sandfall.manta.1", "sandfall.manta.2"] as Array[String], 4.0)
		await until(func() -> bool: return not is_inside_tree() or near(here, 42.0))
		if not is_inside_tree():
			return
	var seen := near(here, 60.0)
	if seen:
		_watch(here)
	await great.come(here, BASIN_YAW)
	if not is_inside_tree():
		return
	if seen:
		Ui.quiet(false)
		player.hold(false)
		player.cam.release(1.8)
	Game.note("story", "warden", Vector3.INF, 0)
	await great.wait_for_rider()
	if is_inside_tree():
		await _ascent()


## One stands at the rim of the hollow and looks, for as long as it takes to come up.
func _watch(here: Vector3) -> void:
	var out := player.global_position - here
	out.y = 0.0
	if out.length() < 30.0:
		# too near: it needs the room
		out = (out if out.length() > 1.0 else Vector3(0.6, 0, 1)).normalized() * 32.0
		player.warp(at(here.x + out.x, here.z + out.z, 0.1), toward(here + out, here))
	player.hold(true)
	player.rotation.y = toward(player.global_position, here)
	Ui.quiet(true)
	var p := player.global_position
	out = out.normalized()
	var side := out.cross(Vector3.UP)
	player.cam.shot(player.cam.global_transform, view(p + out * 7.0 + side * 3.0 + Vector3.UP * 3.4, here + Vector3.UP * 4.0), 2.0, 44.0)
	await _pause(2.0)
	if is_inside_tree():
		player.cam.shot(view(p + out * 7.0 + side * 3.0 + Vector3.UP * 3.4, here + Vector3.UP * 4.0), view(p + out * 4.6 + side * 2.6 + Vector3.UP * 2.7, here + Vector3.UP * 5.0), 14.0, 44.0)


## Through the dunes round the great one, over the arch and the oasis, and up along the falling sand to where it comes from.
func _ascent() -> void:
	_riding = true
	Ui.goal("")
	Ui.quiet(true)
	player.held = true
	Sound.music("warden", 1.0)
	var round_the_dune: Array[Vector3] = [great.global_position, _swim(-60, -282), _swim(40, -236), _swim(150, -176), _swim(206, -60), _swim(208, 60), _swim(170, 168), _swim(80, 232), _swim(-30, 238),
		at(-100, 226, 9.0), at(-160, 212, 37.0), _over(-222, 184, 21.0), _over(-262, 122, 25.0), _over(-268, 36, 27.0), _over(-232, -44, 29.0), _over(-170, -104, 32.0)]
	great.carry(Warden.path(round_the_dune), 45.0, true, false)
	passer.leave()                                                 # the pictures of this ride look down: one would see nothing of them but skirts
	chase(great, Vector3(6.5, 5.5, 9.5), Vector3(8, 7.5, 16), Vector3(0, 1.5, -4), Vector3(0, 1, -8), 9.0, 50.0)
	await _pause(8.8)
	# the inner side of the turn is where its back is seen. From before its head, back at the one who sits there and the wake behind
	await chase(great, Vector3(6, 6.5, -10), Vector3(10, 9, -13), Vector3(0, 1.2, -1), Vector3(0, 0, 3), 8.0, 52.0)
	# with it, over crest after crest
	await chase(great, Vector3(9, 8, 15), Vector3(8, 12, 24), Vector3(0, 1, -6), Vector3(0, 1, -14), 13.0, 56.0)
	# above and behind it as it lifts off, with the arch before it
	await chase(great, Vector3(6, 10, 15), Vector3(8, 14, 23), Vector3(-1, 1, -10), Vector3(-1, 0, -12), 6.4, 56.0)
	# from within the wide turn, past the one who sits there, at the oasis and the land beyond
	await chase(great, Vector3(16, 9, -10), Vector3(23, 12, 5), Vector3(0, 0.5, -1), Vector3(0, 0, -3), 8.8, 54.0)
	var up: Array[Vector3] = [round_the_dune[-1]]
	var from := atan2(-170.0, -104.0)
	for i in range(1, 17):
		var k := i / 16.0
		var a := from - 2.4 * TAU * pow(k, 0.82)
		var r := lerpf(199.0, 11.0, pow(k, 0.62))
		var foot := up[0].y
		up.append(Vector3(sin(a) * r, maxf(lerpf(foot, NECK, pow(k, 1.28)), land.y_at(sin(a) * r, cos(a) * r) + 32.0), cos(a) * r))
	up[-1] = Vector3(0, NECK + 6.0, 0)
	var pane := Pane.new(560.0, Vector3.UP, false, 300.0)
	pane.position = Vector3(0, NECK - 554.0, 0)
	add_child(pane)
	var curve := Warden.path(up)
	var puffs := Puffs.new()
	add_child(puffs)
	puffs.along(curve, 60, 230.0, 26.0)
	puffs.come(8.0)
	Sound.ambience({sandfall = 0.6, wind_high = 0.5}, 6.0)
	# past the falling sand at the house in the sky, down on the land that stays behind, close to the traveller, and from below up into the neck, where it breaks
	await break_out(curve, pane, [
		[Vector3(7, 6.5, 17), Vector3(12, 8.5, 23), Vector3(0, 5.5, -7), Vector3(-1, 4, -9), 9.0, 60.0],
		[Vector3(8, 13, 17), Vector3(13, 23, 24), Vector3(0, -1, -5), Vector3(-4, -12, -4), 11.0, 60.0],
		[Vector3(10, 5, 11), Vector3(10, 4, 16), Vector3(0, 2, -3), Vector3(0, 4, -5), 9.0, 50.0],
		[Vector3(10, 6, 15), Vector3(12, -5, 21), Vector3(0, 4, -6), Vector3(0, 12, -8), 12.0, 60.0],
	], ["sandfall.up.1", "sandfall.up.2"] as Array[String], "clockmoon")


## Low enough for the manta to swim in the sand here.
func _swim(x: float, z: float) -> Vector3:
	return at(x, z, -0.5)


## So high above whatever crest is near here that it glides straight over all of them.
func _over(x: float, z: float, metres: float) -> Vector3:
	var top := land.y_at(x, z)
	for i in 8:
		top = maxf(top, land.y_at(x + sin(i * PI * 0.25) * 22.0, z + cos(i * PI * 0.25) * 22.0))
	return Vector3(x, top + metres, z)
