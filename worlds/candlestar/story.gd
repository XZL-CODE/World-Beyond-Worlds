extends "res://worlds/candlestar/world.gd"
## Who is here at the end of everything, and what happens: a lantern that strayed, three figures in the stars, the first keeper,
## a whale that becomes a bird.

const Constellation := preload("res://worlds/candlestar/constellation.gd")
const Homes := preload("res://worlds/candlestar/homes.gd")
const Candle := preload("res://worlds/candlestar/candle.gd")
const MoonBoat := preload("res://worlds/candlestar/moon_boat.gd")
const Scroll := preload("res://worlds/candlestar/scroll.gd")
const Shadow := preload("res://worlds/inkcloud/passer.gd")

const PEOPLE := {
	diniang = Shadow.LOOK,
	chu = {robe = 0xB9B2A2, under = 0xE6E0D0, trim = 0x8C8676, sash = 0x6E6552, hair = 0xE4E0D6, hat = "buns", size = 0.70, age = 0.15, eyes = "droop", eye_gap = 0.060, wrinkles = true, brows = "soft", hold = "lantern", cut = "short", legs = 0x7C766A},
}
const FIGURES: Array[String] = ["whale", "crane", "dragon"]
const STRAY := Vector3(-9, 15.0, 440)          ## where the lantern hangs that went up
const LAMP_HOOK := Vector3(0.05, 3.98, 0.60)   ## in the roof of the lookout of a salt house
const STAND := Vector3(-5.6, 0, 478.6)         ## the low table with the painting
const BIG := 1.5                               ## of the table
const DEEP := Vector3(-150, 0, 78)             ## the one place where this sea is a sea
const MOUTH := 1012.0                          ## height of the lantern's open mouth

var whale: Whale
var candle: Candle
var homes: Homes
var stars: Dictionary = {}                     ## beacon id -> Constellation

var _stray: Prop
var _stray_light: MeshInstance3D
var _trail := PackedVector3Array()             ## the lantern's way home
var _gone := 0.0                               ## metres of it behind the lantern
var _table: Prop                               ## Chu's lamp
var _lamp_fire: Flame
var _look_in: Spot
var _awake := false
var _at_wick := false                          ## up on the wick-stone, or only just off it
var _leaving := false                          ## on the great creature's back, and nothing left to do
var _step := 22.0                              ## seconds to the next footfall of whoever carries this world


## Whoever can fly needs no road: the guide goes straight there, over whatever stands between.
class AirWay extends Way:
	func find(from: Vector3, to: Vector3) -> PackedVector3Array:
		var high := to.y - maxf(floor_at(to.x, to.z), 0.0) > HIGH or absf(to.y - from.y) > 12.0
		if not Game.can("fly") or not high and from.distance_to(to) < 60.0:
			return super(from, to)
		var out := PackedVector3Array()
		var n := maxi(2, int(from.distance_to(to) / 4.0))
		for i in n:
			var p := from.lerp(to, float(i) / n)
			var q := from.lerp(to, float(i + 2) / n)
			out.append(Vector3(p.x, maxf(p.y, maxf(maxf(floor_at(p.x, p.z), floor_at(q.x, q.z)), 0.0) + 1.0), p.z))
		out.append(to)
		return out


func props() -> Array[String]:
	return super() + (["scroll_stand", "salt_house_a", "salt_house_b", "salt_lanterns", "salt_lamp", "star_node", "keeper_lamp", "wick_rail", "salt_bridge", "float_lantern", "moon_boat", "chair_small", "hand_lantern", "beacon", "stone_lamp", "whale", "peng"] as Array[String])


## The flame leans close only at the end; before it there is an hour in which the river of stars grows warm.
func stages() -> Array[String]:
	return ["ember", "deep", "river", "warm", "lean"]


func hour(h: String) -> Dictionary:
	if h == "warm":
		var w := Hours.blend(super("river"), super("lean"), 0.42)
		w.flame = Vector4(1.15, 0.95, 0.12, 0.1)
		return w
	return super(h)


func cradle() -> Dictionary:
	return {world = "inkcloud", prop = "scroll_stand", at = at(STAND.x, STAND.z), yaw = 2.43, size = BIG, inside = Vector3(-0.09, 0.47, 0) * BIG, radius = 0.40 * BIG, reach = 2.6}


func _set_down_cradle() -> void:
	super()
	var day := Scroll.new(self, little)
	day.position = little.position + Vector3.UP * 0.8
	add_child(day)


func lay() -> void:
	way = AirWay.new(land)
	await super()
	await breathe()
	_shore()
	_home_shore()
	await breathe()
	_wick()
	_horns()
	await breathe()
	_far_north()
	_garden()
	_lights()
	await breathe()
	_glimmers()
	_people()
	homes = Homes.new()
	add_child(homes)
	await homes.setup(self, _street())
	candle = Candle.new()
	add_child(candle)
	candle.setup(self)


## ------------------------------------------------------------------ what stands where

func _shore() -> void:
	put("moon_boat", Vector3(8.6, -0.04, 468.4), 0.9)
	for q: Array in [[4.6, 473.4, 0.4], [5.5, 472.6, 1.7], [3.9, 472.5, 2.6], [5.1, 471.6, 0.2]]:
		_soften(put("float_lantern", at(q[0], q[1], 0.02), q[2], 1.0, false), 0.4)
	for q: Array in [[-7.9, 478.9, 0.3], [-4.6, 481.0, 1.4]]:
		_soften(put("float_lantern", at(q[0], q[1], 0.02), q[2], 0.8, false), 0.5)
	put("chair_small", at(5.6, 476.4), -0.7)


## Many lanterns close together: each gives less.
static func _soften(p: Prop, k: float) -> void:
	for g in p.glows:
		g.full *= k


func _home_shore() -> void:
	for h: Array in [["home_a", "salt_house_a"], ["home_b", "salt_house_b"], ["home_c", "salt_house_a"], ["home_d", "salt_house_b"]]:
		var here := place(h[0])
		var road := _nearest_on_street(here)
		var out := here - road
		out.y = 0.0
		if out.length() < 5.0:
			out = (Vector3(-1, 0, 0) if h[0] == "home_a" else Vector3(-0.8, 0, -0.6) if h[0] == "home_d" else Vector3(0.4, 0, 1.0))
		var stand := road + out.normalized() * maxf(out.length(), 8.6)
		put(h[1], at(stand.x, stand.z, -0.08), toward(stand, road) + PI, 1.0)
	for id: String in rooms:
		_lights_in(rooms[id])


