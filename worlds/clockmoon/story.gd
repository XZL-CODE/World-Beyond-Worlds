extends "res://worlds/clockmoon/world.gd"
## Who lives on Clockmoon Ridge, and what happens there: a night that has stood at five to twelve for as long as anyone remembers.
## Five chimes in the ice, works under the snow, a paper rabbit that has got away; each brings the hands of the moon a step on.

const Thaw := preload("res://worlds/clockmoon/thaw.gd")
const Chimes := preload("res://worlds/clockmoon/chimes.gd")
const Works := preload("res://worlds/clockmoon/works.gd")
const Runaway := preload("res://worlds/clockmoon/runaway.gd")
const Sledge := preload("res://worlds/clockmoon/sledge.gd")
const Houses := preload("res://worlds/clockmoon/houses.gd")
const Tortoise := preload("res://worlds/clockmoon/passer.gd")
const Children := preload("res://worlds/sandfall/passer.gd")
const Clock := preload("res://worlds/sandfall/clock.gd")

const PEOPLE := {
	geng = {robe = 0x4C4A52, under = 0xDCD3C0, vest = 0x6E4F36, trim = 0xB8965A, hair = 0xE8E4DC, hat = "bald", brows = "thick", beard = 0.22, age = 0.95, wrinkles = true, eyes = "narrow", girth = 0.86, size = 1.02, pouch = 0x4A3424, sash = 0x8A6A3C},
	xiaohan = Children.LOOKS.xiaohan,
	dahan = Children.LOOKS.dahan,
	lichun = Children.LOOKS.lichun,
	aqiao = {robe = 0x4B6058, under = 0xD8CDB6, hat = "fur", hat_col = 0x6B5644, pack = "bundle", pack_col = 0x7A6244, cut = "short", age = 0.35, brows = "soft", cheeks = 0xC98F7C, braid = true, sash = 0x9A7A48},
	macaque = {beast = "macaque", size = 0.55},
	fox = {beast = "fox", size = 0.68},
}
const LAMPS: Array[String] = ["terrace", "stair", "upper", "plum", "roofs", "lower", "shore", "tree", "springs", "works", "tower", "pass"]
const HANDS: Array[float] = [715.0, 716.6, 718.3, 720.0]    ## what the moon says after so many beacons
const GLASS := 800.0                 ## the ball this world lies in, round (0, 30, 0)
const HOMES: Array[String] = ["snow_house_a", "snow_house_a_2", "snow_house_a_3", "snow_house_b", "snow_house_b_2", "snow_house_b_3", "snow_house_c", "snow_house_c_2", "snow_house_c_3", "snow_house_c_4"]
const HOURGLASS := Clock.HOURGLASS
const BATH := Vector3(190.6, 0, 117.6)     ## where one sits in the hot water
const LETTER := Vector3(17, 0, -315)
const DESK := -90.0                  ## so high lies the top of the desk outside

var chimes: Chimes
var works: Works
var rabbit: Runaway
var sledge: Sledge
var door: Thaw                       ## the ice on the clock-maker's door
var runners: Thaw                    ## and on the sledge
var letter: Thaw
var cocoon: MoonMoth
var passer: Tortoise                 ## who bumps into the globe now and then

var _ices: Array[Thaw] = []
var _tower: Prop
var _house: Prop
var _drum: Thaw                      ## the ice over the brazier in the lake
var _roofs: Dictionary = {}          ## id -> snow house
var _lines: Array[Prop] = []         ## paper lanterns over the square
var _dog: Figure
var _bath: Node3D
var _filming := false
var _awake := false
var _up := false                      ## on the moth's back
var _step := -1                      ## of the gear slope one stood on last
var _low := false                    ## in the cutting through it, not on it
var _on_lake := false                 ## near enough to the middle to see the chimes
var _upward := 0.0                   ## seconds until the snow may fall upward again


func props() -> Array[String]:
	return super() + (["hourglass", "clock_terrace", "clock_house", "snow_house_a", "snow_house_b", "snow_house_c", "bell_tower", "chime", "chime_ice", "gear_big", "gear_mid", "gear_wall",
		"gear_axle", "works_drum", "works_top", "sledge", "dog", "dog_run", "dog_head", "dog_tail", "rabbit_lantern", "macaque", "macaque_head", "fox", "fox_head", "fox_tail", "fox_shop", "persimmon",
		"spring_bath", "letter_ice", "letter", "snowman", "stone_lantern_snow", "rope_line", "snow_shaker", "desk_giant", "desk_long", "scroll_giant",
		"tortoise_walking", "tortoise_walking_neck", "tortoise_walking_skull", "tortoise_walking_arm", "tortoise_walking_shin", "tortoise_walking_foot", "tortoise_walking_rod", "tortoise_tail",
		"paper_lantern_ink", "moth_moon", "moth_moon_cocoon"] as Array[String]) + HOMES.map(func(h: String) -> String: return h + "_own")


func cradle() -> Dictionary:
	return {world = "sandfall", prop = "hourglass", at = HOURGLASS, yaw = Clock.TURNED, size = 1.0, inside = Vector3(0, Clock.LAND, 0), radius = 0.40,
		aside = -1.0}                         # from there one sees the clock that stood in the sky of the desert


## Close enough to the hourglass to know it again for the world one has come from.
func arrival() -> Transform3D:
	var t := super()
	var to := (t.origin - HOURGLASS) * Vector3(1, 0, 1)
	# and so far round it that the lens backs away between two of its posts
	t.origin = Vector3(HOURGLASS.x, t.origin.y, HOURGLASS.z) + to.normalized().rotated(Vector3.UP, deg_to_rad(12.0)) * 4.2
	return t


func lay() -> void:
	await super()
	moon_time = HANDS[mini(Game.count("beacon"), 3)]
	_terrace()
	await breathe()
	_village()
	await breathe()
	_lake()
	await breathe()
	_gears()
	await breathe()
	_wilds()
	_outside()
	await breathe()
	_lights()
	_people()
	Game.noted.connect(_on_story)


func _ice_over(at: Vector3, yaw: float, model: String, size: float, step: String, solid := true) -> Thaw:
	var t := Thaw.new()
	t.position = at
	t.rotation.y = yaw
	add_child(t)
	t.freeze_in(model, size, Game.has("story", "clockmoon." + step), solid)
	t.melted.connect(_melted.bind(step))
	_heed(t)
	return t


## This ice feels the traveller's light from now on.
func _heed(t: Thaw) -> void:
	_ices.append(t)
	t.tapped.connect(_tapped)


func _done(step: String) -> bool:
	return Game.has("story", "clockmoon." + step)


func _note(step: String, light := 0) -> void:
	Game.note("story", "clockmoon." + step, Vector3.INF, light)


## ------------------------------------------------------------------ what stands where

