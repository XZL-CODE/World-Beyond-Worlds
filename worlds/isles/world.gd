extends World
## World 1, the Drifting Isles: a sea inside a glass float.
## Also the worked example for the other worlds: how it looks, what stands where, who lives there, what happens.

const Mirrors := preload("res://worlds/isles/mirrors.gd")
const Ferrywoman := preload("res://worlds/isles/passer.gd")
const LAKE := 150.0                    ## so far under this sea lies the water of the next world, in which the glass float swims
const JETTY := Vector3(-222, -LAKE, -2676)       ## where a jetty of that world stands in it: seen from the side, or it would be a mere block
const TREES: Array[String] = ["pine_0", "pine_1", "pine_2", "pine_3", "pine_4"]
const BUSHES: Array[String] = ["bush_0", "bush_1", "bush_2"]
const PAMPAS: Array[String] = ["pampas_0", "pampas_1", "pampas_2"]
const CREEPERS: Array[String] = ["pine_creeper_0", "pine_creeper_1", "pine_creeper_2"]
const FERNS: Array[String] = ["celadon_fern_0", "celadon_fern_1"]
const HYDRANGEAS: Array[String] = ["hydrangea_0", "hydrangea_1", "hydrangea_2"]
const IRISES: Array[String] = ["iris_0", "iris_1"]
const CRAGS: Array[String] = ["crag_0", "crag_1", "crag_2", "crag_3", "crag_4", "crag_5"]
const BOULDERS: Array[String] = ["boulder_0", "boulder_1", "boulder_2", "boulder_3", "boulder_4", "boulder_5"]
const THINGS: Array[String] = ["maple", "jetty", "house_a", "house_b", "house_c", "house_d", "lighthouse", "lighthouse_bucket", "observatory", "obs_terrace", "mirror", "white_house",
	"hut", "gate", "shrine", "pavilion", "arch_rock", "bridge_red", "whale_ribs", "whale_skull", "wreck", "stone_lamp", "beacon", "skiff", "sampan", "well", "garden_bed", "ferry", "ferry_oar"]
const ARCH := Vector3(-288, 0, 204)
const BERTH := Vector3(-100, 0, 115)
const BREEZE := Vector2(0.5, 146.5)
const FIRST_LAMP := Vector2(6.2, 154)
## The people of this world and how they look.
const PEOPLE := {
	deng = {robe = 0x57506A, under = 0xD8CDB6, hair = 0xD8D4CC, hat = "bun", size = 0.93, girth = 1.08, age = 1.0, eyes = "smile", wrinkles = true, brows = "soft", sash = 0x8A6A3C, apron = 0x9A8F78, hold = "lantern"},
	zhou = {robe = 0x3E5A66, hat = "straw", cut = "short", beard = true, age = 0.8, wrinkles = true, girth = 1.05, legs = 0x4A4438, sash = 0x6B4A34},
	man = {robe = 0xC8A24A, under = 0xE8E0CC, hat = "buns", size = 0.7, age = 0.0, eyes = "wide", cheeks = 0xE0A08A, freckles = true, cut = "short"},
	yan = {robe = 0x5D6B5A, hat = "scarf", hold = "brush", pack = "easel", age = 0.6, eyes = "narrow", brows = "thick"},
	heng = {robe = 0x2E3A55, trim = 0xB8A36A, hat = "topknot", beard = 0.6, age = 0.7, hold = "staff", brows = "worried", size = 1.04},
	li = {robe = 0x7A5C55, under = 0xE2D8C4, hat = "bun", hair = 0x2A2320, apron = 0x4F5F62, eyes = "droop", age = 0.35},
}

const HOMES := {deng = Vector2(9.4, 152.4), zhou = Vector2(-80, 109.5), man = Vector2(37, 81), yan = Vector2(96, 3.5), heng = Vector2(150, 46.5), li = Vector2(-171.5, -28.5)}

var jetty: Prop
var tower: Prop
var _bucket: Prop                     ## hangs in the well of the lighthouse
var stair: PackedVector3Array         ## the middle of the lighthouse's stair, from its foot to the gallery
var terrace: Prop
var arch: Prop
var mirrors: Mirrors
var boat: Boat
var rings: Rings
var landing: Updraft                  ## the still air over the arch
var whale: Warden
var passer: Passer                    ## the ferrywoman of the next world, out on her lake
var _moored: Prop                     ## Zhou's boat while it has no oar
var _awake := false                   ## the whale has been called
var _home := false                    ## the end is being told
var _stilled: Array[Updraft] = []     ## rising air that holds its breath for the last picture
var _close := ""                      ## the beacon whose place one has come to
var _told := {}                       ## and what is asked for meanwhile: {text, at}


func props() -> Array[String]:
	return TREES + BUSHES + PAMPAS + CREEPERS + FERNS + HYDRANGEAS + IRISES + CRAGS + BOULDERS + THINGS


func stages() -> Array[String]:
	return ["dawn", "morning", "day", "golden", "sunset"]


## The jetty looks north to the peak, so the sun stands behind the traveller's shoulder until noon and goes down in the west.
func hour(h: String) -> Dictionary:
	match h:
		"dawn": return Hours.make("dawn", {sun = Vector2(66, 10), haze = Vector4(0.0018, 0.0095, 2.6, 1.2), saturation = 1.18})
		"morning": return Hours.make("morning", {sun = Vector2(52, 30)})
		"day": return Hours.make("day", {sun = Vector2(24, 50)})
		"golden": return Hours.make("golden", {sun = Vector2(306, 24), haze = Vector4(0.0010, 0.0024, 5, 1.1), amb_side = Vector3(1.18, 0.99, 0.74), amb_down = Vector3(0.52, 0.43, 0.31)})
		"sunset": return Hours.make("sunset", {sun = Vector2(286, 5), haze = Vector4(0.0012, 0.0032, 4, 1.2), amb_up = Vector3(0.60, 0.68, 0.98), amb_side = Vector3(0.68, 0.58, 0.64), amb_down = Vector3(0.28, 0.24, 0.27)})
		"blue": return Hours.make("blue", {sun = Vector2(276, -7)})
		"night": return Hours.make("night", {sun = Vector2(38, 36)})
	return Hours.make(h)


func arrival() -> Transform3D:
	return Transform3D(Basis(), Vector3(15, 1.2, 224.4))


func skins() -> Dictionary:
	return {ground = "isles_ground"}


## ------------------------------------------------------------------ what stands where

func lay() -> void:
	var net := beyond.stand("net_giant", Vector3(0, 30, 0), 0.35, 842.0) as MeshInstance3D      # clear of the glass, or the ropes would stick through it
	net.material_override = Beyond.wet("res://shaders/giant_rope.gdshader")
	var jetty := beyond.stand("jetty_giant", JETTY, -0.175, 95.0) as MeshInstance3D
	for giant: MeshInstance3D in [net, jetty]:
		giant.set_instance_shader_parameter("i_water", -LAKE)
	sea.mat.set_shader_parameter("u_rim", 1.5)
	sky.outer = LAKE
	sky.apply()
	passer = Ferrywoman.new(self, -LAKE)
	beyond.add_child(passer)
	land.bare(["pine"], [Vector3(462.6, -256.6, 6)])      # where a pennant flies, see Peak
	scatter.add(land, "pine", TREES, 1300.0, 0.2)
	await breathe()
	scatter.add(land, "bush", BUSHES, 260.0)
	await breathe()
	scatter.add(land, "creeper", CREEPERS, 420.0)
	scatter.add(land, "hydrangea", HYDRANGEAS, 160.0)
	await breathe()
	_mow()
	scatter.add(land, "pampas", PAMPAS, 150.0, -1.0, false)
	await breathe()
	scatter.add(land, "fern", FERNS, 60.0, -1.0, false)
	scatter.add(land, "iris", IRISES, 60.0, -1.0, false)
	await breathe()
	scatter.add(land, "cliff", CRAGS, 1300.0, 0.0)
	await breathe()
	scatter.add(land, "boulder", BOULDERS, 420.0, 0.0)
	await breathe()
	scatter.put(PropData.of("maple"), Transform3D(Basis(Vector3.UP, 0.6), at(90.4, 5.2)), 1300.0, 0.28)
	_harbour()
	_village()
	await breathe()
	_headland()
	_observatory()
	await breathe()
	_west()
	await breathe()
	_far_isles()
	await breathe()
	_lights()
	_people()