## The lanterns over the bench, or the large one under the lookout: dark until somebody lights them, and out again when asked.
func _lights_in(home: Room) -> void:
	var row := home.id.begins_with("salt_house_a")
	var light := Prop.make("salt_lanterns" if row else "salt_lamp", false, false)
	light.set_lit(0.0)
	light.position = Vector3.ZERO if row else LAMP_HOOK
	home.inner.add_child(light)
	var spot: Spot = home.spots.play_1_lamp_kindle
	spot.label = "ui.use.kindle"
	home.does("play_1_lamp_kindle", func() -> void:
		var on := spot.label == "ui.use.kindle"
		spot.label = "ui.use.dark" if on else "ui.use.kindle"
		if on:
			await home._play("lamp_kindle", spot)
		else:
			home._face(player, spot.global_position)
			player.figure.play("pulse")
		var t := light.create_tween().set_parallel()
		t.tween_method(light.set_lit, 0.0 if on else 1.0, 1.0 if on else 0.0, 1.4)
		if not row:      # the rope runs over a hook: whoever lights it pulls it up
			t.tween_property(light, "position:y", LAMP_HOOK.y + (0.32 if on else 0.0), 2.2).set_trans(Tween.TRANS_SINE)
		await t.finished)


func _nearest_on_street(p: Vector3) -> Vector3:
	var best := Vector3.INF
	for l: String in ["home", "horn", "east_horn"]:
		for q: Vector3 in land.lines[l]:
			if q.distance_to(p) < best.distance_to(p):
				best = q
	return best


## Places along the street for whoever is at home, by turns on its two sides, each looking at the road.
func _street() -> Array[Transform3D]:
	var road := PackedVector3Array(land.lines.home) + PackedVector3Array(land.lines.horn).slice(1)
	var out: Array[Transform3D] = []
	var run := 0.0
	var due := 5.0
	for i in road.size() - 1:
		run += road[i].distance_to(road[i + 1])
		if run < due:
			continue
		var way := (road[i + 1] - road[i])
		way.y = 0.0
		var side := way.normalized().cross(Vector3.UP) * (1.0 if out.size() % 2 == 0 else -1.0)
		var p := road[i] + side * 2.7
		var free := p.distance_to(place("lamp_2")) > 4.0 and p.distance_to(place("vista_a")) > 5.0
		for q: Prop in _solid:
			free = free and Vector2(q.position.x - p.x, q.position.z - p.z).length() > 5.6
		if free:
			out.append(Transform3D(Basis(Vector3.UP, toward(p, road[i] + way * 0.4)), at(p.x, p.z)))
			due = run + 4.6
		else:
			due = run + 0.8
	return out


func _wick() -> void:
	var top := place("wick_top")
	for i in 5:
		var a := PI * 0.5 + (i - 2) * deg_to_rad(24.0) + 0.9      # to the south-west, where the deep is
		if i == 2:
			continue
		put("wick_rail", at(top.x + cos(a) * 7.0, top.z + sin(a) * 7.0), atan2(cos(a), sin(a)) + PI)
	put("chair_small", at(top.x + 2.2, top.z + 1.6), 2.4)
	_look_in = Spot.new("candlestar.use.lantern", 6.0, _look_inside)
	_look_in.position = top
	add_child(_look_in)


func _horns() -> void:
	for f in FIGURES:
		var top := place(f + "_star")
		var foot := place(f + "_foot")
		var out := _figure_way(f)
		beacon(f, top + out - out.cross(Vector3.UP) * 5.6, atan2(-out.x, -out.z), Game.has("story", "sign_" + f))
		var c: Constellation = Constellation.new()
		add_child(c)
		c.setup(self, f, _eye(f), foot + Vector3.UP * 2.0)
		c.joined.connect(_on_joined.bind(f))
		stars[f] = c
		if c.done:
			heavens.set_sign(f, 1.0, 1.0)
		way.climb(PackedVector3Array(land.lines[f + "_road"]))
		var off := (foot - top) * Vector3(1, 0, 1)
		hush.add(f, foot + off.normalized() * 15.0, 19.0, 5 if f != "dragon" else 6)
	way.climb(PackedVector3Array(land.lines.wick_road))
	hush.add("garden", place("garden"), 22.0, 4)
	hush.add("keeper", place("first_keeper"), 17.0, 5)


## Which way the figure hangs, seen from its horn: level, length 1.
func _figure_way(f: String) -> Vector3:
	var sum := Vector3.ZERO
	for d: Vector3 in land.lines["sky_" + f]:
		sum += d
	sum.y = 0.0
	return sum.normalized()


## From here the stars cover their painted likeness; the picture at the end is taken from here.
func _eye(f: String) -> Vector3:
	return place(f + "_star") - _figure_way(f) * 7.5 + Vector3.UP * 2.6


func _far_north() -> void:
	var here := place("first_keeper")
	_table = put("keeper_lamp", here, 0.0)
	_lamp_fire = Flame.new(0.7)
	_lamp_fire.position = _table.at("flame").origin
	add_child(_lamp_fire)
	_burn_keeper(1.0 if Game.has("folk", "chu") else 0.0, 0.0)


## Two chairs under the crystal trees, and a boat that knows a way of its own.
func _garden() -> void:
	var here := place("garden")
	put("chair_small", at(here.x - 5.0, here.z + 4.0), 2.2)
	put("chair_small", at(here.x - 6.6, here.z + 2.9), 1.2)
	put("salt_bridge", Vector3(150, -0.35, 301.5), 2.0)
	var boat := MoonBoat.new()
	add_child(boat)
	boat.setup(self, Vector3(141, -0.04, 266), PI * 0.5)


func _burn_keeper(k: float, seconds: float) -> void:
	_lamp_fire.set_amount(k, seconds)
	if seconds <= 0.0:
		_table.set_lit(k)
	else:
		create_tween().tween_method(_table.set_lit, 0.0, k, seconds)