func _terrace() -> void:
	put("clock_terrace", Vector3(32, 66, 374))
	_house = put("clock_house", place("clock_house"), Clock.FACING)
	var step := _house.at("door").origin if _house.has_mark("door") else at(58.2, 380.2)
	var out := Vector3(-sin(Clock.FACING), 0, -cos(Clock.FACING))
	door = _ice_over(Vector3(step.x, place("clock_house").y, step.z) + out * 0.5, Clock.FACING, "chime_ice", 1.12, "door")
	if rooms.has("clock_house"):
		(rooms.clock_house as Room).doors[0].spot.enabled = door.gone        # frozen shut until then
		Houses.furnish(rooms.clock_house)
	put("stone_lantern_snow", at(51, 373.5), 0.6)
	put("snowman", at(47, 384), -2.4, 0.8)
	keepsake("snow_shaker", "snow_shaker", at(66.5, 371.5), 0.8)


## Three streets one below the other. The ridges of the upper two are the road of the runaway light.
func _village() -> void:
	for h: Array in [["a", "snow_house_a", -41, 249, 0.0], ["b", "snow_house_b", -27.4, 249, PI * 0.5], ["c", "snow_house_c", -14.5, 249, 0.0],
			["e", "snow_house_b", 10, 201, PI * 0.5], ["f", "snow_house_a", 24, 201, 0.0], ["g", "snow_house_c", 37.5, 201, 0.0],
			["h", "snow_house_a", -39, 144.5, 0.1], ["i", "snow_house_c", 24, 148, -0.1], ["j", "snow_house_b", 35.6, 143.4, 0.2], ["k", "snow_house_c", 32, 250, 0.1]]:
		var p := at(h[2], h[3])
		p.y = [37.0, 24.0, 11.0][0 if h[3] > 230 else (1 if h[3] > 180 else 2)]
		_roofs[h[0]] = put(h[1], p, h[4])
	for h in HOMES:
		_furnish(h)
	for x: Array in [[-24, 184.6, 0.0], [-39.2, 195, PI * 0.5], [-9, 195, PI * 0.5]]:
		var l := put("rope_line", at(x[0], x[1], 4.4), x[2], 1.0, false)
		for e: float in [-6.0, 6.0]:
			var foot := l.transform * Vector3(e, 0, 0)
			var post := Works.slab(Vector3(0.16, 4.8, 0.16), Color(0.17, 0.12, 0.09), "wood")
			post.position = Vector3(foot.x, land.y_at(foot.x, foot.z) + 2.1, foot.z)
			add_child(post)
		_lines.append(l)
	_light_square(1.0 if _done("rabbit.3") else 0.0)
	put("snowman", at(-30.5, 188.5), 0.5)
	for q: Array in [[-14, 187, 0.0], [-36, 202, 1.0], [2, 188, 0.5], [46, 191, 0.2], [-52, 242, 0.4], [-4, 241, 0.0], [22, 242, 1.0], [-14, 136, 0.2], [34, 137, 0.6], [2, 152, 0.0]]:
		put("stone_lantern_snow", at(q[0], q[1]), q[2])
	put("woodpile", at(-52, 206), 1.4)
	put("bench", at(-33, 200.5), PI)
	var brazier := beacon("lantern", at(-24, 196), 0.0, _done("rabbit.3"))
	rabbit = Runaway.new()
	add_child(rabbit)
	rabbit.way = _rabbit_way()
	rabbit.rests = [[2, 4, 6], [3, 6, 9, 11, 12, 14], [2, 5, 7, 10]]
	rabbit.setup(_rabbit_times(), brazier.global_position + Vector3(2.4, 0, -3.2))
	rabbit.caught.connect(_on_caught)
	rabbit.home.connect(_on_home)
	rabbit.visible = not _done("rabbit.3")


## The rooms of a kind of house are alike. What only this household has lies among them, see tools/bake/clockmoon_homes.py.
func _furnish(home: String) -> void:
	if not rooms.has(home) or not PropData.exists(home + "_own"):
		return
	var p := Prop.make(home + "_own", false)
	for m in p.meshes:
		m.set_instance_shader_parameter("i_still", 1.0)
	(rooms[home] as Room).inner.add_child(p)


func _rabbit_times() -> int:
	for i in [3, 2, 1]:
		if _done("rabbit.%d" % i):
			return i
	return 0


func _light_square(k: float) -> void:
	for l in _lines:
		l.set_lit(k)


## A point of a roof: k from ridge_a (0) to ridge_b (1).
func _ridge(id_of: String, k: float) -> Vector3:
	var h: Prop = _roofs[id_of]
	if not h.has_mark("ridge_a"):
		return h.position
	return h.at("ridge_a").origin.lerp(h.at("ridge_b").origin, k) + Vector3.UP * 0.1


func _rabbit_way() -> Array[PackedVector3Array]:
	var foot: Vector3 = _roofs.a.at("up").origin if _roofs.a.has_mark("up") else at(-37.4, 257.4)
	var x := foot.x
	var first := PackedVector3Array([at(-21, 193), at(-15, 191), at(-13, 187.5), at(-24, 189), at(-33, 187), at(-40, 191), at(-43, 197)])
	var second := PackedVector3Array([at(-46, 201), at(-58, 208), at(-66, 224), at(-58, 238), at(-49, 247), at(-47.5, 256), at(x - 3.0, foot.z + 0.6), at(x, foot.z - 0.2), Vector3(x, 39.3, foot.z - 3.4),
		_ridge("a", 0.23), _ridge("a", 0.0), _ridge("b", 0.05), _ridge("b", 0.95), _ridge("c", 0.95), _ridge("c", 0.3)])
	var third := PackedVector3Array([_ridge("c", 0.0), _ridge("e", 0.05), _ridge("e", 0.5), _ridge("e", 0.95), _ridge("f", 0.95), _ridge("f", 0.1), _ridge("g", 0.9), _ridge("g", 0.1), at(44, 194), at(14, 190), at(-17, 192)])
	return [first, second, third]


func _lake() -> void:
	_tower = put("bell_tower", place("bell_tower"), -1.845)
	if rooms.has("bell_tower"):
		Houses.furnish(rooms.bell_tower)
	var rope := Spot.new("clockmoon.use.rope", 2.6, _pull_rope)
	var hangs := _tower.at("rope").origin if _tower.has_mark("rope") else place("bell_tower")
	rope.position = Vector3(hangs.x, place("bell_tower").y + 0.3, hangs.z)
	add_child(rope)
	chimes = Chimes.new()
	add_child(chimes)
	var at_ice: Array[Vector3] = []
	for i in 5:
		at_ice.append(place("chime_%d" % (i + 1)))
	var free := 0
	while free < 5 and _done("chime.%d" % (free + 1)):
		free += 1
	chimes.setup(at_ice, place("lake_mid"), free)
	for t in chimes.ice:
		_heed(t)
	chimes.rang.connect(_on_rang)
	chimes.solved.connect(_on_chimes)
	beacon("lake", place("lake_mid"), PI, chimes.done)
	_drum = Thaw.new()
	_drum.position = place("lake_mid")
	add_child(_drum)
	_drum.freeze_in("chime_ice", 1.75, chimes.done)
	keepsake("music_box", "music_box", at(-134, -84), 1.0)
	put("skiff_old", place("lake_mid") + Vector3(84, 0.0, 44), 0.7)
	put("fish_rack", at(20, 80), 0.6)