## No tall grass before the faces of those one talks to, nor before the first lamp.
func _mow() -> void:
	var clear := HOMES.values() + [FIRST_LAMP]
	var rows: PackedFloat32Array = land.lists.pampas
	var left := PackedFloat32Array()
	for k in range(0, rows.size(), 8):
		var here := Vector2(rows[k], rows[k + 2])
		if clear.all(func(spot: Vector2) -> bool: return here.distance_to(spot) > 4.5):
			left.append_array(rows.slice(k, k + 8))
	land.lists.pampas = left


func _harbour() -> void:
	jetty = put("jetty", Vector3(15, 0, 206))
	way.bridge(Vector3(15, 1.2, 206), Vector3(15, 1.2, 225), 1.2)
	put("sampan", jetty.at("boat").origin, 0.25)
	put("skiff_old", at(-6, 208), 1.1)
	put("rope_coil", Vector3(14.0, 1.17, 212.2))
	put("crate", Vector3(16.0, 1.17, 209.6), 0.4)
	put("fish_rack", at(28, 199), 0.5)
	put("sea_marker", Vector3(44, 0, 246))
	put("buoy", Vector3(9.5, 0, 221), 0.4)
	put("buoy", Vector3(-12, 0, 240), 2.0)
	put("signpost", at(17.5, 201), 0.5)


func _village() -> void:
	var middle := at(-4, 128)
	put("gate", at(0.6, 160), 0.3)
	for h: String in ["house_a", "house_b", "house_c", "house_d"]:
		put(h, place(h), toward(place(h), middle) + {house_a = 0.15, house_b = -0.3, house_c = 0.5, house_d = 0.35}[h])
	_wheel()
	_wick(rooms.house_d, "play_1_lamp_kindle", (rooms.house_d as Room).inner.data.marks.wick.origin)
	put("well", at(-6, 108), 0.4)
	put("shrine", at(8.5, 160.5), PI)
	put("lantern_string", at(-13, 140, 0.0), 0.7)
	put("net_rack", at(-44, 122), 1.9)
	put("woodpile", at(-41, 106), 0.2)
	put("cart", at(15, 118), 2.2)
	put("bench", at(-1, 118), 0.3)
	put("barrel", at(20, 108), 0.0)
	put("pot_tall", at(20.9, 108.8), 1.0)
	put("basket", at(-28.5, 118.5), 0.0)
	put("wind_chime", at(30.5, 141.5, 2.2), 0.0, 1.0, false)
	put("garden_bed", at(-28.5, 105), 0.0, 1.0, false)
	put("garden_bed", at(-35, 143.5), 2.0, 1.0, false)
	put("garden_bed", at(41, 140.8), 2.0, 1.0, false)
	for i in 5:
		put("fence", at(26 + i * 2.4, 156.5 - i * 0.3), -0.12)
	for i in 4:
		put("stone_wall", at(-40.0 + i * 2.4, 157.0 + i * 0.35), 0.15)
	put("lantern_post", at(6, 138), 0.6)
	put("lantern_post", at(-13, 122), 2.4)
	put("pavilion", at(62, 78), 0.5)
	put("signpost", at(26.5, 87.5), 0.9)


## The spinning wheel in the farmers' house: a push, and it runs for a while.
func _wheel() -> void:
	var r: Room = rooms.house_b
	var wheel := Prop.make("house_b_wheel", false)
	wheel.transform = r.inner.data.marks.wheel
	for m in wheel.meshes:
		m.set_instance_shader_parameter("i_still", 1.0)
	r.inner.add_child(wheel)
	var from := wheel.basis
	var run := {far = 0.0, by = null}             # pushed again while it runs, it runs on from where it is
	r.does("play_lever_1", func() -> void:
		player.figure.play("pulse")
		Sound.play("lever", wheel.global_position, -8.0, 1.3)
		if run.by:
			(run.by as Tween).kill()
		run.by = create_tween()
		(run.by as Tween).tween_method(func(a: float) -> void:
			run.far = fposmod(a, TAU)
			wheel.basis = from * Basis(Vector3.BACK, a), run.far, run.far + TAU * 5.0, 5.0).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		await get_tree().create_timer(0.8, false).timeout)


func _headland() -> void:
	var here := place("lighthouse")
	tower = put("lighthouse", here, PI)
	var b := beacon("light", tower.at("beacon").origin, PI, Game.has("hush", "light"))
	b.scale = Vector3.ONE * 0.62
	_bucket = Prop.make("lighthouse_bucket", false)
	var inner := (rooms.lighthouse as Room).inner
	_bucket.position = inner.data.marks.bucket.origin
	inner.add_child(_bucket)
	(rooms.lighthouse as Room).does("play_1_lever", _hoist)
	stair = tower.transform * _stair()
	way.climb(stair)
	hush.add("light", here + Vector3(0, 0, 8), 22.0, 4)
	put("stone_wall", here + Vector3(-9.0, 0, 9.5), 0.5)
	put("stone_wall", here + Vector3(-11.0, 0, 8.2), 0.7)
	put("barrel", here + Vector3(6.6, 0, 4.4))
	put("rope_coil", here + Vector3(7.4, 0, 3.2), 0.8)


## The same curve the stair is built on, see lighthouse() in tools/bake/isles_buildings.py.
static func _stair() -> PackedVector3Array:
	var out := PackedVector3Array()
	var a := PI + 0.36 - 0.35
	var y := -0.02
	for i in 81:
		var r := 2.7 + 1.3 * pow(clampf(1.0 - y / 20.0, 0.0, 1.0), 1.5) + 0.75
		out.append(Vector3(sin(a) * r, maxf(y, 0.0), cos(a) * r))
		y += 0.25
		a += 0.25 / (tan(PI / 6.0) * r)
	return out


## Heng's telescope: the rope above the summit, so near that one sees how it is laid.
func _telescope() -> void:
	player.hold(true)
	Ui.quiet(true)
	var rope := Vector3(-60, 330, -260)
	var from: Vector3 = (rooms.observatory as Room).global_position + Vector3.UP * 9.5
	from += (rope - from).normalized() * 6.0
	var a := Transform3D(Basis(), from).looking_at(rope + Vector3(24, -14, 0))
	var b := Transform3D(Basis(), from).looking_at(rope)
	player.cam.shot(a, b, 5.0, 11.0)
	await get_tree().create_timer(2.5, false).timeout
	Ui.quiet(false)
	await Ui.talk(null, ["home.observatory.5"] as Array[String])
	player.cam.release(0.0)
	player.hold(false)


## The winch at the foot of the lighthouse: a jar of oil goes up to the watch room on its rope, and comes down again.
func _hoist() -> void:
	var r: Room = rooms.lighthouse
	var low: Vector3 = r.inner.data.marks.bucket.origin
	r._play("lever", r.spots.play_1_lever)
	var t := create_tween().set_trans(Tween.TRANS_SINE)
	for to: Array in [[low + Vector3.UP * 13.4, 7.0], [low, 5.5]]:
		t.tween_callback(func() -> void: Sound.play("gears", r.spots.play_1_lever.global_position, -8.0))
		t.tween_property(_bucket, "position", to[0], to[1])
		t.tween_interval(1.6)
	await t.finished


## Old Zhou's glass float. Whoever knocks on it hears after a while that somebody knocks outside.
func _knock() -> void:
	var s: Spot = (rooms.hut as Room).spots.play_1_n_glass
	player.hold(true)
	(rooms.hut as Room)._face(player, s.global_position)
	await Ui.talk(null, ["home.hut.3", "home.hut.3b"] as Array[String])
	for i in 3:
		Sound.play("n_glass", s.global_position, 2.0)
		await get_tree().create_timer(0.42, false).timeout
	player.hold(false)
	await get_tree().create_timer(3.4, false).timeout
	Sound.play("giant_knock")
	wave(player.global_position, 6.0, 420.0)
	await get_tree().create_timer(6.0, false).timeout