func _lights() -> void:
	var names: Array[String] = ["shore", "home", "garden", "wick", "keeper", "whale", "crane", "dragon", "shoal", "west", "north", "east"]
	for i in names.size():
		var p := place("lamp_%d" % (i + 1))
		lamp(names[i], Vector3(p.x, maxf(p.y, -0.06), p.z), land.places["lamp_%d" % (i + 1)].yaw)
	# for whoever climbs: spires of salt out in the shallows, the last of them the tallest
	_needle("drop", 0, Vector2(-83, -166), 0.5, 1.2).with("shell", 0.95, 0.5, 0.6, 0.6)
	_needle("candle", 1, Vector2(334, 322), 2.1, 1.3).hang("hand_lantern", 2.0)
	_needle("ladder", 2, Vector2(-252, -288), 4.0, 1.4).with("paper_crane", 0.8, 0.8, 0.4, 1.3)
	_needle("mast", 2, Vector2(454, -141), 1.2, 1.4).with("rope_coil", 0.9, 0.7, 0.4, 0.7)
	_needle("long", 3, Vector2(-473, 57), 3.0, 1.7).with("bottle", 0.9, 0.7, 0.4, 0.7)
	vista("a", place("vista_a"), Vector3(-100, 6, 30))
	vista("b", place("vista_b"), Vector3(0, 60, 0))
	vista("c", place("vista_c"), Vector3(-118, 5, -462))
	for u: Array in [[-24, 432, 34.0], [-90, 330, 40.0], [150, 214, 38.0], [-262, -40, 56.0], [120, -236, 90.0], [292, 92, 70.0], [-30, -330, 40.0]]:
		var air := updraft(at(u[0], u[1]), 4.2, u[2], 9.0)
		air.tint = Color(1.0, 0.84, 0.52)


func _needle(id: String, which: int, where: Vector2, yaw: float, size: float) -> Peak:
	var foot := Vector3(where.x, minf(land.y_at(where.x, where.y), 0.0), where.y)
	var rock := put("candlestar_needle_%d" % which, foot, yaw)
	return peak(id, foot + Vector3.UP * (rock.data.bounds.end.y - 0.12), yaw, size)


func _glimmers() -> void:
	var foot := func(f: String) -> Vector3: return place(f + "_foot")
	# the first flight: up to the lantern that strayed
	glimmers_along("first", [Vector3(-1, 3.5, 464), Vector3(-5, 8, 454), Vector3(-9, 13, 444)] as Array[Vector3], 5)
	# after the lantern, low over the mirror and high over the bar by turns
	glimmers_along("home_way", [Vector3(-40, 3, 452), Vector3(-78, 13, 428), Vector3(-116, 3, 398), Vector3(-150, 15, 352), Vector3(-188, 7, 312)] as Array[Vector3], 13)
	# up round the feet of the horns, to where the figures begin
	for f in FIGURES:
		var c: Constellation = stars[f]
		var a: Vector3 = foot.call(f) + Vector3.UP * 14.0
		var b: Vector3 = c._home[0] + Vector3.DOWN * 12.0
		var aside := (b - a).cross(Vector3.UP).normalized() * 16.0
		glimmers_along("rise_" + f, [a, a.lerp(b, 0.35) + aside, a.lerp(b, 0.7) - aside * 0.5, b] as Array[Vector3], 9)
	# from horn to horn, through the middle of the sky
	glimmers_along("over_deep", [Vector3(-300, 60, -60), Vector3(-226, 26, 10), Vector3(-150, 6, 78), Vector3(-90, 26, 40), Vector3(-34, 50, 8)] as Array[Vector3], 11)
	glimmers_along("over_east", [Vector3(30, 48, 10), Vector3(130, 70, 60), Vector3(230, 74, 70), Vector3(318, 90, 44)] as Array[Vector3], 9)
	glimmers_along("over_north", [Vector3(180, 104, -330), Vector3(70, 80, -400), Vector3(-40, 34, -442), Vector3(-108, 12, -458)] as Array[Vector3], 9)
	glimmers_round("ring_wick", place("wick_top") + Vector3.UP * 2.0, 13.0, 8, 44.0 - place("wick").y)
	glimmers_on("garden", 6, 0.1, 0.9)


## ------------------------------------------------------------------ people

func _people() -> void:
	var here := at(7.4, 475.2)
	var d := folk("diniang", PEOPLE.diniang, here, toward(here, Vector3(5, 0, 466)))
	d.on_talk = _talk_diniang
	d.routine = [{at = here, wait = 13.0, does = "stand", yaw = toward(here, Vector3(5, 0, 466))}, {at = at(5.8, 474.0), wait = 9.0, does = "kneel", yaw = toward(at(5.8, 474.0), Vector3(4.6, 0, 472.6))},
		{at = at(9.4, 477.0), wait = 8.0, does = "work", yaw = toward(at(9.4, 477.0), Vector3(19, 0, 479))}]
	var lit := Game.has("folk", "chu")
	var stand := place("first_keeper") + Vector3(3.4, 0, 3.0)
	var seat := _table.at("seat")
	var c := folk("chu", PEOPLE.chu, seat.origin if lit and _table.has_mark("seat") else at(stand.x, stand.z), PI * 0.9)
	c.on_talk = _talk_chu
	c.figure.show_thing("lantern", 0.55 if lit else 0.0)
	if lit:
		c.does = "sit"
		c.rotation.y = seat.basis.get_euler().y
	_trail = PackedVector3Array(land.lines.sandbar_2) + PackedVector3Array(land.lines.home).slice(1)
	if not Game.has("item", "stray") or Game.has("folk", "diniang"):
		_set_adrift()
	_marks()


## The lantern that strayed: up in the air, on its way home, or there.
func _set_adrift() -> void:
	_stray = put("float_lantern", STRAY, 0.4, 1.3, false)
	_stray.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF      # it drifts in _process
	_stray.set_lit(1.0)
	_stray_light = Fx.gleam(Color(1.0, 0.74, 0.40, 0.75), 3.2, 0.4)
	_stray.add_child(_stray_light)
	if Game.has("story", "home"):
		_gone = INF


func _marks() -> void:
	people.diniang.wants = Game.count("lamp") > 0 and (not Game.has("story", "diniang") or Game.bag.has("lantern"))
	people.chu.wants = not Game.has("folk", "chu")