func _gears() -> void:
	works = Works.new()
	add_child(works)
	works.setup(self, [_done("works.1"), _done("works.2"), _done("works.3")] as Array[bool], _done("lever"))
	for t in works.ice:
		_heed(t)
	works.freed.connect(_on_freed)
	var top := place("gears_top")
	top.y = land.y_at(378.5, -129.3)
	works.lever = put("works_top", top)
	var fire := works.lever.at("beacon").origin if works.lever.has_mark("beacon") else top
	beacon("gears", fire, PI * 0.5, works.pulled).scale = Vector3.ONE * 0.8
	var l := Spot.new("clockmoon.use.lever", 2.6, _pull_lever)
	l.position = _lever_at()
	l.enabled = not works.pulled
	works.set_meta("spot", l)
	add_child(l)


func _lever_at() -> Vector3:
	return works.lever.at("lever").origin if works.lever.has_mark("lever") else works.lever.position


func _wilds() -> void:
	# the ridge: a post-carrier whose sledge has frozen fast
	sledge = Sledge.new()
	add_child(sledge)
	sledge.setup(self, _done("runners"))
	sledge.arrived.connect(_on_arrived)
	sledge.set_off.connect(_on_set_off)
	runners = _ice_over(sledge.top(), sledge._yaw, "chime_ice", 0.95, "runners")
	put("stone_lantern_snow", at(-380, 141), 0.3)
	put("signpost", at(-368, 156), 1.2)
	# the springs
	_bath = Node3D.new()
	_bath.position = Vector3(BATH.x, land.transforms("pool")[2].origin.y - 0.42, BATH.z)
	_bath.rotation.y = toward(_bath.position, MOON)
	add_child(_bath)
	if PropData.exists("spring_bath"):
		put("spring_bath", _bath.position + Vector3.UP * 0.42, _bath.rotation.y)
	var sit := Spot.new("clockmoon.use.sit", 3.2, _sit)
	sit.position = _bath.position + Vector3.UP * 0.5
	add_child(sit)
	_bath.set_meta("spot", sit)
	keepsake("teacup", "teacup", at(201.5, 124.5), 0.4)
	# the fox
	var f := place("fox")
	if PropData.exists("fox_shop"):
		put("fox_shop", at(f.x + 1.5, f.z - 3.5), 2.68 + PI * 0.0)
		if rooms.has("fox_shop"):
			Houses.furnish(rooms.fox_shop)
	else:
		put("shrine", at(f.x + 1.2, f.z - 3.2), PI - 0.4)
	put("stone_lantern_snow", at(f.x - 5.0, f.z + 1.0), 0.0)
	if not Game.has("item", "persimmon"):
		pickup("persimmon", "persimmon", "persimmon", at(f.x - 2.6, f.z - 1.2, 1.1), 0.0)
	# the icefall: a letter that has been waiting there
	letter = _ice_over(at(LETTER.x, LETTER.z), 0.5, "letter_ice", 1.5, "letter")
	if letter.gone:
		_lay_letter()
	keepsake("bottle", "bottle", at(33, -311), 0.4)
	cocoon = MoonMoth.new()
	cocoon.world = self
	add_child(cocoon)
	cocoon.hang(place("moth_tree"), land.places.moth_tree.yaw)


func _lay_letter() -> void:
	if not Game.has("item", "letter"):
		pickup("letter", "letter", "letter", at(LETTER.x, LETTER.z, 0.25), 0.5)


## The room this globe stands in, at its true size.
func _outside() -> void:
	beyond.stand("desk_giant", Vector3(0, DESK, -1500), 0.0, 3.0)
	var scroll := beyond.stand("scroll_giant", Vector3(1800, 1660, 360), PI * 0.5, 2.88) as MeshInstance3D
	scroll.set_instance_shader_parameter("i_lamp", 1.25)
	scroll.set_instance_shader_parameter("i_air", 0.8)      # a lamp lights it: it needs no clearer air
	passer = Tortoise.new(self, DESK, Vector3(1760, 640, 360))
	passer.may_bump = func() -> bool: return _upward <= 0.0 and not _filming and not _awake
	passer.bumped.connect(_snow_upward)
	beyond.add_child(passer)
	passer.desk(PropData.of("desk_long").levels[0], Vector3(806, DESK, 0))


func _lights() -> void:
	for i in 12:
		var p := place("lamp_%d" % (i + 1))
		lamp(LAMPS[i], p, [0.3, 0.0, 0.4, 0.8, -0.5, 0.0, 0.2, 0.9, 0.5, -0.9, -1.4, 0.8][i])
	hush.add("square", at(-24, 192), 18.0, 3, 2)
	hush.add("lake", Vector3(2, 0, 42), 19.0, 4, 2)
	hush.add("gears", at(168, -28), 19.0, 4, 2)
	hush.add("fall", at(32, -300), 17.0, 4, 2)
	hush.add("pass", at(-322, -232), 19.0, 5, 2)
	# for whoever climbs: two tors in the east and west, the shoulder over the icefall, the north wall, and the one nobody looks at
	peak("tor", at(391, 180, -0.1), 0.6, 1.2).with("snowman", 1.9, 0.6, -0.4, 0.8)
	peak("west", at(-418, 149, -0.1), 2.0, 1.4).with("bench", 1.7, 0.8, 0.7)
	peak("comb", at(-71.8, -382.3, -0.1), 1.0, 1.8).hang("wind_chime", 2.4)
	peak("wall", at(209.2, -471, -0.1), 0.0, 1.8).with("rabbit_lantern", 1.4, 0.8, 0.5)
	peak("last", at(-485, -53.6, -0.1), 0.0, 2.0).with("chair_small", 1.4, 0.8, 0.6)
	vista("terrace", at(26.5, 368.5, 0.1), Vector3(-60, 60, -400))
	vista("ridge", at(-366, 142), Vector3(0, 0, -40))
	vista("fall", at(26, -311), Vector3(20, 66, 366))
	vista("east", at(340, 190), Vector3(0, 0, -40))
	vista("works", at(379, -122), Vector3(0, 0, -20))
	vista("pass", at(-346, -252), Vector3(40, 60, 300))
	vista("springs", at(204, 134), MOON)
	# the way down, and round
	glimmers_on("first", 9, 0.05, 0.95)
	glimmers_on("village_b", 4, 0.1, 0.9)
	glimmers_on("landing", 6, 0.1, 0.95)
	glimmers_on("gears_foot", 7, 0.1, 0.9)
	glimmers_on("ridge", 9, 0.1, 0.95)
	glimmers_on("moth", 4, 0.2, 0.9)
	glimmers_on("waterfall", 5, 0.1, 0.9)
	glimmers_along("roofs_a", [_ridge("a", 0.2) + Vector3.UP, _ridge("a", 0.5) + Vector3.UP, _ridge("b", 0.5) + Vector3.UP, _ridge("c", 0.5) + Vector3.UP] as Array[Vector3], 6)
	glimmers_along("leap_roofs", [_ridge("c", 0.0) + Vector3.UP * 1.6, _ridge("c", 0.0).lerp(_ridge("e", 0.5), 0.5) + Vector3.UP * 2.4, _ridge("e", 0.5) + Vector3.UP * 1.4] as Array[Vector3], 7)
	glimmers_round("ring_brazier", place("lake_mid"), 6.0, 5)
	glimmers_along("steam", [works.foot(3) + Vector3.UP * 8.0, works.foot(3) + Vector3.UP * 26.0, works.foot(3) + Vector3.UP * 42.0, works.landing(4) + Vector3.UP * 5.0] as Array[Vector3], 8)
	glimmers_along("terrace_leap", [Vector3(27, 66, 352), Vector3(24, 58, 320), Vector3(16, 46, 280)] as Array[Vector3], 6)