## A lamp in a room that one can light and put out again. at_wick: where its wick is, seen from the room.
func _wick(r: Room, mark: String, at_wick: Vector3) -> void:
	var f := Flame.new(0.085)
	f.crackle = false
	f.full = 1.1
	f.position = at_wick
	r.inner.add_child(f)
	var s: Spot = r.spots[mark]
	s.label = "ui.use.kindle"
	r.does(mark, func() -> void:
		var on := f.amount < 0.5
		r._face(player, r.to_global(at_wick))
		player.figure.play("pulse")
		Sound.play("lamp_kindle" if on else "ui_back", r.to_global(at_wick), -6.0)
		f.set_amount(1.0 if on else 0.0, 0.8)
		s.label = "ui.use.dark" if on else "ui.use.kindle"
		await get_tree().create_timer(0.9, false).timeout)


func _observatory() -> void:
	put("observatory", at(161, 33), PI)
	(rooms.observatory as Room).does("look_5", _telescope)
	terrace = put("obs_terrace", at(154, 56))
	mirrors = Mirrors.new()
	add_child(mirrors)
	mirrors.setup(terrace, Game.has("story", "mirrors") or Game.has("beacon", "obs"))
	mirrors.solved.connect(_on_mirrors)
	beacon("obs", terrace.at("brazier").origin, 0.0, mirrors.done)


func _on_mirrors() -> void:
	Game.note("story", "mirrors", Vector3.INF, 20)
	Ui.toast("isles.toast.mirrors")
	beacons.obs.open()


## The bay side: Zhou's beach, the white house over the red bridge, the great arch.
func _west() -> void:
	put("pier_small", Vector3(-91, 0, 113), -PI * 0.5)
	way.bridge(Vector3(-91, 0.8, 113), Vector3(-96, 0.8, 113), 0.8)
	put("hut", at(-62, 103, 0.5), 2.8)           # high enough that the slope stays under its floor
	(rooms.hut as Room).does("play_1_n_glass", _knock)
	put("net_rack", at(-78, 104), 0.5)
	put("skiff_old", at(-82, 122), 2.4)
	put("fish_rack", at(-66, 107.5), 0.9)
	put("anchor", at(-86, 118), 0.7)
	var bridge := put("bridge_red", place("bridge_b"), 0.0)
	for i in 8:
		var arch_at := func(t: float) -> Vector3: return bridge.at("a").origin.lerp(bridge.at("b").origin, t) + Vector3.UP * 4.8 * sin(PI * t)
		way.bridge(arch_at.call(i / 8.0), arch_at.call((i + 1) / 8.0), 0.9)
	var white := place("white")
	put("white_house", white + Vector3(-3, 0, -1), -PI * 0.5)
	(rooms.white_house as Room).does("play_n_glass_1", _bottles)
	put("pot_tall", white + Vector3(1.6, 0, 4.0))
	put("bench", white + Vector3(2.0, 0, 2.6), -PI * 0.5)
	arch = put("arch_rock", ARCH)
	beacon("arch", arch.at("crown").origin, PI * 0.5, Game.has("story", "crown"))
	updraft(at(-320, 224), 4.5, 50.0, 11.0)
	# over the crown the air stands almost still: an umbrella comes to rest in it and sinks to the brazier instead of sailing past
	landing = _still_air(arch.at("crown").origin, 8.0, 11.0)
	landing.on = landing.on and not beacons.arch.lit
	if Game.can("glide"):
		_breeze()
	rings = Rings.new()
	add_child(rings)
	rings.lay([_ring(-140, 126, -174, 134), _ring(-176, 136, -198, 156), _ring(-206, 162, -236, 168), _ring(-246, 166, -270, 162), _ring(-280, 172, -287, 192), _ring(-287, 206, -287, 230)], 4.4)
	rings.finished.connect(_on_rings)
	if not Game.has("beacon", "arch"):
		rings.start()


## The bottles over Li's floor, one after the other. The fourth is a little off: that one she still has to mend.
func _bottles() -> void:
	var r: Room = rooms.white_house
	player.figure.play("pulse")
	for i in 5:
		Sound.note("n_glass", [2, 4, 5, 7, 9][i], r.to_global(Vector3(0.6 - 0.3 * i, 2.6, 0)), -4.0)
		await get_tree().create_timer(0.24, false).timeout


func _ring(x: float, z: float, to_x: float, to_z: float) -> Transform3D:
	return Transform3D(Basis.looking_at(Vector3(to_x - x, 0, to_z - z)), Vector3(x, 1.7, z))


func _on_rings() -> void:
	Game.note("story", "rings", player.global_position, 40)
	Ui.toast("isles.toast.wind")


func _far_isles() -> void:
	var b := place("bones")
	put("whale_ribs", b + Vector3(2, -0.3, 0), 0.5)
	put("whale_skull", b + Vector3(-7, -0.4, -15), 0.7)
	put("wreck", at(296, 314, -0.6), 0.9)
	put("anchor", at(276, 320), 1.0)
	put("crate", at(284, 324), 0.5)
	put("barrel", at(285.2, 325), 0.0)
	put("shrine", at(342, -104), 0.6)
	put("ring_stone", at(398, 62), 0.3)
	put("skiff_old", at(410, 72), 1.4)
	put("stack_steps", at(236, -318), PI)
	updraft(at(236, -297), 4.0, 76.0, 12.0)
	updraft(at(76, 56), 3.6, 74.0, 12.0)
	updraft(at(114, -12), 3.2, 14.0, 8.0)       # beside the kite's rock, for whoever came down short of it


func _lights() -> void:
	lamp("village", at(FIRST_LAMP.x, FIRST_LAMP.y), 1.2)
	lamp("cross", at(34, 90), 0.4)
	lamp("light", at(-85, -150), 1.0)
	lamp("obs", at(143.5, 49.5), 1.4)
	lamp("maple", at(88, 13), 2.6)
	lamp("white", at(-168.5, -36), 1.0)
	lamp("arch", at(-316, 232), 0.5)
	lamp("bones", at(-300, -250), 0.8)
	lamp("pines", at(350, -84), 2.0)
	lamp("wreck", at(274, 306), 0.2)
	lamp("stack", at(241, -331), 0.5)

	hush.add("well", at(-6, 108), 15.0, 2)
	hush.add("bones", place("bones"), 27.0, 5, 1)
	hush.add("wreck", at(292, 318), 24.0, 4, 1)
	hush.add("pines", at(356, -92), 22.0, 4, 1)

	vista("jetty", at(25, 205), Vector3(-420, 90, -900))
	vista("maple", at(98.5, 0), Vector3(40, 4, 130))
	vista("summit", at(51.5, -36.5), Vector3(-60, 330, -260))
	vista("lighthouse", at(-114, -204), Vector3(-300, 20, -700))
	vista("observatory", at(168, 62), Vector3(404, 4, 66))
	vista("bridge", at(-126, -35), Vector3(-172, 5, -30))
	vista("arch", at(-348, 196), Vector3(-288, 22, 204))
	vista("bones", at(-296, -270), Vector3(-322, 4, -264))
	vista("stack", at(230, -341), Vector3(0, 40, 0))
	vista("wreck", at(276, 330), Vector3(298, 5, 312))
	vista("pines", at(344, -112), Vector3(60, 60, -40))

	# for whoever climbs: a skerry off the jetty, the shoulder of the mountain, the needle out at sea, the crown of the tall stack
	peak("skerry", Vector3(-54.4, 7.7, 266.2), 2.0).with("chair_small", -1.3, 0.9, -0.9)
	peak("shoulder", Vector3(6.3, 56.2, -67.6), 2.2, 1.3).hang("wind_chime", 2.6)
	var gulls := peak("gulls", Vector3(462.6, 12.2, -256.6), 0.0, 1.2)
	gulls.with("gull_stand", 1.2, 0.5, 0.8)
	gulls.with("gull_stand", -0.7, 1.1, -1.9)
	peak("crown", Vector3(249, 64.7, -346.4), 1.4, 1.5).with("rope_coil", 1.1, 0.3, 0.4, 0.8)

	keepsake("bottle", "bottle", at(-170, -23), 0.4)
	keepsake("shell", "shell", at(-300, -228), 0.4)
	keepsake("teacup", "teacup", at(46.5, -39.5), 0.4)
	keepsake("music_box", "music_box", at(300, 300), 0.4)

	# the way there
	glimmers_along("jetty", [Vector3(15, 2.0, 219), Vector3(15.3, 2.0, 213), Vector3(14.8, 2.2, 207)] as Array[Vector3], 4)
	glimmers_on("first", 9)
	glimmers_on("beach", 9, 0.1, 1.0)
	glimmers_on("observatory", 16, 0.1, 1.0)
	glimmers_on("lighthouse", 24, 0.05, 0.95)
	glimmers_on("maple", 7)
	glimmers_on("summit", 16)
	glimmers_on("bridge", 8)
	# round and over things
	glimmers_round("ring_maple", place("maple"), 7.0, 8)
	glimmers_round("ring_bones", place("bones"), 13.0, 10)
	glimmers_along("bridge_red", [place("bridge_b") + Vector3(3, 2.6, 0), place("bridge_b") + Vector3(12, 6.2, 0), place("bridge_b") + Vector3(21, 2.6, 0)] as Array[Vector3], 7)
	var foot := tower.global_position
	for i in 12:
		glimmers.add("tower_%d" % i, stair[6 + i * 6] + Vector3.UP * 1.0)
	# flights
	glimmers_along("kite", [Vector3(104, 26, -4), Vector3(112, 24.5, -9), Vector3(120, 20, -15)] as Array[Vector3], 5)
	glimmers_along("leap_light", [foot + Vector3(4, 21, 5), foot + Vector3(22, 20, 40), foot + Vector3(40, 12, 80), foot + Vector3(52, 6, 118)] as Array[Vector3], 12)
	glimmers_along("leap_arch", [ARCH + Vector3(8, 36, -4), ARCH + Vector3(50, 28, -26), ARCH + Vector3(100, 17, -50), ARCH + Vector3(160, 5, -80)] as Array[Vector3], 12)
	glimmers_along("breeze", [at(BREEZE.x, BREEZE.y, 4.0), at(BREEZE.x, BREEZE.y, 15.0), at(-3, 131, 14.0), at(-6, 113, 3.0)] as Array[Vector3], 12)
	glimmers_along("leap_top", [at(50, -38, 2), Vector3(20, 92, 0), Vector3(0, 70, 50), Vector3(-6, 34, 104)] as Array[Vector3], 14)
	glimmers_along("leap_stack", [at(236, -336, 3), Vector3(190, 52, -280), Vector3(140, 32, -220), Vector3(84, 34, -130)] as Array[Vector3], 12)
	# on the water
	glimmers_along("sea_arch", [Vector3(-112, 1.4, 122), Vector3(-160, 1.4, 128), Vector3(-190, 1.4, 150), Vector3(-222, 1.4, 172), Vector3(-256, 1.4, 174)] as Array[Vector3], 10)
	glimmers_along("sea_bones", [Vector3(-160, 1.4, -60), Vector3(-240, 1.4, -140), Vector3(-290, 1.4, -206)] as Array[Vector3], 10)
	glimmers_along("sea_pines", [Vector3(214, 1.4, 20), Vector3(280, 1.4, -30), Vector3(322, 1.4, -70)] as Array[Vector3], 8)
	glimmers_along("sea_wreck", [Vector3(70, 1.4, 250), Vector3(160, 1.4, 290), Vector3(244, 1.4, 306)] as Array[Vector3], 9)