func _talk_diniang() -> void:
	var f: Folk = people.diniang
	if Game.count("lamp") == 0:
		await f.say("candlestar.diniang.dark.")
	elif Game.bag.has("lantern"):
		await f.say("candlestar.diniang.gift.")
		Game.give("lantern")
		f.thank()
		_let_go()
	elif not Game.has("story", "diniang"):
		if Game.cycle > 1:
			await f.say("candlestar.diniang.again.")
		var hello := Text.keys("candlestar.diniang.hello.")
		await Ui.talk(f, hello.slice(0, 2))
		f.figure.play("point")
		_look_after_it()
		await Ui.talk(f, hello.slice(2, 3))
		player.figure.gaze = f.figure.point("head")
		player.cam.shot(player.cam.global_transform, f._over_shoulder(player), 1.2, 42.0)
		await Ui.talk(f, hello.slice(3))
		await gift("fly")
		Game.note("story", "diniang", Vector3.INF, 0)
	elif not Game.has("folk", "diniang"):
		await f.say("candlestar.diniang.wait.")
	elif not Game.has("story", "told"):
		if Game.has("folk", "weiniang", "celadon"):
			await f.say("candlestar.diniang.sister.")
		await f.say("candlestar.diniang.after.")
		Game.note("story", "told", Vector3.INF, 0)
	elif may_leave():
		await f.say("candlestar.diniang.late.")
	else:
		await f.chat()
	_marks()


## Up past the traveller to the lantern that hangs in the sky, with the flame behind it.
func _look_after_it() -> void:
	var from := player.global_position
	var off := (STRAY - from) * Vector3(1, 0, 1)
	var ahead := off.normalized()
	var eye := view(from - ahead * 3.4 + ahead.cross(Vector3.UP) * 1.3 + Vector3.UP * 1.1, from + ahead * 12.0 + Vector3.UP * 5.6)
	player.figure.gaze = STRAY
	player.cam.shot(player.cam.global_transform, eye, 1.6, 50.0)


## Out of the hand and onto its way.
func _let_go() -> void:
	_set_adrift()
	_gone = 0.0
	_stray.position = people.diniang.global_position + Vector3(0, 1.2, 0)
	Sound.play("pickup", _stray.position)
	Fx.burst("light", _stray.position)


func _talk_chu() -> void:
	var f: Folk = people.chu
	if Game.has("folk", "chu"):
		if Game.has("story", "oil"):
			await f.chat()
		else:
			await _lend_back(f)          # helped before there was any oil to carry
	elif not Game.has("hush", "keeper"):
		await f.say("candlestar.chu.dark.")
	else:
		if Game.cycle > 1:
			await f.say("candlestar.chu.again.")
		await f.say("candlestar.chu.hello.")
		var said := await Ui.choose(["candlestar.chu.answer.burns", "candlestar.chu.answer.out"] as Array[String])
		await f.say("candlestar.chu.burns." if said == 0 else "candlestar.chu.out.")
		await _pause(0.6)
		await f.say("candlestar.chu.fire.")
		await _hand_on_the_light(f)
		await f.say("candlestar.chu.thanks.")
		if notes() > 0:
			await f.say("candlestar.chu.notes.")
		await _lend_back(f)
		f.thank()
		_take_seat(f)
	_marks()


## What was borrowed for the first lamp goes back with whoever is on the way round.
func _lend_back(f: Folk) -> void:
	var lines := Text.keys("candlestar.chu.oil.")
	await Ui.talk(f, lines.slice(0, 3))
	Game.note("story", "oil", Vector3.INF, 0)
	Game.take("oil")
	Sound.play("pickup", f.global_position)
	Ui.toast("ui.toast.got", {thing = "@candlestar.item.oil"})
	await Ui.talk(f, lines.slice(3))


## He has stood long enough.
func _take_seat(f: Folk) -> void:
	var seat := _table.at("seat")
	await _pause(2.0)
	await f.walk_to(seat.origin, 0.9)
	f.does = "sit"
	f._home_yaw = seat.basis.get_euler().y
	create_tween().tween_property(f, "global_position", seat.origin, 0.5)


## Two lanterns held together, then three lights: his, and the first lamp of all.
func _hand_on_the_light(f: Folk) -> void:
	player.figure.play("kindle")
	await _pause(0.7)
	var there := f.figure.point("lantern")
	Sound.play("lamp_kindle", there)
	Fx.burst("light", there, {size = 0.7})
	f.figure.show_thing("lantern", 0.55)
	await _pause(1.4)
	var fire := _table.at("flame").origin
	var home := place("first_keeper")
	var off := (player.global_position - home)
	off.y = 0.0
	off = off.normalized() if off.length() > 1.0 else Vector3.BACK
	var a := view(home + off * 9.0 + off.cross(Vector3.UP) * 5.0 + Vector3.UP * 1.6, home + Vector3.UP * 2.6)
	var b := view(home + off * 15.0 + off.cross(Vector3.UP) * 8.0 + Vector3.UP * 3.4, home + Vector3.UP * 3.4)
	player.cam.shot(a, b, 6.0, 46.0)
	await _pause(0.9)
	Sound.play("beacon_kindle", fire, -4.0)
	Fx.burst("sparks", fire, {size = 1.2})
	Fx.ring(home + Vector3.UP * 0.1, 22.0, Color(1.0, 0.72, 0.36), 2.4)
	_burn_keeper(1.0, 2.5)
	Game.burns(fire)
	await _pause(4.6)
	player.cam.shot(player.cam.global_transform, f._over_shoulder(player), 1.2, 42.0)
	await _pause(0.9)


## ------------------------------------------------------------------ what happens

func begin(_first: bool) -> void:
	Game.noted.connect(_on_marks)
	if Game.has("folk", "diniang") and not Game.has("story", "home"):
		_gone = _nearest_on_trail(player.global_position)
	_teach()
	stir()


func _on_marks(_kind: String, _id: String) -> void:
	_marks()


func _teach() -> void:
	await until(func() -> bool: return Game.can("fly") and not player.held)
	if not Game.has("folk", "diniang") and not Game.steps.has("fly"):
		Ui.step("fly", "jump", "story.step.fly")
		var t := 0.0
		while t < 1.2:
			await World.frame()
			t = t + get_process_delta_time() if player.mode == Player.Mode.FLY else 0.0
		Game.steps.fly = true
		Ui.step_done("fly")


## High pools are a skin of wet salt: they shine, but nothing ripples in them.
func footing(p: Vector3, floor_body: Object = null) -> String:
	var on := super(p, floor_body)
	return "rock" if on == "water" and water_at(p) < -100.0 else on