## ------------------------------------------------------------------ people

func _people() -> void:
	var step := door.position
	var geng := folk("geng", PEOPLE.geng, at(step.x - 5.2, step.z - 3.4), toward(step - Vector3(5.2, 0, 3.4), at(31, 366)))
	geng.on_talk = _talk_geng
	geng.does = "work"
	var x := folk("xiaohan", PEOPLE.xiaohan, at(-28.6, 190.4), 0.6)
	x.on_talk = _talk_child.bind("xiaohan")
	var d := folk("dahan", PEOPLE.dahan, at(-31.6, 191.0), -0.6)
	d.on_talk = _talk_child.bind("dahan")
	var l := folk("lichun", PEOPLE.lichun, at(-41.5, 199.0), -1.0)
	l.on_talk = _talk_child.bind("lichun")
	var m := folk("macaque", PEOPLE.macaque, Vector3(BATH.x - 1.9, _bath.position.y + 0.42, BATH.z - 0.7), _bath.rotation.y)
	m.on_talk = _talk_macaque
	var q := folk("aqiao", PEOPLE.aqiao, at(-377, 151.5), 2.2)
	q.on_talk = _talk_aqiao
	var f := folk("fox", PEOPLE.fox, place("fox"), 2.68)
	f.on_talk = _talk_fox
	_dog = Figure.make({beast = "dog", size = 0.8}) if PropData.exists("dog") else null
	if _dog:
		_dog.position = at(-379.5, 147.5)
		_dog.rotation.y = -1.1
		add_child(_dog)
	if _done("rabbit.3"):
		_children_play()
	_marks()


## Once the light is home they go round the square again, Lichun last.
func _children_play() -> void:
	var a := [at(-31, 190), at(-18, 189.5), at(-16, 199), at(-29, 201)]
	for i in 3:
		var f: Folk = people[["xiaohan", "dahan", "lichun"][i]]
		var r := []
		for k in 4:
			r.append({at = a[(k - i + 4) % 4] + Vector3(0.7 * i, 0, 0.5 * i), wait = 4.0 + i, speed = 2.6 - 0.5 * i})
		f.routine = r


func _marks() -> void:
	people.geng.wants = Game.count("lamp") > 0 and not Game.has("folk", "geng")
	people.xiaohan.wants = Game.has("hush", "square") and not _done("rabbit.go")
	for who: String in ["xiaohan", "dahan", "lichun"]:
		if _done("rabbit.3"):
			people[who].wants = not Game.has("folk", who)
	people.macaque.wants = not Game.has("folk", "macaque")
	people.aqiao.wants = not Game.has("folk", "aqiao") and (not _done("runners") or Game.bag.has("letter") or not _done("aqiao.free"))
	people.fox.wants = not _done("fox") or (_owed() > 0 and _paid())


## Somebody who was here in an earlier round knows the lantern, but not from where. Once for each of them.
func _again(f: Folk) -> void:
	if Game.cycle > 1 and not _done("again." + f.id):
		_note("again." + f.id)
		await f.say("clockmoon.%s.again." % f.id)


func _talk_geng() -> void:
	var f: Folk = people.geng
	await _again(f)
	if not Game.can("melt"):
		await f.say("clockmoon.geng.hello.")
		f.figure.play("point")
		await gift("melt")
		await f.say("clockmoon.geng.door.")
		_note("geng")
	elif not _done("door") and not _done("geng"):
		# a later round: the light is warm already
		await Ui.talk(f, ["clockmoon.geng.hello.1", "clockmoon.geng.hello.2"] as Array[String])
		f.figure.play("point")
		await f.say("clockmoon.geng.door.")
		_note("geng")
	elif not _done("door"):
		await f.say("clockmoon.geng.wait.")
	elif not Game.has("folk", "geng"):
		await f.say("clockmoon.geng.thanks.")
		f.thank()
	elif may_leave():
		await f.say("clockmoon.geng.dawn.")
	elif Game.count("beacon") > 0 and not _done("geng.moved"):
		_note("geng.moved")
		await f.say("clockmoon.geng.moved.")
	else:
		await f.chat()
	_marks()


func _talk_child(who: String) -> void:
	var f: Folk = people[who]
	await _again(f)
	if not Game.has("hush", "square"):
		await f.say("clockmoon.%s.still." % who)
	elif not _done("rabbit.go"):
		if who == "xiaohan":
			await _let_go()
		else:
			await f.say("clockmoon.%s.before." % who)
	elif not _done("rabbit.3"):
		await f.say("clockmoon.%s.chase." % who)
	elif not Game.has("folk", who):
		f.figure.play("cheer")
		await f.say("clockmoon.%s.thanks." % who)
		f.thank()
	elif may_leave():
		await f.say("clockmoon.%s.dawn." % who)
	else:
		await f.chat()
	_marks()


## They tell how it happened, and it happens again.
func _let_go() -> void:
	var x: Folk = people.xiaohan
	await x.say("clockmoon.xiaohan.hello.")
	await people.dahan.say("clockmoon.dahan.hello.")
	await people.lichun.say("clockmoon.lichun.hello.")
	_note("rabbit.go")
	people.dahan.figure.play("point")
	rabbit.start()


func _on_caught(times: int) -> void:
	_note("rabbit.%d" % times, 15)
	Ui.toast("clockmoon.toast.rabbit.%d" % times)
	if times == 3:
		await _pause(1.0)
		if is_inside_tree():
			rabbit.go_home(beacons.lantern.global_position + Vector3.UP * 1.3)


## The light sits in the brazier, and one line of paper lanterns after the other wakes.
func _on_home() -> void:
	var b: Beacon = beacons.lantern
	var c := b.global_position
	var from := view(c + Vector3(-9, 3.0, -12), c + Vector3(0, 2.0, 2))
	var to := view(c + Vector3(-15, 10.0, -20), c + Vector3(6, 5.0, 10))
	_picture([[from, to, 5.0, 50.0]])
	await _pause(0.8)
	for l in _lines:
		if not is_inside_tree():
			return
		Sound.play("lamp_kindle", l.global_position)
		Sound.note("n_bell", _lines.find(l) * 2, l.global_position, -4.0)
		var t := create_tween()
		t.tween_method(l.set_lit, 0.0, 1.0, 1.2)
		await _pause(0.6)
	b.open()
	_children_play()
	for who: String in ["xiaohan", "dahan", "lichun"]:
		people[who].figure.play("cheer")
	_marks()