## ------------------------------------------------------------------ people

func _home_of(who: String) -> Vector3:
	return at(HOMES[who].x, HOMES[who].y)


func _people() -> void:
	var deng := folk("deng", PEOPLE.deng, _home_of("deng"), toward(_home_of("deng"), at(2, 158)))
	deng.on_talk = _talk_deng
	var zhou := folk("zhou", PEOPLE.zhou, _home_of("zhou"), toward(_home_of("zhou"), BERTH))
	zhou.on_talk = _talk_zhou
	zhou.does = "work"
	var man := folk("man", PEOPLE.man, _home_of("man"), toward(_home_of("man"), at(100, 0)))
	man.on_talk = _talk_man
	var yan := folk("yan", PEOPLE.yan, _home_of("yan"), toward(_home_of("yan"), place("maple")))
	yan.on_talk = _talk_yan
	yan.does = "work"
	var heng := folk("heng", PEOPLE.heng, _home_of("heng"), toward(_home_of("heng"), at(154, 56)))
	heng.on_talk = _talk_heng
	var li := folk("li", PEOPLE.li, _home_of("li"), toward(_home_of("li"), at(-164, -30)))
	li.on_talk = _talk_li
	if Game.cycle > 1:
		for f: Folk in people.values():
			_knows(f)

	if not Game.has("item", "oar"):
		pickup("oar", "oar", "oar", at(-58.4, 106.5, 0.25), 0.9)
	if not Game.has("item", "kite"):
		var calm := _still_air(place("kite"), 6.0, 9.0)
		pickup("kite", "kite", "kite", place("kite") + Vector3.UP * 0.25, 0.6).picked.connect(func(_id: String) -> void: calm.on = false)
	if Game.has("folk", "zhou"):
		_float_boat()
	else:
		_moored = put("skiff", BERTH, PI * 0.5)
	if not Game.has("story", "lantern"):
		_leave_lantern()
	_marks()


## Wind rising on the village path, so that the umbrella can be tried as soon as it is given. The light above it shows the way up.
func _breeze() -> void:
	updraft(at(BREEZE.x, BREEZE.y), 2.8, 17.0, 8.0)
	if player:
		way.lift(at(BREEZE.x, BREEZE.y), 17.0)


## Air in which an umbrella comes to rest and sinks to the ground, where otherwise only a master would land. Wings need none.
func _still_air(where: Vector3, radius: float, height: float) -> Updraft:
	var u := Updraft.new(radius, height, 0.4)
	u.still = true
	u.position = where
	u.on = not Game.can("fly")
	add_child(u)
	return u


## Who needs something now.
func _marks() -> void:
	people.deng.wants = Game.count("lamp") > 0 and (not Game.has("story", "deng") or (Game.has("hush", "well") and not Game.has("folk", "deng")))
	people.zhou.wants = Game.can("glide") and not Game.has("folk", "zhou")
	people.man.wants = Game.can("glide") and not Game.has("folk", "man")
	people.yan.wants = not Game.has("folk", "yan")
	people.heng.wants = mirrors.done and not Game.has("folk", "heng")
	people.li.wants = not Game.has("folk", "li")


## The second time round the ring they know the lantern, but not from where. Each says so once.
func _knows(f: Folk) -> void:
	var then := f.on_talk
	f.on_talk = func() -> void:
		if not Game.has("story", "knows." + f.id):
			Game.note("story", "knows." + f.id)
			await f.say("isles.%s.again." % f.id)
		if is_inside_tree():
			await then.call()


func _talk_deng() -> void:
	var f: Folk = people.deng
	if Game.bag.has("oil"):
		await f.say("isles.deng.oil.")
		await Ui.talk(f, ["isles.deng.late"] as Array[String])
		await Ui.choose(["isles.deng.answer.wind", "isles.deng.answer.far"] as Array[String])
		await f.say("isles.deng.kept.")
		Game.give("oil")
		f.figure.play("bow")
	elif not Game.has("story", "lantern"):
		await f.say("isles.deng.none.")
	elif Game.count("lamp") == 0:
		await f.say("isles.deng.dark.")
	elif not Game.has("hush", "well"):
		await f.say("isles.deng.wait." if Game.has("story", "deng") else "isles.deng.hello.")
		Game.note("story", "deng", Vector3.INF, 0)
	elif not Game.has("folk", "deng"):
		Game.note("story", "deng", Vector3.INF, 0)
		if Game.can("glide"):
			await Ui.talk(f, ["isles.deng.gift.1", "isles.deng.after.2", "isles.deng.after.3"] as Array[String])
		else:
			await f.say("isles.deng.gift.")
			f.figure.play("point")
			await gift("glide")
			_breeze()
			await f.say("isles.deng.after.")
		f.thank()
	elif may_leave() and not Game.finished():
		await f.say("isles.deng.bay.")
	else:
		await f.chat()
	_marks()


func _talk_zhou() -> void:
	var f: Folk = people.zhou
	if Game.has("folk", "zhou"):
		await f.chat()
	elif Game.bag.has("oar"):
		await f.say("isles.zhou.gift.")
		Game.give("oar")
		f.thank()
		_moored.queue_free()
		_float_boat()
	else:
		await f.say("isles.zhou.wait." if Game.has("story", "zhou") else "isles.zhou.hello.")
		Game.note("story", "zhou", Vector3.INF, 0)
	_marks()