func goals() -> Array[Dictionary]:
	var never := func() -> bool: return false
	var d: Vector3 = people.diniang.global_position + Vector3.UP * 1.8
	var out: Array[Dictionary] = [
		{text = "candlestar.goal.lamp", at = lamps.shore.global_position + Vector3.UP, done = func() -> bool: return Game.count("lamp") > 0},
		{text = "candlestar.goal.diniang", at = d, done = func() -> bool: return Game.has("story", "diniang")},
		{text = "candlestar.goal.stray", at = STRAY, done = func() -> bool: return Game.has("item", "stray")},
		{text = "candlestar.goal.back", at = d, done = func() -> bool: return Game.has("folk", "diniang")},
		{text = "candlestar.goal.home", at = _stray.position if _stray else d, done = func() -> bool: return Game.has("story", "home")},
	]
	var b := _heading()
	if b != "":
		var g := _figure_goal(b)
		if not g.has("have"):
			g.merge({have = Game.count.bind("beacon"), most = 3})
		g.done = never
		out.append(g)
	elif not Game.finished() and not _leaving:
		if whale == null and not Game.has("story", "candle"):
			_at_wick = near(place("wick_top"), 40.0 if _at_wick else 12.0)
			out.append({text = "candlestar.goal.look" if _at_wick else "candlestar.goal.wick", at = place("wick_top", 1.0), done = never})
		elif whale and whale.lying:
			out.append({text = "candlestar.goal.kun", at = whale.seat.global_position, done = never})
		else:
			out.append({text = "candlestar.goal.deep", at = DEEP, done = never})
	return out


func request(who: String) -> Dictionary:
	match who:
		"diniang":
			if Game.bag.has("lantern"):
				return back_to(who)
			if Game.has("story", "diniang"):
				return {text = "candlestar.goal.stray", at = STRAY}
		"chu":
			if not Game.has("hush", "keeper"):
				return {text = "candlestar.goal.chu.hush" if near(place("first_keeper"), 70.0) else "candlestar.goal.chu.way", at = shade_in("keeper")}
	return {}


## The beacon to go for: one picked on the map, or else the figure somebody is in the middle of, or else the nearest.
func _heading() -> String:
	var best := nearest_beacon()
	if best == "" or best == chosen:
		return best
	for f: String in stars:
		var c: Constellation = stars[f]
		if c.awake and not Game.has("beacon", f) and near(c.mark() if not c.done else beacons[f].global_position, 260.0):
			return f
	return best


## What there is to do now for one of the three figures.
func _figure_goal(f: String) -> Dictionary:
	var pre := "candlestar.goal.%s." % f
	var c: Constellation = stars[f]
	if not Game.has("hush", f):
		return {text = pre + ("hush" if near(place(f + "_foot"), 60.0) else "way"), at = shade_in(f)}
	if beacons[f].ready_to_kindle or c.done:
		return {text = pre + "kindle", at = beacons[f].global_position + Vector3.UP}
	if not c.awake:
		return {text = pre + "up", at = c.mark()}
	var what := "dive" if c.sunk() else "pearl" if c.resting() else "join"
	return {text = pre + what, at = c.mark(), have = func() -> int: return c.got, most = c.most}


## The last star is joined. Whoever did it is set down beside the beacon by nobody in particular, and the figure moves once.
func _on_joined(f: String) -> void:
	var c: Constellation = stars[f]
	Game.note("story", "sign_" + f, player.global_position, 40)
	player.hold(true)
	Ui.quiet(true)
	await _pause(0.5)
	var fire: Vector3 = beacons[f].global_position
	var out := _figure_way(f)
	var side := out.cross(Vector3.UP)
	var land_at := fire - out * 1.2 + side * 3.0
	land_at.y = land.y_at(land_at.x, land_at.z)
	var seat := Node3D.new()
	seat.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(seat)
	seat.global_transform = Transform3D(Basis(Vector3.UP, player.rotation.y), player.global_position)
	player.ride(seat)
	player.figure.state = "fly"
	_set_down(seat, land_at, atan2(-out.x, -out.z), 5.6)
	var eye := _eye(f)
	var mid := Vector3.ZERO
	for d: Vector3 in land.lines["sky_" + f]:
		mid += d
	mid = eye + (mid.normalized() + Vector3.UP * 0.16).normalized() * 100.0      # under the middle: the words stand there
	var a := Transform3D(Basis(), eye - out * 3.0 + Vector3.UP * 0.6).looking_at(mid)
	var b := Transform3D(Basis(), eye).looking_at(mid)
	player.cam.shot(a, b, 6.6, 54.0)
	Sound.dip(6.0, 5.0)
	c.stir(6.0)
	_paint_sign(f)
	await _pause(2.0)
	Ui.poem(["candlestar.sign." + f] as Array[String], 3.6)
	await _pause(4.9)
	player.ride(null)
	player.warp(land_at + Vector3.UP * 0.05, atan2(-out.x, -out.z))
	seat.queue_free()
	beacons[f].open()
	await player.cam.release(1.8)
	Ui.quiet(false)
	player.hold(false)


## Down in a wide curve, as a feather would.
func _set_down(seat: Node3D, to: Vector3, yaw: float, seconds: float) -> void:
	var from := seat.global_transform
	var bow := (to - from.origin).cross(Vector3.UP).normalized() * 14.0
	var t := 0.0
	while t < 1.0 and is_instance_valid(seat) and seat.is_inside_tree():
		await World.frame()
		t = minf(1.0, t + get_process_delta_time() / seconds)
		if not is_instance_valid(seat):
			return
		var k := smoothstep(0.0, 1.0, t)
		seat.global_transform = Transform3D(from.basis.slerp(Basis(Vector3.UP, yaw), k), from.origin.lerp(to, k) + bow * sin(k * PI) + Vector3.UP * 5.0 * sin(k * PI))
		if t > 0.96:
			player.figure.state = "walk"


## The painted figure takes over where the stars go out.
func _paint_sign(f: String) -> void:
	await _pause(4.6)
	var t := create_tween()
	t.tween_method(func(k: float) -> void: heavens.set_sign(f, lerpf(0.4, 1.0, k) + 1.2 * sin(k * PI), 1.0), 0.0, 1.0, 2.6)


func tick(delta: float) -> void:
	super(delta)
	if player == null:
		return
	for f in FIGURES:
		if Game.has("hush", f):
			stars[f].open()
	if _stray:
		_drift(delta)
	if whale == null and not Ui.speech.busy() and not passer.passing:       # while the shadow stands there its steps are heard
		_step -= delta
		if _step < 0.0:
			_footfall()