func _talk_macaque() -> void:
	var f: Folk = people.macaque
	await _again(f)
	if Game.has("folk", "macaque"):
		await f.chat()
	elif Game.bag.has("persimmon"):
		f.figure.play("cheer")
		Sound.play("monkey", f.global_position)
		await f.say("clockmoon.macaque.thanks.")
		Game.give("persimmon")               # only now: whoever closes the game in the middle still has it
		f.thank()
	else:
		await f.say("clockmoon.macaque.wait." if _done("macaque") else "clockmoon.macaque.hello.")
		_note("macaque")
	_marks()


func _talk_aqiao() -> void:
	var f: Folk = people.aqiao
	await _again(f)
	if Game.bag.has("letter"):
		await f.say("clockmoon.aqiao.thanks.")
		Game.give("letter")
		f.thank()
	elif not _done("runners"):
		await f.say("clockmoon.aqiao.stuck_wait." if _done("aqiao") else "clockmoon.aqiao.hello.")
		_note("aqiao")
	elif not _done("aqiao.free"):
		_note("aqiao")
		_note("aqiao.free")
		await f.say("clockmoon.aqiao.free.")
	elif not Game.has("folk", "aqiao"):
		await f.say("clockmoon.aqiao.wait.")
	else:
		await f.chat()
	_marks()


## Ten glimmers for something true. What has been promised stands in the book as "clockmoon.owe.<how many one had then>".
func _owed() -> int:
	for k: String in Game.book("story"):
		if k.begins_with("clockmoon.owe."):
			return int(k.get_slice(".", 2)) + 10
	return 0


func _paid() -> bool:
	return (Game.count("glimmer") >= _owed() or glimmers.left(Vector3.ZERO, 2000.0) == 0) and not Game.has("folk", "fox")


func _talk_fox() -> void:
	var f: Folk = people.fox
	await _again(f)
	Sound.play("fox", f.global_position, -6.0)
	if not _done("fox"):
		_note("fox")
		await f.say("clockmoon.fox.hello.")
		await _trade(f)
	elif _owed() > 0 and _paid():
		await f.say("clockmoon.fox.thanks.")
		f.thank()
	elif _owed() == 0:
		await f.say("clockmoon.fox.offer.")
		await _trade(f)
	elif not Game.has("folk", "fox"):
		await f.say("clockmoon.fox.wait.")
		Ui.toast("clockmoon.toast.owe", {n = maxi(0, _owed() - Game.count("glimmer"))})
	else:
		await f.chat()
	_marks()


func _trade(f: Folk) -> void:
	if await Ui.choose(["clockmoon.fox.yes", "clockmoon.fox.no"] as Array[String]) == 0:
		_note("owe.%d" % Game.count("glimmer"))
		await f.say("clockmoon.fox.truth.")
	else:
		await f.say("clockmoon.fox.refused.")


## ------------------------------------------------------------------ light on ice

func _on_pulse(at_: Vector3, reach: float, _power: int) -> void:
	if not Game.can("melt"):
		return
	for t in _ices:
		t.touch(at_, reach)


## A tap is not enough: say so once.
func _tapped() -> void:
	if not _done("tapped"):
		_note("tapped")
		Ui.toast("clockmoon.toast.longer")


func _melted(step: String) -> void:
	_note(step, 10)
	match step:
		"door":
			await _pause(0.9)
			if not is_inside_tree():
				return
			if rooms.has("clock_house"):
				var home: Room = rooms.clock_house
				home.doors[0].spot.enabled = true
				if not home.doors[0].open:
					home._turn(home.doors[0], true)      # it gives by itself
			else:
				Sound.play("door", door.global_position)
			people.geng.figure.play("cheer")
		"runners":
			await _pause(0.6)
			if is_inside_tree():
				sledge.loose()
				Sound.play("lever", sledge.top())
		"letter":
			await _pause(0.9)
			if is_inside_tree():
				_lay_letter()
	_marks()


## ------------------------------------------------------------------ the lake

func _pull_rope() -> void:
	player.hold(true)                    # at once: nobody pulls twice
	player.figure.play("pick")
	Sound.play("lever", _tower.global_position)
	await _pause(0.5)
	Sound.note("n_bell", 0, _tower.global_position + Vector3.UP * 8.0, 3.0)
	_note("rope")
	var eye := _tower.global_position + Vector3.UP * 11.5 + (place("lake_mid") - _tower.global_position).normalized() * 6.0
	var a := view(eye, Vector3(0, 6, -40))
	_filming = true
	player.cam.shot(a, a.translated(Vector3.UP * 2.0), 6.4, 52.0)
	await _pause(0.9)
	await chimes.play_all(0.95)
	await _pause(0.9)
	_filming = false
	if is_inside_tree():
		player.cam.release(1.0)
		player.hold(false)


func _on_rang(right: bool) -> void:
	if right:
		_note("chime.%d" % chimes.free, 10)
	else:
		_note("chime_early")
		Ui.toast("clockmoon.toast.early" if chimes.early != 2 else "clockmoon.toast.marked")


## All five sound together, and the ice over the brazier in the middle lets go.
func _on_chimes() -> void:
	var c := place("lake_mid")
	_picture([[view(c + Vector3(-24, 5, 40), c + Vector3(4, 9, -10)), view(c + Vector3(-9, 2.4, 15), c + Vector3(1, 3.0, 0)), 6.0, 50.0]])
	await chimes.play_all(0.5)
	if not is_inside_tree():
		return
	await _pause(0.5)
	_drum.melt()
	Sound.play("ring_all", c)
	await _pause(0.9)
	if is_inside_tree():
		beacons.lake.open()


## ------------------------------------------------------------------ the works

func _on_freed(group: int) -> void:
	if not lamps.works.lit:
		lamps.works.kindle()                # the first turn of the wheels strikes a spark in it
	_note("works.%d" % (group + 1), 20)
	Ui.toast("clockmoon.toast.works.%d" % (group + 1))


func _pull_lever() -> void:
	if not works.all_going():
		player.figure.play("pick")
		Sound.play("lever", _lever_at(), -4.0, 0.7)
		await _pause(0.4)
		Ui.toast("clockmoon.toast.lever")
		return
	(works.get_meta("spot") as Spot).enabled = false
	player.figure.play("pick")
	await _pause(0.35)
	Sound.play("lever", _lever_at())
	works.pulled = true
	_note("lever", 20)
	works.started.emit()
	var top := works.lever.position
	_picture([[view(top + Vector3(15, 14, 20), top + Vector3(-40, -10, 22)), view(top + Vector3(3, 22, 26), top + Vector3(-62, -34, 34)), 6.0, 54.0]])
	Sound.play("ring_all", top)
	await _pause(4.2)
	if is_inside_tree():
		beacons.gears.open()


## Pictures one after the other, once nobody else holds the hands; then the traveller again.
func _picture(shots: Array) -> void:
	_filming = true
	await until(func() -> bool: return not is_inside_tree() or not player.held)
	if not is_inside_tree():
		return
	player.hold(true)
	Ui.quiet(true)
	for s: Array in shots:
		await player.cam.shot(s[0], s[1], s[2], s[3])
		if not is_inside_tree():
			return
	Ui.quiet(false)
	player.hold(false)
	_filming = false
	await player.cam.release(1.6)


## ------------------------------------------------------------------ the sledge, and the hot water