func _float_boat() -> void:
	boat = Boat.new()
	boat.world = self
	add_child(boat)
	boat.moor(BERTH, PI * 0.5)
	for b: Array in [[4, 222, 0.0], [-128, -24, 1.0], [-306, 240, 0.4], [-282, -216, 0.0], [318, -70, -1.2], [246, 300, -1.6], [380, 92, 0.0], [236, -288, 0.0]]:
		boat.berths.append(Transform3D(Basis(Vector3.UP, b[2]), Vector3(b[0], 0, b[1])))


func _talk_man() -> void:
	var f: Folk = people.man
	if Game.has("folk", "man"):
		await f.chat()
	elif Game.bag.has("kite"):
		f.figure.play("cheer")
		await f.say("isles.man.thanks.")
		Game.give("kite")
		f.thank()
	else:
		await f.say("isles.man.wait." if Game.has("story", "man") else "isles.man.hello.")
		Game.note("story", "man", Vector3.INF, 0)
	_marks()


func _talk_yan() -> void:
	var f: Folk = people.yan
	if Game.has("folk", "yan"):
		await f.chat()
	elif Game.count("vista") >= 3:
		if not Game.has("story", "yan"):
			await f.say("isles.yan.hello.")
			Game.note("story", "yan", Vector3.INF, 0)
		await f.say("isles.yan.thanks.")
		f.thank()
	else:
		await f.say("isles.yan.wait." if Game.has("story", "yan") else "isles.yan.hello.")
		Game.note("story", "yan", Vector3.INF, 0)
		Ui.toast("isles.toast.view", {n = Game.count("vista")})
	_marks()


func _talk_heng() -> void:
	var f: Folk = people.heng
	if Game.has("folk", "heng"):
		await f.chat()
	elif not mirrors.done:
		await f.say("isles.heng.wait." if Game.has("story", "heng") else "isles.heng.hello.")
		Game.note("story", "heng", Vector3.INF, 0)
	elif Game.has("story", "rope") and not Game.has("vista", "summit"):
		await f.say("isles.heng.rope_wait.")
	else:
		if not Game.has("story", "rope"):
			await f.say("isles.heng.rope.")
			Game.note("story", "rope", Vector3.INF, 0)
		if Game.has("vista", "summit"):
			await f.say("isles.heng.ask")
			await Ui.choose(["isles.heng.answer.down", "isles.heng.answer.up", "isles.heng.answer.move"] as Array[String])
			await f.say("isles.heng.thanks.")
			f.thank()
	_marks()


func _talk_li() -> void:
	var f: Folk = people.li
	if Game.has("folk", "li"):
		await f.chat()
	elif Game.count("keep") > 0:
		await f.say("isles.li.thanks.")
		f.thank()
	else:
		await f.say("isles.li.wait." if Game.has("story", "li") else "isles.li.hello.")
		Game.note("story", "li", Vector3.INF, 0)
	_marks()


## ------------------------------------------------------------------ what happens

func begin(first: bool) -> void:
	Game.noted.connect(func(_k: String, _i: String) -> void: _marks())
	if not Game.has("story", "lantern"):
		player.lantern = 0.0
		player.figure.show_thing("has_lantern", 0.0)
		for l: Lamp in lamps.values():
			l.spot.enabled = false     # nothing to kindle them with yet
	Ui.steps_skipped.connect(_tell_help)
	player.figure.show_thing("has_umbrella", 1.0 if Game.can("glide") else 0.0)
	Game.ability_gained.connect(func(a: String) -> void: player.figure.show_thing("has_umbrella", 1.0 if a == "glide" or Game.can("glide") else 0.0))
	if opens_itself(first):
		await _wake()
	if first and Game.cycle == 1:
		Trace.record(player)
	if not _home:
		_teach()
		_teach_hands()
	stir()


func opens_itself(first: bool) -> bool:
	return first and Game.cycle == 1 and Game.trace.is_empty() and not Game.has("story", "lantern") and not Keys.bot


## The first picture of the game: the sea, the isles, and somebody asleep at the end of a jetty.
func _wake() -> void:
	var end := jetty.at("end").origin
	player.hold(true)
	Ui.quiet(true)
	player.pose = "sleep"
	var far := view(end + Vector3(34, 13, 66), end + Vector3(-14, 20, -120))
	player.cam.shot(far, far, 0.0, 44.0)
	await Main.seen()
	player.cam.shot(far, view(end + Vector3(7.5, 2.6, 10.5), end + Vector3(-1.2, 1.4, -4)), 13.0, 44.0)
	await _pause(2.0)
	await Ui.poem(["isles.open.1", "isles.open.2"] as Array[String], 4.0)
	await _pause(1.0)
	player.pose = "sit"
	await _pause(1.4)
	player.pose = ""
	await player.cam.release(2.4)
	Ui.quiet(false)
	player.hold(false)
	Ui.place("story.isles")


func _leave_lantern() -> void:
	var there := jetty.at("bench").origin
	var l := put("hand_lantern", there, 0.3, 1.0, false)
	var glow := Fx.gleam(Color(1.0, 0.76, 0.42, 0.9), 0.8, 0.35)
	glow.position = there + Vector3.UP * 0.15
	add_child(glow)
	var s := Spot.new("ui.use.take", 2.6)
	s.position = there - Vector3.UP * 0.4
	add_child(s)
	s.on_use = func() -> void:
		s.enabled = false
		player.hold(true)
		player.figure.play("pick")
		await _pause(0.35)
		Sound.play("pickup", there)
		Sound.play("lamp_kindle", there)
		Fx.burst("light", there, {size = 0.9})
		if l:
			l.queue_free()
		glow.queue_free()
		player.lantern = 0.4
		for lit: Lamp in lamps.values():
			lit.spot.enabled = true
		player.figure.show_thing("has_lantern", 1.0)
		await _pause(0.5)
		await Ui.talk(null, ["isles.lantern.1", "isles.lantern.2"] as Array[String])
		Game.note("story", "lantern", there, 10)
		player.hold(false)
		s.queue_free()


## One thing at a time, each when it is needed. Whoever walks off without looking about is not held up by it.
func _teach() -> void:
	var from := player.global_position
	var yaw := player.cam.yaw
	await lesson("look", "look", func() -> bool: return absf(angle_difference(yaw, player.cam.yaw)) > 0.4 or player.global_position.distance_to(from) > 9.0)
	await lesson("move", "move", func() -> bool: return player.global_position.distance_to(from) > 2.0)
	await lesson("lantern", "use", func() -> bool: return Game.has("story", "lantern"))
	await _teach_legs()
	await until(func() -> bool: return Game.has("hush", "well") or _shades_near())
	await lesson("pulse", "pulse", func() -> bool: return Game.has("hush", "well") or Keys.hit("pulse"))
	await lesson("charge", "pulse", func() -> bool: return Game.has("hush", "well"))
	await _teach_legs()
	await until(func() -> bool: return Game.can("glide") and not player.held)
	if Game.cycle == 1 and not Game.has("story", "breeze") and not Game.steps.has("glide"):
		var flown := [false]
		await lesson("glide", "jump", func() -> bool:
			flown[0] = player.mode == Player.Mode.GLIDE
			return flown[0] or Game.has("story", "breeze"))
		if not flown[0]:
			Game.steps.erase("glide")                  # left for later
		await until(func() -> bool: return Game.has("story", "breeze") and player.mode == Player.Mode.WALK)
	await lesson("guide", "guide", func() -> bool: return Keys.hit("guide"))
	await lesson("map", "map", func() -> bool: return Keys.hit("map"))
	await lesson("glide", "jump", func() -> bool: return player.mode == Player.Mode.GLIDE)
	_tell_help()


## These can wait: near shades the light comes first, and what was left out is taught afterwards.
func _teach_legs() -> void:
	var had := Game.count("glimmer")
	if not _shades_near():
		await lesson("glimmer", "move", func() -> bool: return Game.count("glimmer") >= had + 3 or _shades_near())
	if not _shades_near():
		var tries := [0]
		await lesson("jump", "jump", func() -> bool:
			tries[0] += 1 if Keys.hit("jump") else 0
			return player._leaps > 0 or tries[0] > 6 or _shades_near())      # whoever will not may go on
	if not _shades_near():
		await lesson("sprint", "sprint", func() -> bool: return Keys.down("sprint") or _shades_near())