## Somebody carries this world: now and then a step can be felt.
func _footfall() -> void:
	_step = 26.0
	for i in 2:
		Sound.note("n_drum", 0, Vector3.INF, -17.0 - i * 2.0)
		player.cam.shake(0.035, 0.7)
		for l in _afloat:
			var t := l.create_tween()
			t.tween_property(l, "rotation:x", 0.10, 0.35).set_trans(Tween.TRANS_SINE)
			t.tween_property(l, "rotation:x", 0.0, 1.0).set_trans(Tween.TRANS_SINE)
		await _pause(1.25)


## ------------------------------------------------------------------ the lantern that strayed

func _drift(delta: float) -> void:
	var t := Sky3D.clock
	var me := player.global_position + Vector3.UP
	if not Game.has("item", "stray"):
		_stray.position = STRAY + Vector3(sin(t * 0.5) * 1.2, sin(t * 0.8) * 0.6, cos(t * 0.4) * 1.2)
		if Game.has("story", "diniang") and me.distance_to(_stray.position) < 5.0:
			_catch()
		return
	if not Game.has("folk", "diniang"):
		return
	var long := _long()
	if is_inf(_gone):
		_gone = long
	if _gone < long and not Game.has("story", "home"):
		var gap := me.distance_to(_stray.position)
		_gone = minf(long, _gone + delta * lerpf(17.0, 0.8, smoothstep(16.0, 46.0, gap)))
	var p := _on_trail(_gone)
	var up := 1.5 + 5.0 * pow(sin(minf(_gone, long - 20.0) * 0.019), 2.0) * smoothstep(long, long - 50.0, _gone) * smoothstep(0.0, 30.0, _gone)
	var to := Vector3(p.x, maxf(land.y_at(p.x, p.z), 0.0) + up + 0.12 * sin(t * 1.1), p.z)
	_stray.position = _stray.position.lerp(to, 1.0 - exp(-delta * 3.0)) if _stray.position.distance_to(to) < 60.0 else to
	_stray.rotation.y += delta * 0.3
	if _gone >= long and not Game.has("story", "home") and near(to, 16.0):
		Game.note("story", "home", to, 20)
		Ui.toast("candlestar.toast.settled")
		Sound.note("n_bell", 4, to)
		Fx.burst("light", to, {size = 1.6})
		Fx.ring(to + Vector3.DOWN * 1.2, 26.0, Color(1.0, 0.76, 0.42), 2.0)


func _catch() -> void:
	Game.note("item", "stray", _stray.position, 20)
	Game.take("lantern")
	player.figure.play("pick")
	Sound.play("pickup", _stray.position)
	Sound.note("n_glass", 7, _stray.position)
	Fx.burst("light", _stray.position, {size = 1.4})
	_stray.queue_free()
	_stray = null
	_marks()


func _long() -> float:
	var l := 0.0
	for i in _trail.size() - 1:
		l += _trail[i].distance_to(_trail[i + 1])
	return l


func _on_trail(d: float) -> Vector3:
	for i in _trail.size() - 1:
		var s := _trail[i].distance_to(_trail[i + 1])
		if d <= s:
			return _trail[i].lerp(_trail[i + 1], d / maxf(s, 0.01))
		d -= s
	return _trail[-1]


func _nearest_on_trail(p: Vector3) -> float:
	var best := INF
	var out := 0.0
	var run := 0.0
	for i in _trail.size():
		if i > 0:
			run += _trail[i].distance_to(_trail[i - 1])
		var far := Vector2(_trail[i].x - p.x, _trail[i].z - p.z).length()
		if far < best:
			best = far
			out = run
	return out


## ------------------------------------------------------------------ one's own lantern

## Set down on the wick and looked into: it is the first world, very small. When all the fires burn, something stirs in its bay.
func _look_inside() -> void:
	var late := may_leave() and not Game.has("story", "candle")
	var p := player
	var ahead := p.facing()
	var there := p.global_position + ahead * 0.85
	there.y = land.y_at(there.x, there.z)
	p.hold(true)
	p.velocity = Vector3.ZERO
	p.figure.play("pick")
	await _pause(0.4)
	p.figure.show_thing("has_lantern", 0.0)
	p.pose = "kneel"
	var light := put("hand_lantern", there, p.rotation.y, 1.0, false)
	Sound.play("land", there, -14.0)
	var inside := Tiny.new("isles", 0.52)
	inside.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF      # it grows by a tween, close to the lens
	inside.position = there + Vector3.UP * 0.12
	inside.scale = Vector3.ONE * 0.14
	inside.visible = false
	add_child(inside)
	inside.make()
	p.figure.gaze = there
	# from the other side: the small world before the lens, and over it the face that looks in; then down into it
	var side := ahead.cross(Vector3.UP)
	var a := view(there + ahead * 1.50 + side * 0.80 + Vector3.UP * 0.60, there - ahead * 0.30 + Vector3.UP * 0.45)
	var b := view(there + ahead * 1.30 + side * 0.50 + Vector3.UP * 0.86, there - ahead * 0.25 + Vector3.UP * 0.40)
	await p.cam.shot(p.cam.global_transform, a, 1.6, 50.0)
	p.cam.shot(a, b, 5.0, 50.0)
	Sound.dip(9.0, 6.0)
	Sound.play("keepsake_in", there, -8.0)
	await _pause(0.9)
	# the paper goes, and what is inside takes its room
	light.visible = false
	inside.visible = true
	var shine := OmniLight3D.new()        # the light it held stays
	shine.light_color = Color(1.0, 0.68, 0.38)
	shine.light_energy = 0.55
	shine.omni_range = 2.4
	shine.omni_attenuation = 1.4
	shine.shadow_enabled = false
	add_child(shine)
	shine.position = there + Vector3.UP * 0.6
	Fx.burst("light", there + Vector3.UP * 0.15, {size = 0.5})
	create_tween().tween_property(inside, "scale", Vector3.ONE, 1.8).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	await _pause(1.9)
	Game.note("keep", "lantern", there, 40)
	if late:
		await _stir_within(inside, ahead)
	else:
		await Ui.talk(null, ["candlestar.look.1"] as Array[String])
		p.cam.shot(p.cam.global_transform, _down_into(there, ahead), 3.0, 50.0)
		await Ui.talk(null, ["candlestar.look.2", "candlestar.look.3"] as Array[String])
	create_tween().tween_property(inside, "scale", Vector3.ONE * 0.14, 0.9).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	await p.cam.shot(p.cam.global_transform, a, 1.4, 50.0)
	inside.queue_free()
	light.queue_free()
	shine.queue_free()
	p.pose = ""
	p.figure.play("pick")
	p.figure.show_thing("has_lantern", 1.0)
	p.figure.gaze = Vector3.INF
	if late:
		Game.note("story", "candle", Vector3.INF, 0)
	else:
		await p.cam.release(1.2)
	p.hold(false)