func _on_set_off() -> void:
	if _dog:
		_dog.visible = false
	if not _done("sledge"):
		Ui.toast("clockmoon.toast.sledge")


func _on_arrived(rings_taken: int) -> void:
	if _dog:
		_dog.visible = true
	_note("sledge", 30)
	Ui.toast("clockmoon.toast.rings", {n = rings_taken, most = Sledge.GATES})


## Into the water beside the macaque, until one has had enough.
func _sit() -> void:
	player.hold(true)
	Fx.burst("splash", _bath.position + Vector3.UP * 0.4)
	Sound.play("splash", _bath.position, -6.0)
	player.cam.ride_distance = 6.4
	player.ride(_bath)
	player.figure.perch = 0.0
	player.figure.state = "sit"
	player.hold(false)
	player.cam.yaw = _bath.rotation.y - 0.25
	player.cam.pitch = 0.16
	player.cam.settle()
	Game.heal(99)
	if not _done("bath"):
		_note("bath", 30)
		Ui.poem(["clockmoon.bath.1", "clockmoon.bath.2"] as Array[String], 4.0)
	await _pause(1.5)
	Ui.hint("clockmoon.use.out")
	await until(func() -> bool: return Keys.hit("jump") or Keys.hit("use") or Keys.move().length() > 0.6)
	if not is_inside_tree():
		return
	Ui.hint("")
	player.ride(null)
	player.cam.ride_distance = 10.0
	player.warp(at(BATH.x + 1.2, BATH.z + 3.6, 0.2), _bath.rotation.y)
	await _pause(0.5)


## ------------------------------------------------------------------ what happens

func begin(_first: bool) -> void:
	player.pulsed.connect(_on_pulse)
	Sound.ambience({snowfall = 0.5, wind = 0.25, clockwork = 0.12})
	_teach()
	if _done("rabbit.go") and not _done("rabbit.3"):
		rabbit.start()
	elif _done("rabbit.3") and not Game.has("beacon", "lantern"):
		rabbit.visible = false
	if Game.lamp == "works" and not Game.has("beacon", "gears"):
		_back_on_the_slope()
	stir()


## Whoever left in the middle of the works is let in again on the step they had reached.
func _back_on_the_slope() -> void:
	var step := 6 if _done("lever") else 3 if _done("works.3") else 1 if _done("works.2") else 0
	if step == 6:
		player.warp(works.landing(5) + Vector3.UP * 0.4, PI * -0.5)
	elif step > 0:
		player.warp(works.step_at(step) + Vector3.UP * 0.4, PI * -0.5)


func _teach() -> void:
	await until(func() -> bool: return not is_inside_tree() or (Game.can("melt") and not player.held))
	if is_inside_tree():
		await lesson("melt", "pulse", func() -> bool: return _done("door") or Game.count("beacon") > 0)


func goals() -> Array[Dictionary]:
	var out: Array[Dictionary] = [
		{text = "clockmoon.goal.lamp", at = lamps.terrace.global_position + Vector3.UP, done = func() -> bool: return Game.count("lamp") > 0},
		{text = "clockmoon.goal.geng", at = people.geng.global_position, done = func() -> bool: return Game.can("melt")},
		{text = "clockmoon.goal.door", at = door.global_position + Vector3.UP, done = func() -> bool: return _done("door")},
		{text = "clockmoon.goal.geng2", at = people.geng.global_position, done = func() -> bool: return Game.has("folk", "geng")},
	]
	var b := _beacon_goal()
	if not b.is_empty():
		b.merge({done = func() -> bool: return false, have = Game.count.bind("beacon"), most = 3})
		out.append(b)
	elif not Game.finished() and not _up:
		var waits := cocoon.lying
		out.append({text = "clockmoon.goal.moth" if waits else "clockmoon.goal.tree", at = cocoon.seat.global_position if waits else place("moth_tree") + Vector3(-7, 1, -7), done = func() -> bool: return false})
	return out


func request(who: String) -> Dictionary:
	match who:
		"geng":
			if Game.can("melt"):
				return back_to(who) if _done("door") else {text = "clockmoon.goal.door", at = door.global_position + Vector3.UP}
		"xiaohan", "dahan", "lichun":
			if _done("rabbit.3"):
				return back_to(who)
			var was := chosen
			chosen = "lantern"
			var g := _beacon_goal()
			chosen = was
			return g
		"macaque":
			if Game.bag.has("persimmon"):
				return back_to(who)
			if _done("macaque"):
				return {text = "clockmoon.goal.macaque.persimmon", at = thing("persimmon")}
		"aqiao":
			if Game.bag.has("letter"):
				return back_to(who)
			if _done("aqiao") and not _done("runners"):
				return {text = "clockmoon.goal.aqiao.sledge", at = sledge.top() + Vector3.UP}
			if _done("aqiao.free"):
				return {text = "clockmoon.goal.aqiao.letter", at = at(LETTER.x, LETTER.z, 0.6)}
		"fox":
			if _owed() > 0:
				if _paid():
					return back_to(who)
				return {text = "clockmoon.goal.fox.lights", at = glimmers.nearest(player.global_position), have = func() -> int: return 10 - clampi(_owed() - Game.count("glimmer"), 0, 10), most = 10}
	return {}


func _beacon_goal() -> Dictionary:
	var best := nearest_beacon()
	if best == "":
		return {}
	if beacons[best].ready_to_kindle and (best != "gears" or _works_step() >= 6):
		return {text = "clockmoon.goal.%s.kindle" % best, at = beacons[best].global_position}
	match best:
		"lantern":
			if not Game.has("hush", "square"):
				return {text = "clockmoon.goal.lantern.hush" if near(at(-24, 194), 45.0) else "clockmoon.goal.lantern.way", at = shade_in("square")}
			if not _done("rabbit.go"):
				return {text = "clockmoon.goal.lantern.talk", at = people.xiaohan.global_position}
			if _done("rabbit.3"):
				return {text = "clockmoon.goal.lantern.kindle", at = beacons.lantern.global_position}
			return {text = "clockmoon.goal.lantern.catch.%s" % ("down" if rabbit.tired else str(mini(rabbit.times + 1, 3))), at = func() -> Vector3: return rabbit.global_position + Vector3.UP * 0.4, to = _after_rabbit()}
		"lake":
			if chimes.free == 0 and not _done("chime_early") and not _done("rope"):
				_on_lake = near(place("lake_mid"), 130.0 if _on_lake else 105.0)
				var first: Vector3 = chimes.ice[_nearest_chime()].global_position + Vector3.UP
				return {text = "clockmoon.goal.lake.first" if _on_lake else "clockmoon.goal.lake.way", at = first}
			if not _done("rope") and chimes.early < 2:      # by then the mark shows the chime itself
				return {text = "clockmoon.goal.lake.rope", at = _tower.global_position + Vector3.UP * 1.0}
			return {text = "clockmoon.goal.lake.order", at = place("lake_mid") + Vector3.UP * 3.0 if chimes.early < 2 else chimes.ice[chimes.next()].global_position + Vector3.UP, to = chimes.ice[chimes.next()].global_position}
		"gears":
			return _works_goal()
	return {}