## Climbing, where one first comes to a slope that is too steep to walk up. Whoever goes on elsewhere sees the card once more, later.
func _teach_hands() -> void:
	if Game.steps.has("climb"):
		return
	for again in 2:
		await until(func() -> bool: return Game.steps.has("all") or _climbs() or Game.steps.has("jump") and not player.held and player.mode == Player.Mode.WALK and _cliff_ahead() and not _shades_near())
		if Game.steps.has("all") or _climbs():
			Game.steps.climb = true              # found out without being told, or not to be told
			return
		var from := player.global_position
		var climbed := [false]
		await lesson("climb", "move", func() -> bool:
			climbed[0] = _climbs()
			return climbed[0] or player.global_position.distance_to(from) > 25.0 or _shades_near())
		if climbed[0] or again == 1 or Game.steps.has("all"):
			return
		Game.steps.erase("climb")
		await until(func() -> bool: return player.global_position.distance_to(from) > 60.0)


func _climbs() -> bool:
	return player.mode == Player.Mode.CLIMB and player.wall.used > 1.0


## Does the land rise like a wall, higher than one can jump, some steps ahead?
func _cliff_ahead() -> bool:
	var here := player.global_position
	for far: float in [2.0, 3.5]:
		var q := here + player.facing() * far
		if land.normal_at(q.x, q.z, 1.0).y < 0.6 and land.y_at(q.x + player.facing().x * 2.5, q.z + player.facing().z * 2.5) > here.y + 3.5:
			return true
	return false


func _shades_near() -> bool:
	return Shade.all.any(func(s: Shade) -> bool: return near(s.global_position, 20.0))


## When no more lessons come: where to look everything up.
func _tell_help() -> void:
	tip("help", {key = Keys.cap("help")})


func goals() -> Array[Dictionary]:
	if _home:
		if _told.is_empty():
			return []
		return [_told]
	var out: Array[Dictionary] = [
		{text = "isles.goal.oil", at = people.deng.global_position, done = func() -> bool: return not Game.bag.has("oil")},
		{text = "isles.goal.lantern", at = jetty.at("bench").origin, done = func() -> bool: return Game.has("story", "lantern")},
		{text = "isles.goal.lamp", at = lamps.village.global_position + Vector3.UP, done = func() -> bool: return Game.count("lamp") > 0},
		{text = "isles.goal.deng", at = people.deng.global_position, done = func() -> bool: return Game.has("story", "deng") or Game.can("glide")},
		{text = "isles.goal.well", at = shade_in("well"), done = func() -> bool: return Game.has("hush", "well")},
		{text = "isles.goal.deng2", at = people.deng.global_position, done = func() -> bool: return Game.can("glide")},
		{text = "isles.goal.breeze", at = at(BREEZE.x, BREEZE.y, 1.0), to = at(BREEZE.x, BREEZE.y, 11.0), done = func() -> bool: return Game.has("story", "breeze") or Game.cycle > 1 or Game.count("beacon") > 0},
	]
	var b := _beacon_goal()
	if not b.is_empty():
		b.merge({done = func() -> bool: return false, have = Game.count.bind("beacon"), most = 3})
		out.append(b)
	elif not Game.finished():
		var waits: bool = whale != null and whale.lying
		out.append({text = "isles.goal.whale" if waits else "isles.goal.bay", at = whale.seat.global_position if waits else place("bay"), done = func() -> bool: return false})
	return out


func request(who: String) -> Dictionary:
	match who:
		"deng":
			if Game.has("story", "deng") and not Game.has("hush", "well"):
				return {text = "isles.goal.well", at = shade_in("well")}
		"zhou":
			if Game.bag.has("oar"):
				return {text = "isles.goal.arch.back", at = people.zhou.global_position}
			if Game.has("story", "zhou"):
				return {text = "isles.goal.arch.oar", at = thing("oar")}
		"man":
			if Game.bag.has("kite"):
				return back_to(who)
			if Game.has("story", "man") and Game.can("glide"):
				return {text = "isles.goal.man.kite", at = thing("kite")}
		"yan":
			if Game.count("vista") >= 3:
				return back_to(who)
			if Game.has("story", "yan"):
				var open := vistas.values().filter(func(v: Vista) -> bool: return not Game.has("vista", v.id))
				return {text = "isles.goal.yan.look", at = nearest(open.map(func(v: Vista) -> Vector3: return v.global_position)), have = Game.count.bind("vista"), most = 3}
		"heng":
			if Game.has("story", "rope"):
				return back_to(who) if Game.has("vista", "summit") else {text = "isles.goal.heng.rope", at = vistas.summit.global_position}
			if Game.has("story", "heng") and not mirrors.done:
				return {text = "isles.goal.obs.mirrors", at = beacons.obs.global_position}
		"li":
			if Game.count("keep") > 0:
				return back_to(who)
			if Game.has("story", "li"):
				return {text = "isles.goal.li.bottle", at = at(-170, -23, 0.4)}
	return {}


## What there is to do now for the nearest beacon that does not burn yet.
func _beacon_goal() -> Dictionary:
	var best := nearest_beacon()
	if chosen == "" and not beacons.arch.lit and not Game.has("folk", "zhou") and (Game.has("story", "zhou") or Game.bag.has("oar")) and near(people.zhou.global_position, 70.0):
		best = "arch"                  # in the middle of Zhou's errand
	var far: float = player.global_position.distance_to(beacons[best].global_position) if best != "" else INF
	if far < {light = 70.0, obs = 45.0, arch = 45.0}.get(best, 0.0):
		_close = best
	elif far > 100.0 or _close != best:
		_close = ""
	match best:
		"light":
			if not Game.has("hush", "light"):
				return {text = "isles.goal.light.hush" if _close == best else "isles.goal.light.way", at = shade_in("light")}
			return {text = "isles.goal.light.climb", at = beacons.light.global_position}
		"obs":
			if mirrors.done:
				return {text = "isles.goal.obs.kindle", at = beacons.obs.global_position}
			return {text = "isles.goal.obs.mirrors" if _close == best else "isles.goal.obs.way", at = terrace.at("mirror_a").origin + Vector3.UP}
		"arch":
			var crown: Vector3 = beacons.arch.global_position
			var rowing := boat != null and boat.manned
			if near(at(-320, 224), 80.0) and not rowing:
				if beacons.arch.ready_to_kindle and near(crown, 16.0):
					return {text = "isles.goal.arch.kindle", at = crown}
				return {text = "isles.goal.arch.wind", at = at(-320, 224, 1.0) if player.global_position.y < 20.0 else crown, to = crown}
			if Game.has("folk", "zhou"):
				if rowing and near(at(-320, 224), 45.0):
					return {text = "isles.goal.arch.land", at = at(-320, 224, 1.0), to = crown}
				return {text = "isles.goal.arch.boat", at = crown if boat.manned else boat.global_position}
			if Game.bag.has("oar"):
				return {text = "isles.goal.arch.back", at = people.zhou.global_position}
			if Game.has("story", "zhou"):
				return {text = "isles.goal.arch.oar", at = at(-58.4, 106.5, 1.0)}
			return {text = "isles.goal.arch.zhou", at = people.zhou.global_position}
	return {}


func tick(_delta: float) -> void:
	if player and Game.can("glide") and not Game.has("story", "breeze"):
		_try_breeze()
	if boat and boat.manned and rings.running:
		_past_rings()
	if player and not beacons.arch.lit and not beacons.arch.ready_to_kindle and near(beacons.arch.global_position, 13.0) and player.global_position.y > 28.0:
		Game.note("story", "crown", Vector3.INF, 0)
		beacons.arch.open()
	if beacons.arch.lit:
		landing.on = false
	if not Game.has("beacon", "light") and Game.has("hush", "light") and not beacons.light.ready_to_kindle:
		beacons.light.open()


## The umbrella is tried once it has carried someone up. Whoever goes off elsewhere is not asked again.
func _try_breeze() -> void:
	var off := player.global_position - at(BREEZE.x, BREEZE.y)
	if player.mode == Player.Mode.GLIDE and off.y > 6.0 or Vector2(off.x, off.z).length() > 45.0:
		Game.note("story", "breeze", Vector3.INF, 0)