func _down_into(there: Vector3, ahead: Vector3) -> Transform3D:
	return view(there + ahead * 0.56 + ahead.cross(Vector3.UP) * 0.36 + Vector3.UP * 0.62, there - ahead * 0.05 + Vector3.UP * 0.12)


func _stir_within(inside: Tiny, ahead: Vector3) -> void:
	var cam := player.cam
	var bay := inside.spot(Vector3(-214, 4, 78))
	var ring := Fx.gleam(Color(0.80, 0.92, 1.0, 1.0), 0.08, 1.2, true)
	inside.add_child(ring)
	ring.position = bay
	await Ui.talk(null, ["candlestar.look.2"] as Array[String])
	var over := cam.global_transform
	var close := _down_into(inside.position, ahead)
	cam.shot(over, close, 2.6, 50.0)
	await _pause(0.8)
	Sound.play("splash", Vector3.INF, -16.0, 1.9)
	create_tween().tween_method(func(k: float) -> void: ring.set_instance_shader_parameter("i_gleam", Vector4(0.08 + 0.18 * k, 1.2, 0.0, 1.0)), 0.0, 1.0, 2.0)
	await _pause(1.2)
	await Ui.talk(null, ["candlestar.stir.1"] as Array[String])
	# and the face looks up, out over the sea
	Sound.play("whale", DEEP, 6.0)
	player.figure.gaze = DEEP + Vector3.UP * 20.0
	cam.shot(close, over, 1.8, 50.0)
	cam.shake(0.012, 1.6)
	await _pause(1.6)
	await Ui.talk(null, ["candlestar.stir.2"] as Array[String])


## ------------------------------------------------------------------ Kun and Peng

func warden() -> void:
	if _awake:
		return
	_awake = true
	var again := Game.has("story", "whale")
	var free := func() -> bool: return player != null and not player.held and not Ui.speech.busy() and player.mode != Player.Mode.RIDE
	if again:
		candle.come(0.0)
	else:
		if not Game.has("story", "candle"):
			await _pause(3.0)
			await until(free)
			await _flame_comes()
			await until(func() -> bool: return Game.has("story", "candle"))
		else:
			candle.come(0.0)
			await until(free)
	if not is_inside_tree():
		return
	whale = Whale.new()
	whale.world = self
	add_child(whale)
	great = whale
	if not again:
		await _kun_leaps()
	await whale.surface(DEEP + Vector3(0, 0, -2), 2.5)
	_help_up()
	await whale.wait_for_rider()
	await _ride()


## Whoever comes down beside its back instead of on it is helped up from the water.
func _help_up() -> void:
	var spot := Spot.new("ui.use.ride", 9.0)
	spot.rank = 1
	spot.on_use = func() -> void:
		if await set_off():
			await whale._climb_on(player)
	whale.seat.add_child(spot)
	spot.position = Vector3.DOWN * 1.8
	await whale.mounted
	spot.queue_free()


## Out of the painted sky and over the wick-stone: the last hour of this world. Whoever is in the air sees it from there.
func _flame_comes() -> void:
	Sound.music("warden", 5.0)
	candle.come(9.0)
	if not player.is_on_floor():
		player.cam.face(Vector3(0, 74, 0), 1.6)
		return
	player.hold(true)
	Ui.quiet(true)
	var a := view(Vector3(-96, 5, 330), Vector3(0, 62, 0))
	var b := view(Vector3(-60, 9, 296), Vector3(0, 74, 0))
	await player.cam.shot(a, b, 9.0, 56.0)
	await player.cam.release(1.6)
	Ui.quiet(false)
	player.hold(false)


## Seen from low over the water, black before the flame and across it.
func _kun_leaps() -> void:
	player.hold(true)
	Ui.quiet(true)
	Sound.music("warden", 3.0)
	var off := (DEEP - place("wick_top")) * Vector3(1, 0, 1)
	var away := off.normalized().rotated(Vector3.UP, 0.24)
	var side := away.cross(Vector3.UP)
	var a := view(DEEP + away * 66.0 + side * 5.0 + Vector3.UP * 5.0, DEEP + Vector3.UP * 19.0)
	var b := view(DEEP + away * 60.0 - side * 5.0 + Vector3.UP * 7.0, DEEP + Vector3.UP * 21.0)
	player.cam.shot(a, b, 9.0, 58.0)
	await _pause(0.8)
	await whale.breach(DEEP, atan2(-side.x, -side.z))
	await player.cam.face(DEEP + Vector3.UP * 6.0, 0.1)
	Game.note("story", "whale", Vector3.INF, 0)
	player.cam.release(0.0)
	Ui.quiet(false)
	player.hold(false)
	await Ui.poem(["candlestar.kun.1", "candlestar.kun.2"] as Array[String], 4.0)


## The length of the sea, a leap, a change, once round everything, round the flame and out.
func _ride() -> void:
	var short := Game.cycle > 1
	_leaving = true
	passer.pale(6.0)
	Ui.goal("")
	Ui.quiet(true)
	player.held = true
	Sound.music("warden", 1.0)
	await _run_the_sea()
	var peng := Peng.from_whale(whale)
	great = peng
	Sound.music("candlestar", 2.0)
	chase(peng, Vector3(26, -3, 46), Vector3(10, 9, 66), Vector3(0, 3, -10), Vector3(0, 6, -20), 4.6 if short else 7.4, 58.0)
	Ui.poem(["candlestar.peng.1", "candlestar.peng.2"] as Array[String], 3.4)
	await peng.unfold(4.5 if short else 6.8)
	whale.queue_free()
	await _round_everything(peng)
	await _out(peng)