## The way to the rabbit: while it sits on a roof and the traveller stands below, to the snow that leads up, or to the street under it.
func _after_rabbit() -> Vector3:
	var r := rabbit.global_position
	var street := land.y_at(r.x, r.z)
	var p := player.global_position
	if rabbit.times == 2 and r.y - street >= 3.0 and p.z > 240.0 and p.y < 41.0 and p.y > r.y - 5.0:
		return at(r.x, 236.0)              # from behind the houses to the edge of their terrace: from there one sees it, and glides over
	if r.y - street < 3.0 or p.y > r.y - 5.0:
		return r
	return _roofs.a.at("up").origin if rabbit.times < 2 else Vector3(r.x, street, r.z - 5.0)


func _nearest_chime() -> int:
	var best := 0
	for i in 5:
		if player.global_position.distance_to(chimes.ice[i].global_position) < player.global_position.distance_to(chimes.ice[best].global_position):
			best = i
	return best


## The step of the gear slope one stands on, or leapt from.
func _works_step() -> int:
	if player.is_on_floor():
		_step = works.step_of(player.global_position)
		_low = _step in [1, 2, 3, 4, 5] and player.global_position.y < works.step_at(_step).y - 1.5
	return _step


## On the slope the next thing is always the next ice or the next machine.
func _works_goal() -> Dictionary:
	var step := _works_step()
	var g := works.next_ice()
	if step < 0 and g == 0:
		return {text = "clockmoon.goal.gears.way", at = works.ice[0].global_position + Vector3.UP}
	if g >= 0 and Works.LOCK_STEP[g] < step:      # climbed past it over the rock: down again, whatever leads up from here
		return {text = "clockmoon.goal.gears.ice", at = works.ice[g].global_position + Vector3.UP}
	if is_instance_valid(works.out):
		return {text = "clockmoon.goal.gears.out", at = (works.out.global_position if player.global_position.y < works.back_at().y + 1.5 else works.back_at()) + Vector3.UP}
	if step > 0 and player.global_position.y > works.step_at(mini(step, 5)).y + 3.0:
		_low = false                          # risen out of it
	if _low and step == 3 and works.by_steam(player.global_position):
		return {text = "clockmoon.goal.gears.ride.4", at = works.steam_foot() + Vector3.UP}
	if _low:
		return {text = "clockmoon.goal.gears.back.%d" % (2 if step == 3 else 1), at = works.way_back(step, player.global_position) + Vector3.UP * 0.5}
	if g >= 0 and Works.LOCK_STEP[g] <= maxi(step, 0):
		return {text = "clockmoon.goal.gears.ice", at = works.ice[g].global_position + Vector3.UP}
	if step >= 6:
		return {text = "clockmoon.goal.gears.kindle", at = beacons.gears.global_position} if works.pulled else {text = "clockmoon.goal.gears.lever", at = _lever_at()}
	step = maxi(step, 0)
	var up := player.global_position.y > works.step_at(step).y + 3.0 and not (works.helped(step) and player.is_on_floor()) and not works.on_land(player)      # on its way: the mark goes ahead
	return {text = "clockmoon.goal.gears.ride.%d" % (4 if works.helped(step) else step + 1), at = works.foot(step) + Vector3.UP * 0.5 if not up else works.landing(step) + Vector3.UP * 1.5}


func tick(delta: float) -> void:
	super(delta)
	if player == null:
		return
	_upward -= delta


## The tortoise outside has bumped into the globe: for a while the snow falls upward.
func _snow_upward() -> void:
	_upward = 230.0
	player.cam.shake(0.22, 1.6)
	Sound.play("stone_turn", Vector3.INF, -8.0, 0.35)
	if not _done("upward"):
		_note("upward")
		Ui.toast("clockmoon.toast.upward")
	life._what.snow_up = 1.0
	life._what.snow = 0.0                 # and none falls down meanwhile, whatever the hour
	await _pause(16.0)
	if is_inside_tree():
		life._what.snow = 1.0
	if is_inside_tree() and not _awake:
		life._what.snow_up = 0.06


func _on_story(kind: String, what: String) -> void:
	if people.is_empty():
		return
	_marks()
	if kind == "beacon" and beacons.has(what):
		_moon_moves()


## The hands go on by a clear step, and everybody stops and looks up.
func _moon_moves() -> void:
	var n := mini(Game.count("beacon"), 3)
	await _pause(3.2)
	await until(func() -> bool: return not is_inside_tree() or (not _filming and not player.held and not Ui.speech.busy()))
	if not is_inside_tree():
		return
	_look_up(9.0 if n < 3 else 40.0)
	turn_hands(HANDS[n], 5.0)
	for k in 5:
		get_tree().create_timer(1.0 * k, false).timeout.connect(Sound.play.bind("lever", Vector3.INF, -10.0, 0.55))
	var eye := player.global_position + Vector3.UP * 9.0
	var to_moon := _moon.position.normalized()
	var a := Transform3D(Basis(), eye).looking_at(eye + to_moon * 100.0)
	await _picture([[a, a, 0.05, 30.0], [a, a, 6.0, 16.0]])
	if n < 3 and is_inside_tree():
		Ui.toast("clockmoon.toast.moon.%d" % n)


func _look_up(seconds: float) -> void:
	for f: Folk in people.values():
		if f.figure is Beast or f.talking:
			continue
		f.set_physics_process(false)
		f.figure.speed = 0.0
		f.figure.gaze = f.global_position + (MOON - f.global_position).normalized() * 60.0
		create_tween().tween_property(f, "rotation:y", f.rotation.y + angle_difference(f.rotation.y, toward(f.global_position, MOON)), 1.2).set_trans(Tween.TRANS_SINE)
	await _pause(seconds)
	if is_inside_tree():
		for f: Folk in people.values():
			f.set_physics_process(true)


## ------------------------------------------------------------------ the moon moth

## Twelve strikes. In the red plum the cocoon has begun to glow; it opens when somebody stands before it.
func warden() -> void:
	if _awake:
		return
	_awake = true
	var again := _done("strikes")
	if not again and not Game.has("story", "warden"):
		await _pause(10.5)
		await until(func() -> bool: return not is_inside_tree() or (not player.held and player.is_on_floor() and not Ui.speech.busy()))
		if not is_inside_tree():
			return
		await _twelve()
		_note("strikes")
	great = cocoon
	Sound.music("warden", 4.0)
	if Game.has("story", "warden"):
		cocoon.lie_ready()
	else:
		await until(func() -> bool: return not is_inside_tree() or (near(place("moth_tree"), 26.0) and not player.held))
		if not is_inside_tree():
			return
		await _hatch()
		Game.note("story", "warden", Vector3.INF, 0)
	await cocoon.wait_for_rider()
	if is_inside_tree():
		await _ascent()