## A ring one has rowed past is let go and the next one shines: nobody has to turn a boat round for it.
func _past_rings() -> void:
	var off: Vector3 = (rings.global_transform * rings._at[rings.next]).affine_inverse() * boat.global_position
	if off.z < -4.0 and absf(off.x) < 40.0 and rings.next < rings._at.size() - 1:
		rings.next += 1


func living() -> Dictionary:
	return {gulls = 16, swallows = 8, songbirds = 10, butterflies = 14, fireflies = 40, fish = 40, crabs = 10, petals = 12, mist = 6}


func turf() -> Dictionary:
	return {height = 0.42}


## ------------------------------------------------------------------ the whale

const BERTH_OF_WHALE := Vector3(-151, 0, 74)       ## alongside the western shore, where it falls off steeply
const GLASS := 820.0                               ## the ball this world lies in: see the net in lay()


## All beacons burn: the whale rises, takes the traveller on its back, and goes up through the sky.
func warden() -> void:
	if _awake:
		return
	_awake = true
	var again := Game.has("story", "whale")
	whale = Whale.new()
	whale.world = self
	add_child(whale)
	great = whale
	if not again:
		await _pause(6.0)
		await until(func() -> bool: return not player.held and not Ui.speech.busy())
		Sound.music("warden", 4.0)
		var out := place("bay") + Vector3(-34, 0, -8)
		if near(out, 900.0):
			player.cam.face(out + Vector3.UP * 6.0, 1.6)
		await whale.breach(out, 0.5)
		Game.note("story", "whale", Vector3.INF, 0)
		await Ui.poem(["isles.whale.1", "isles.whale.2"] as Array[String], 4.0)
	await whale.surface(BERTH_OF_WHALE, 0.0)
	await whale.wait_for_rider()
	await _ascent()


## Out of the bay, once round the isles that shine again, and up. The music breaks open at its fortieth second: that is when the sky does.
func _ascent() -> void:
	Ui.goal("")
	Ui.quiet(true)
	player.held = true
	Sound.music("warden", 1.0)
	# between the islets, with room for the lens beside it
	var round_the_isles: Array[Vector3] = [BERTH_OF_WHALE + Vector3(0, -2.45, 0), Vector3(-160, -2.4, 36), Vector3(-196, -2.3, 13), Vector3(-248, -2.2, 36), Vector3(-262, -2.2, 96), Vector3(-243, -2.2, 172),
		Vector3(-196, -2.2, 226), Vector3(-130, -2.2, 243), Vector3(-62, -2.2, 233), Vector3(-6, -2.2, 240), Vector3(44, -2.2, 268), Vector3(112, -2.2, 274), Vector3(190, -2.6, 214)]
	whale.carry(Warden.path(round_the_isles), 30.0, true, false)
	passer.come_by(deg_to_rad(215.0), -1.0, 1300.0)               # whom one is on the way to
	chase(whale, Vector3(15, 7, 21), Vector3(12, 6, 26), Vector3(0, 2, -6), Vector3(0, 3, -14), 9.0, 50.0)
	await _pause(8.8)
	await chase(whale, Vector3(-16, 5, 10), Vector3(-20, 9, 18), Vector3(6, 3, -14), Vector3(26, 9, -30), 10.0, 56.0)
	await chase(whale, Vector3(7, 7, 24), Vector3(3, 9, 30), Vector3(0, 5, -20), Vector3(0, 12, -40), 11.0, 60.0)
	# up: a wide turn round the peak, narrower and steeper towards the crown of the sky
	var up: Array[Vector3] = [round_the_isles[-1]]
	var turn := 1.35 * TAU
	var from := atan2(190.0, 214.0)
	for i in range(1, 15):
		var k := i / 14.0
		var a := from + turn * pow(k, 0.9)
		var r := lerpf(287.0, 34.0, pow(k, 1.25))
		up.append(Vector3(sin(a) * r, lerpf(-2.6, 30.0 + GLASS - 30.0, pow(k, 1.45)), cos(a) * r))
	var pane := Pane.new(GLASS, up[-1] + Vector3.UP * 30.0 - Vector3(0, 30, 0))
	pane.position = Vector3(0, 30, 0)
	add_child(pane)
	var curve := Warden.path(up)
	var puffs := Puffs.new()
	add_child(puffs)
	puffs.along(curve, 90, 130.0)
	puffs.come(8.0)
	Sound.ambience({wind = 0.7, wind_high = 0.5}, 6.0)
	await break_out(curve, pane, [
		[Vector3(17, -3, 13), Vector3(20, -7, 20), Vector3(0, 4, -8), Vector3(0, 6, -10), 9.0, 58.0],
		[Vector3(-9, 13, 22), Vector3(-14, 20, 25), Vector3(0, -2, -8), Vector3(4, -12, -7), 11.0, 60.0],
		[Vector3(10, 4, 27), Vector3(7, -3, 34), Vector3(0, 6, -14), Vector3(0, 14, -20), 11.5, 58.0],
		[Vector3(6, -9, 34), Vector3(3, -14, 30), Vector3(0, 16, -14), Vector3(0, 26, -10), 9.5, 62.0],
	], ["isles.up.1", "isles.up.2"] as Array[String], "celadon")


## ------------------------------------------------------------------ the end, which is the beginning

## Out of the mouth of a lantern, onto the first jetty on the first morning. Someone lies asleep there, and will need a light.
func homecoming() -> void:
	_home = true
	var end := jetty.at("end").origin
	var bench := jetty.at("bench").origin
	var planks := end + Vector3(0.62, 0, 0.3)
	var other := Trace.new({}, _first_steps())
	add_child(other)
	other.ready_to_go()
	other.figure.state = "sleep"
	var lamp_there := put("hand_lantern", planks, 0.3, 1.0, false)
	var inside := Tiny.new("candlestar", 0.075)
	inside.position = planks + Vector3.UP * 0.12
	add_child(inside)
	inside.make()
	little = inside                              # the white paper is not lifted before it can be seen
	var beside := end + Vector3(-1.15, 0, -1.4)
	player.warp(beside, toward(beside, other.global_position))
	player.figure.gaze = other.global_position + Vector3.UP * 0.3
	player.cam.near = 0.012
	Sound.music("title", 5.0)
	Sound.ambience({waves = 0.8, wind = 0.3})
	var mouth := planks + Vector3.UP * 0.2
	var a := Transform3D(Basis(), mouth + Vector3(0.05, 0.16, 0.10)).looking_at(planks + Vector3.UP * 0.1)
	# high enough that no post of the jetty comes between the lens and the sleeper on the whole way out
	var b := view(mouth + Vector3(0.9, 0.75, 1.3), end + Vector3(-0.2, 0.45, -0.4))
	var c := view(end + Vector3(3.4, 3.0, 5.2), end + Vector3(0, 1.35, -4.0))
	player.cam.shot(a, a, 0.0, 46.0)
	await Main.seen()
	await player.cam.shot(a, b, 7.0, 46.0)
	player.cam.shot(b, c, 9.0, 44.0)
	await _pause(1.5)
	await Ui.poem(["isles.home.1", "isles.home.2"] as Array[String], 4.5)
	await player.cam.release(2.4)
	player.cam.near = 0.08
	player.figure.gaze = Vector3.INF
	Ui.quiet(false)
	player.hold(false)
	var never := func() -> bool: return false
	_told = {text = "isles.home.goal.take", at = planks, done = never}
	await use_once("ui.use.take", planks)
	Sound.play("pickup", planks)
	lamp_there.queue_free()
	inside.queue_free()
	little = null
	_told = {text = "isles.home.goal.put", at = bench, done = never}
	await use_once("ui.use.put", bench - Vector3.UP * 0.4)
	var given := put("hand_lantern", bench, 0.3, 1.0, false)
	Sound.play("lamp_kindle", bench)
	Fx.burst("light", bench, {size = 0.9})
	var glow := Fx.gleam(Color(1.0, 0.76, 0.42, 0.9), 0.8, 0.35)
	glow.position = bench + Vector3.UP * 0.15
	add_child(glow)
	await _pause(1.2)
	Ui.toast("isles.home.toast")
	other.figure.state = "sit"
	await _pause(1.6)
	_told = {text = "isles.home.goal.walk", at = func() -> Vector3: return other.global_position + Vector3.UP * 1.8, done = never}
	other.took_lantern.connect(func() -> void:
		Fx.burst("light", bench, {size = 0.9})
		given.queue_free()
		glow.queue_free())
	await other.play()
	other.figure.speed = 0.0
	if Game.bag.has("oil"):
		_told = {text = "isles.goal.oil", at = func() -> Vector3: return people.deng.global_position + Vector3.UP * 0.6, done = never}
		await until(func() -> bool: return not Game.bag.has("oil"))
	_told = {}
	show_goal()
	# a talk begun on the way is heard to its end, or it would lie over the last picture and give the traveller free in the middle of it
	await until(func() -> bool: return not player.held and not player._out and not Ui.speech.busy())
	player.hold(true)
	Ui.quiet(true)
	await _last_look(other)
	create_tween().tween_property(post, "paper", 1.0, 3.0)
	await _pause(3.2)
	sky.set_hour(hour(stage()))
	for u in _stilled:
		u.on = true
	other.queue_free()
	if is_instance_valid(given):
		given.queue_free()
		glow.queue_free()
	await Ui.poem(["story.credits.2"] as Array[String], 3.6)
	await Ui.poem(["story.credits.3", "story.credits.4"] as Array[String], 4.2)
	_home = false
	Game.homing = false
	Sound.music("isles")
	player.cam.release(0.0)
	player.figure.gaze = Vector3.INF
	player.warp(arrival().origin, 0.0)
	create_tween().tween_property(post, "paper", 0.0, 3.0)
	Ui.quiet(false)
	player.hold(false)
	Ui.place("story.isles")
	Ui.toast("story.round", {n = Game.cycle})
	Game.store()