## South past the street of homes, over the bar where the lanterns are let go, and back north, faster, straight at the flame.
func _run_the_sea() -> void:
	const LOW := -2.3
	# it keeps to the deeper lanes; where salt lies in the way it leaps
	var line: Array[Vector3] = [whale.global_position, Vector3(-170, LOW, 108), Vector3(-183, LOW, 152), Vector3(-150, LOW, 188), Vector3(-104, LOW, 208), Vector3(-68, LOW, 252), Vector3(-38, LOW, 316), Vector3(-32, LOW, 384), Vector3(-42, LOW, 420),
		Vector3(-53, 6.5, 450), Vector3(-57, 5.5, 474), Vector3(-54, LOW, 506), Vector3(-34, LOW, 552), Vector3(8, LOW, 576), Vector3(48, LOW, 556), Vector3(53, LOW, 512), Vector3(38, 6.5, 474), Vector3(20, 5.5, 452), Vector3(4, LOW, 420),
		Vector3(-2, LOW, 340), Vector3(-4, LOW, 262), Vector3(-8, 1.0, 226), Vector3(-11, 14.0, 200), Vector3(-13, 26.0, 184)]
	_film_the_run()
	await whale.carry(Warden.path(line), 46.0, true, false)


func _film_the_run() -> void:
	await chase(whale, Vector3(17, 6, 22), Vector3(13, 6, 27), Vector3(0, 2, -6), Vector3(0, 3, -14), 8.5, 50.0)
	# past the street: the lights lie to the right
	await chase(whale, Vector3(17, 5, 10), Vector3(20, 8, 16), Vector3(-10, 3, -16), Vector3(-26, 5, -26), 7.5, 56.0)
	player.cam.ride_distance = 6.0
	await own_eyes(whale, 11.5, 1.5)
	await chase(whale, Vector3(-18, 3, -26), Vector3(-15, 4, -18), Vector3(0, 2, 6), Vector3(0, 3, 4), 6.5, 52.0)
	# north, the flame ahead
	await chase(whale, Vector3(8, 7, 32), Vector3(3, 5, 38), Vector3(0, 6, -24), Vector3(0, 16, -40), 12.0, 56.0)


## The sea with everything one has lit, from above.
func _round_everything(peng: Peng) -> void:
	var from := peng.global_position
	var line: Array[Vector3] = [from, from + Vector3(-14, 8, -44), Vector3(-120, 62, 66), Vector3(-250, 84, 96), Vector3(-392, 104, 10), Vector3(-398, 116, -170), Vector3(-262, 112, -372),
		Vector3(-60, 112, -470), Vector3(136, 128, -462), Vector3(306, 146, -330), Vector3(330, 142, -130), Vector3(236, 124, 10), Vector3(128, 112, 66)]
	_film_the_round(peng)
	await peng.carry(Warden.path(line, 0.4), 47.0, false, false)


## The hands are free for most of it.
func _film_the_round(peng: Peng) -> void:
	await own_eyes(peng, 12.0, 2.0)
	await chase(peng, Vector3(-30, 16, 30), Vector3(-38, 26, 44), Vector3(6, -6, -26), Vector3(20, -16, -40), 8.0, 58.0)
	await own_eyes(peng, 17.8, 1.8)
	await chase(peng, Vector3(-20, 9, 42), Vector3(-8, 11, 54), Vector3(14, 5, -30), Vector3(20, 6, -44), 12.0, 60.0)


## The morning that waits over the open mouth.
func _open_the_sky() -> void:
	var ball := SphereMesh.new()
	ball.radius = 181.0
	ball.height = 181.0
	ball.is_hemisphere = true
	var look := ShaderMaterial.new()
	look.shader = load("res://shaders/candlestar_story_morning.gdshader")
	var bowl := MeshInstance3D.new()
	bowl.mesh = ball
	bowl.material_override = look
	bowl.position.y = MOUTH - 14.0
	bowl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(bowl)
	create_tween().tween_method(func(k: float) -> void: look.set_shader_parameter("u_show", k), 0.0, 1.0, 26.0)


## Close round the flame, and up the inside of the lantern to its mouth, where it is morning.
func _out(peng: Peng) -> void:
	var from := peng.global_position
	var line: Array[Vector3] = [from]
	var ahead := -peng.global_basis.z
	line.append(from + ahead * 26.0)
	var a0 := atan2(line[1].x, line[1].z)
	# on round the way it is already turning
	var turns := 2.4 * signf(angle_difference(atan2(from.x, from.z), a0))
	for i in range(1, 33):
		var k := i / 32.0
		var a := a0 + turns * TAU * pow(k, 0.86)
		var r := lerpf(Vector2(line[1].x, line[1].z).length(), 72.0, smoothstep(0.0, 0.14, k)) * lerpf(1.0, 0.86, smoothstep(0.4, 1.0, k))
		var y := line[1].y + 40.0 * smoothstep(0.0, 0.34, k) + (MOUTH - line[1].y - 40.0) * pow(maxf(0.0, (k - 0.2) / 0.8), 1.25)
		line.append(Vector3(sin(a) * r, y, cos(a) * r))
	line.append(Vector3(line[-1].x * 0.6, MOUTH + 60.0, line[-1].z * 0.6))
	candle.let_go()
	sky.sweep(hour("morning"), 40.0)
	Sound.ambience({wind_high = 0.8, stars = 0.3}, 6.0)
	var curve := Warden.path(line)
	var puffs := Puffs.new()
	add_child(puffs)
	puffs.along(curve, 60, 130.0)
	puffs.come(16.0)
	_open_the_sky()
	await break_out(curve, null, [
		[Vector3(-14, 14, 46), Vector3(-26, 12, 36), Vector3(18, 4, -26), Vector3(24, 4, 12), 5.0, 60.0],
		# black against the flame, then the one who rides, and the whole sea
		[Vector3(-44, 14, 10), Vector3(-40, 6, -6), Vector3(12, 0, 8), Vector3(12, 2, 8), 7.0, 56.0],
		[Vector3(22, 14, 26), Vector3(26, 20, 22), Vector3(-4, -4, -6), Vector3(-4, -6, -4), 7.5, 58.0],
		[Vector3(26, 13, 24), Vector3(16, 26, 34), Vector3(0, -6, -4), Vector3(0, -16, -2), 10.0, 62.0],
		[Vector3(6, -18, 44), Vector3(2, -28, 40), Vector3(0, 14, -10), Vector3(0, 30, -8), 12.0, 62.0],
	], ["candlestar.up.1", "candlestar.up.2"] as Array[String], "isles")