## The bell of the tower, twelve times, over the village, the lake and the tree.
func _twelve() -> void:
	var tree := place("moth_tree")
	var shots := [
		[view(_tower.global_position + Vector3(14, 7, 9), _tower.global_position + Vector3(0, 8.4, 0)), view(_tower.global_position + Vector3(20, 11, 4), _tower.global_position + Vector3(0, 9.0, 0)), 5.0, 40.0],
		[view(at(-2, 226, 14), at(-24, 190, 2)), view(at(4, 220, 10), at(-30, 180, 6)), 5.0, 48.0],
		[view(tree + Vector3(-9, 3.4, -10), tree + Vector3(0, 6.0, -2)), view(tree + Vector3(-5.6, 4.2, -7.6), cocoon.cocoon.global_position + Vector3.DOWN * 1.5), 7.0, 42.0]]
	_strike()
	cocoon.wake(1.0, 12.0)
	Sound.music("", 2.0)
	_picture(shots)
	await Ui.poem(["clockmoon.moth.1", "clockmoon.moth.2"] as Array[String], 6.0)
	await until(func() -> bool: return not is_inside_tree() or not _filming)


func _strike() -> void:
	for k in 12:
		Sound.note("n_bell", 0, Vector3.INF, 2.0)
		Sound.note("n_drum", 0, Vector3.INF, -8.0)
		Fx.ring(_tower.global_position, 20.0 + 4.0 * k, Color(1.0, 0.8, 0.48), 1.6)
		await _pause(1.35)
		if not is_inside_tree():
			return


func _hatch() -> void:
	var tree := place("moth_tree")
	var yaw: float = land.places.moth_tree.yaw
	var out := Vector3(-sin(yaw), 0, -cos(yaw))
	var side := Vector3(-out.z, 0, out.x)
	var hang := cocoon.cocoon.global_position + Vector3.DOWN * 1.8
	var berth := tree + out * 13.0
	player.hold(true)
	Ui.quiet(true)
	_filming = true
	player.figure.gaze = hang
	if player.global_position.distance_to(berth) < 12.0:
		player.warp(at((tree + out * 20.0 + side * 13.0).x, (tree + out * 20.0 + side * 13.0).z, 0.1), toward(tree + out * 20.0 + side * 13.0, tree))
	cocoon.come(tree, yaw)
	await player.cam.shot(view(hang + out * 7.0 + side * 2.6 + Vector3.DOWN * 0.6, hang), view(hang + out * 5.4 + side * 1.4, hang + Vector3.UP * 0.3), 6.6, 40.0)
	await player.cam.shot(view(hang + out * 8.0 - side * 3.0 + Vector3.DOWN * 0.8, hang + out * 0.8), view(hang + out * 12.0 - side * 4.4 + Vector3.DOWN * 0.4, hang + out * 1.0), 4.1, 46.0)
	player.cam.shot(view(berth + out * 15.0 - side * 13.0 + Vector3.UP * 3.6, hang.lerp(berth, 0.4) + Vector3.UP * 1.0), view(berth + out * 13.0 - side * 17.0 + Vector3.UP * 4.6, berth + Vector3.UP * 1.0), 5.2, 56.0)
	await until(func() -> bool: return not is_inside_tree() or cocoon.lying)
	await _pause(1.2)
	if not is_inside_tree():
		return
	Ui.quiet(false)
	player.hold(false)
	player.figure.gaze = Vector3.INF
	_filming = false
	await player.cam.release(2.0)


## Low over the village, over the lake with its own light beneath, past the works, and up to the face of the moon.
func _ascent() -> void:
	_up = true
	Ui.goal("")
	Ui.quiet(true)
	player.held = true
	_filming = true
	Sound.music("warden", 1.0)
	life._what.snow_up = 1.0
	var from := cocoon.global_position
	var out := -cocoon.global_basis.z
	var tour: Array[Vector3] = [from, from + out * 16.0 + Vector3.UP * 7.0, Vector3(64, 26, 96), Vector3(18, 34, 142), Vector3(-26, 46, 176), Vector3(-72, 58, 158), Vector3(-92, 40, 92),
		Vector3(-66, 17, 30), Vector3(-14, 7.5, -26), Vector3(44, 9, -66), Vector3(118, 42, -92), Vector3(206, 84, -58), Vector3(292, 128, -78), Vector3(340, 158, -150)]
	cocoon.carry(Warden.path(tour), 38.0, true, false)
	passer.come_near(1.0, 420.0)                                  # he sees them off
	passer.looks = 30.0
	await chase(cocoon, Vector3(11, 5, 16), Vector3(9, 5, 20), Vector3(0, 1, -3), Vector3(0, 0, -8), 8.0, 50.0)
	await chase(cocoon, Vector3(-9, 9, 21), Vector3(-12, 13, 22), Vector3(2, -3, -10), Vector3(6, -10, -14), 9.0, 58.0)
	await chase(cocoon, Vector3(9, 3.2, 20), Vector3(12, 2.4, 19), Vector3(0, 0, -6), Vector3(-2, 0.5, -8), 9.0, 54.0)
	await chase(cocoon, Vector3(-15, 6, 17), Vector3(-15, 5, 21), Vector3(4, 0, -12), Vector3(5, 7, -24), 12.0, 58.0)
	if not is_inside_tree():
		return
	# up: once round the bowl, then straight at the clock, across its face, and out above it
	var gate := (MOON - Vector3(0, 30, 0)).normalized() * (GLASS - 8.0) + Vector3(0, 30, 0)
	var up: Array[Vector3] = [tour[-1], Vector3(326, 196, -250), Vector3(238, 236, -330), Vector3(120, 262, -330), Vector3(16, 290, -330), Vector3(-60, 322, -400), Vector3(-104, 356, -500), Vector3(-128, 388, -590), gate]
	var pane := Pane.new(GLASS, gate - Vector3(0, 30, 0))
	pane.position = Vector3(0, 30, 0)
	add_child(pane)
	var curve := Warden.path(up)
	var puffs := Puffs.new()
	add_child(puffs)
	puffs.along(curve, 46, 190.0, 26.0, 60.0)
	puffs.come(8.0)
	_near_moon = true
	Sound.ambience({wind = 0.5, wind_high = 0.5, clockwork = 0.6}, 6.0)
	await break_out(curve, pane, [
		[Vector3(13, 9, 19), Vector3(9, 14, 22), Vector3(0, -3, -6), Vector3(-8, -14, -4), 10.0, 60.0],
		[Vector3(-14, 6, 18), Vector3(-10, 3, 24), Vector3(2, 0, -8), Vector3(0, 3, -16), 10.0, 56.0],
		[Vector3(5, 0, 30), Vector3(2, -3, 36), Vector3(0, 5, -20), Vector3(0, 7, -24), 11.5, 56.0],
		[Vector3(3, -4, 30), Vector3(0, -5, 26), Vector3(0, 8, -20), Vector3(0, 10, -24), 9.6, 62.0],
	], ["clockmoon.up.1", "clockmoon.up.2"] as Array[String], "inkcloud")


var _near_moon := false              ## on the last flight the clock is as large as it really is


func _follow(eye: Vector3) -> void:
	super(eye)
	if _near_moon:
		var far := MOON.distance_to(eye)
		var wide := maxf(2.0 * atan(110.0 / far), deg_to_rad(MOON_WIDTH))
		_face(_moon, (MOON - eye).normalized().slerp(_moon.position.normalized(), smoothstep(500.0, 800.0, far)), wide / 0.32)