## The last long look: whoever woke there goes on inland with the light, and the picture draws back, every second by the same share of
## the way it has come, from behind their shoulder to where this whole world lies below as one small round thing in a lake.
func _last_look(other: Trace) -> void:
	var here := other.global_position
	_stilled.assign(get_children().filter(func(c: Node) -> bool: return c is Updraft and c.on and c.global_position.distance_to(here) < 80.0))
	for u in _stilled:
		u.on = false                       # its mist would lie before the lens
	var told := other.rows.size()
	for spot: Vector2 in [Vector2(34, 90), Vector2(-85, -150)]:
		if Vector2(here.x, here.z).distance_to(spot) > 50.0:
			other.go_on(way.walk(here, at(spot.x, spot.y)), 2.3)
			break
	_wade(other.rows, told)
	var stand := other.rows.slice(-Trace.WIDE)       # where the way is over they stand still
	stand[4] = 0.0
	other.rows = other.rows + stand
	other.play()
	var ahead := (other.where(9.0) - here) * Vector3(1, 0, 1)
	ahead = ahead.normalized() if ahead.length() > 3.0 else Vector3.FORWARD
	player.figure.gaze = here + ahead * 20.0 + Vector3.UP
	var out := Vector3(sin(1.04), 0, cos(1.04))               # so that the giant jetty stands in the last picture, beside the name
	var whole := out * 370.0 + Vector3.UP * 400.0 - here      # still under the glass
	var last := Basis.looking_at(Vector3.DOWN * 0.49 - out)
	var pose := func(k: float, near: Vector3) -> Transform3D:
		var eye := here + near.normalized().slerp(whole.normalized(), smoothstep(0.0, 0.8, k)) * near.length() * pow(whole.length() / near.length(), k)
		var seen := view(eye, here + ahead * 5.0 + Vector3.UP * 1.1)
		seen.basis = seen.basis.slerp(last, smoothstep(0.25, 1.0, k))
		return seen
	var near := Vector3.ZERO
	for turn: float in [0.0, 0.35, -0.35, 0.7, -0.7, 1.05, -1.05]:
		near = -ahead.rotated(Vector3.UP, turn) * 5.5 + Vector3.UP * 2.3
		var open := func(i: int) -> bool: return _open_air(pose.call(i * 0.08, near).origin, pose.call(i * 0.08 + 0.08, near).origin)
		if range(7).all(open):
			break
	_draw_back(pose.bind(near), 31.5)
	var late := hour("golden" if stage() == "golden" else "day")          # the further away, the faster its hours go: a morning passes down there
	late.haze = Vector4(0.0006, 0.0018, 5, 1.0)                           # in clear air, for the far shore of the small sea is 900 m away
	sky.sweep(late, 24.0)
	await _pause(1.6)
	await Ui.poem(["story.end.3", "story.end.4"] as Array[String], 4.5)
	await Ui.poem(["story.end.1", "story.end.2"] as Array[String], 4.5)
	Ui.place("story.credits.1", "story.credits.under")
	await _pause(7.5)


## Moves the picture along: pose gives the camera for 0..1. It starts and ends gently, and until then never stands still.
func _draw_back(pose: Callable, seconds: float) -> void:
	var cam := player.cam
	cam.shot(pose.call(0.0), pose.call(0.0), 0.0, 52.0)
	var mine := cam._take
	var t := 0.0
	while t < seconds and mine == cam._take:
		await World.frame()
		if not is_inside_tree():
			return
		t += get_process_delta_time()
		if mine == cam._take:
			var x := minf(t / seconds, 1.0)
			x = x * x / (x + 0.08) * 1.08
			cam._pose = pose.call(1.0 - (1.0 - x) * (1.0 - x))


## A way over the water is laid on top of it. From this entry on, whoever goes there wades, and swims where it is deep.
func _wade(rows: Array, from: int) -> void:
	for i in range(from, rows.size(), Trace.WIDE):
		if way.floor_at(rows[i], rows[i + 2]) <= 0.0:
			var bed := land.y_at(rows[i], rows[i + 2])
			rows[i + 1] = maxf(bed, -Player.FLOAT)
			if bed < -Player.DEEP:
				rows[i + 5] = Trace.STATES.find("swim")


## Can a camera go straight from a to b, through no crown and no rock?
func _open_air(a: Vector3, b: Vector3) -> bool:
	var rows: PackedFloat32Array = land.lists.pine
	for k in range(0, rows.size(), 8):
		var tree := Vector3(rows[k], rows[k + 1], rows[k + 2])
		var by := Geometry3D.get_closest_point_to_segment(tree + Vector3.UP * 7.0, a, b)
		if Vector2(by.x - tree.x, by.z - tree.z).length() < 5.0 and by.y < tree.y + 13.0:
			return false
	return get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(a, b, 3)).is_empty()


## What the traveller did in the very first minute; where nobody remembers, what most people do.
func _first_steps() -> Array:
	if Game.trace.size() >= Trace.WIDE * 60:
		return Game.trace
	var out: Array = []
	var p := arrival().origin
	var bench := jetty.at("bench").origin
	for q: Array in [[p, 14, 0], [Vector3(bench.x - 0.6, 1.2, bench.z + 0.5), 26, 0], [Vector3(15, 1.2, 206), 30, 1], [at(12, 190), 40, 1], [at(4, 166), 60, 1], [at(-2, 140), 66, 1]]:
		var from := p if out.is_empty() else Vector3(out[-7], out[-6], out[-5])
		for i in q[1]:
			var k := smoothstep(0.0, 1.0, (i + 1.0) / q[1])
			var r: Vector3 = from.lerp(q[0], k)
			r.y = maxf(r.y, land.y_at(r.x, r.z))
			var walked: float = from.distance_to(q[0]) / (q[1] * Trace.PACE)
			out.append_array([r.x, r.y, r.z, toward(from, q[0]) if walked > 0.1 else 0.0, walked, 0, q[2]])
	return out


## ------------------------------------------------------------------ seen from the valley

func landmarks() -> Array:
	return few("pine", TREES, 2, 1.7) + few("bush", BUSHES, 2, 1.8) + [["jetty", Vector3(15, 0, 206), 0.0, 1.2], ["lighthouse", place("lighthouse"), PI, 1.5], ["observatory", Vector3(161, INF, 33), PI, 1.3],
		["arch_rock", ARCH, 0.0, 1.0], ["white_house", place("white"), 0.0, 1.5], ["house_a", place("house_a"), 0.0, 1.5], ["house_b", place("house_b"), 1.0, 1.5],
		["house_c", place("house_c"), 2.0, 1.5], ["house_d", place("house_d"), 3.0, 1.5], ["maple", place("maple"), 0.0, 1.3]]
