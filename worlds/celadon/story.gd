extends "res://worlds/celadon/world.gd"
## Celadon Valley, the people and what happens there: a ferry without passengers, a mill without water, five bells without a listener,
## and a crane who comes back for them.

const Ferry := preload("res://worlds/celadon/ferry.gd")
const Mill := preload("res://worlds/celadon/mill.gd")
const Homes := preload("res://worlds/celadon/homes.gd")
const Bells := preload("res://worlds/celadon/bells.gd")
const Cloud := preload("res://worlds/celadon/cloud.gd")

## How everybody looks. World 6 shows them again.
const PEOPLE := {
	weiniang = Sculler.LOOK,
	chabo = {robe = 0x77786A, under = 0xE0D8C2, hat = "straw", hair = 0xC9C5BB, beard = 0.5, age = 0.8, wrinkles = true, apron = 0x3E587A, cut = "short", legs = 0x4B4A40, girth = 1.06, brows = "thick", eyes = "smile", pack = "basket"},
	aniu = {robe = 0xB8A47A, under = 0xE6DEC8, hair = 0x1E1B1A, hat = "topknot", size = 0.72, age = 0.0, eyes = "wide", cheeks = 0xDB9C80, cut = "short", legs = 0x5B6A62, sash = 0x4E6A78, brows = "soft"},
	yisheng = {robe = 0x8E8C86, under = 0xD6D2C6, trim = 0x5E5C58, hat = "bald", age = 0.5, cut = "long", sash = 0x4A4744, brows = "thick", eyes = "droop", size = 1.05},
	su = {robe = 0x5C7A84, under = 0xE4DFD0, hair = 0xBDB8B0, hat = "bun", age = 0.9, apron = 0xD9D3C4, hold = "brush", eyes = "narrow", wrinkles = true, size = 0.92, brows = "worried"},
}
const DAFU := {beast = "buffalo", size = 1.5}
const THINGS: Array[String] = ["float_post", "glass_float", "landing", "ferry", "ferry_oar", "pier_small", "lake_step", "bamboo_house_a", "bamboo_house_b", "mill", "mill_wheel", "sluice", "sluice_gate",
	"sluice_wheel", "flume", "temple", "bronze_bell", "moon_gate", "tea_pavilion", "mender_house", "buffalo", "buffalo_up", "buffalo_head", "buffalo_tail", "lotus", "glaze_shard", "cloud_pad",
	"cloud_terrace", "scarecrow", "fish_trap", "stone_lamp", "beacon", "bell", "lantern_post", "bench", "basket", "signpost", "sampan", "crane", "teacup", "shell", "bottle", "music_box",
	"mill_gear", "mill_stone", "dye_cloth"]

const LOTUS_AT: Array[Vector2] = [Vector2(-299, -190), Vector2(-291.5, -200.5), Vector2(-301, -203)]
const SHARDS := {falls = Vector2(-106, -309), pine = Vector2(151, -33), tea = Vector2(361, 290), ridge = Vector2(-184, -352), rim = Vector2(-519, -168)}
const HILLS: Array[Vector3] = [Vector3(-188, 0, 258), Vector3(-118, 0, 194), Vector3(-35, 0, -202), Vector3(125, 0, -232), Vector3(44, 0, -112), Vector3(178, 0, 200), Vector3(148, 0, -8)]
const BERTH := Vector3(-7.5, 0, -22)  ## where the crane kneels, on the open grass above the north shore

var ferry: Ferry
var mill: Mill
var bells: Bells
var cloud: Cloud
var quay: Prop                        ## the landing where one arrives
var near_landing: Prop                ## Weiniang's, and the one across the lake
var far_landing: Prop
var stage_at := Vector3(53.4, 0, 318) ## what is left of her landing further out
var temple: Prop
var pavilion: Prop
var workshop: Prop
var dafu: Figure
var crane: Warden
var _lotus: Array[Node3D] = []        ## the flowers one can pick, and those that only look on
var _awake := false
var _riding := false
var _look := 0.0
var _aim := ""                       ## the beacon one is on the way to


func props() -> Array[String]:
	return super() + THINGS


## On the planks, a few steps from the float.
func arrival() -> Transform3D:
	var a := Vector3(5.6, 1.14, 353.6)
	return Transform3D(Basis(Vector3.UP, -0.3), a)


func cradle() -> Dictionary:
	var hook := quay_post().at("hook").origin
	return {world = "isles", prop = "glass_float", at = hook - Vector3.UP * 0.99, yaw = 0.4, size = 0.75, inside = Vector3.ZERO, radius = 0.68, ball = 0.735, reach = 2.6}


## ------------------------------------------------------------------ what stands where

func lay() -> void:
	await super()
	_landings()
	await breathe()
	_village()
	await breathe()
	_mill()
	await breathe()
	_temple()
	await breathe()
	_pinnacle()
	await breathe()
	_lights()
	await breathe()
	_people()
	_find()


var _post: Prop


func quay_post() -> Prop:
	return _post


func _landings() -> void:
	quay = put("landing", Vector3(6, 0, 362), 0.0)
	way.bridge(Vector3(6, 1.12, 363), Vector3(5.7, 1.12, 351), 1.0)
	_post = put("float_post", quay.at("post").origin * Vector3(1, 0, 1), 0.7)
	put("bench", at(11.5, 372.5), 2.6)
	put("signpost", at(19.5, 374.5), -1.2)
	near_landing = put("landing", Vector3(89, 0, 318), PI * 0.5)
	way.bridge(Vector3(91, 1.12, 318), Vector3(78, 1.12, 318), 1.0)
	for x: float in [69.6, 61.4]:
		put("lake_step", Vector3(x, 0.8, 318.0), x)
	put("pier_small", stage_at + Vector3.UP * 0.3, -PI * 0.5)
	put("fish_trap", at(93.5, 322.5), 0.5)
	put("basket", at(94.5, 323.6))
	put("sampan", Vector3(84.5, 0, 321.5), 1.4)
	far_landing = put("landing", Vector3(22, 0, 13), PI)
	way.bridge(Vector3(22, 1.12, 11), Vector3(22, 1.12, 24), 1.0)
	put("fish_trap", at(17.0, 6.5), 1.9)
	put("signpost", at(27.0, 3.0), 0.4)


func _village() -> void:
	var middle := place("village")
	for h: Array in [["bamboo_house_a", "house_a"], ["bamboo_house_b", "house_b"], ["bamboo_house_a", "house_c"]]:
		put(h[0], place(h[1]), toward(place(h[1]), middle + Vector3(6, 0, 0)))
	put("moon_gate", at(-222.5, 100), 0.1)
	put("lantern_post", at(-219, 128), 0.6)
	put("bench", at(-229, 121), 2.2)
	put("basket", at(-216.5, 151))
	put("fish_trap", at(-199, 140), 0.8)
	workshop = put("mender_house", place("mender"), land.places.mender.yaw)
	pavilion = put("tea_pavilion", place("tea"), land.places.tea.yaw)
	put("basket", at(271, 224.5))
	var homes := Homes.new()
	add_child(homes)
	homes.setup(self)


func _mill() -> void:
	mill = Mill.new()
	add_child(mill)
	mill.setup(self, sluices())
	mill.opened.connect(_on_sluice)
	mill.dry.connect(_on_dry)
	beacon("mill", mill.house.at("beacon").origin, mill.house.rotation.y, mill.open >= 4)
	put("scarecrow", at(-318, -204), 1.1)
	put("scarecrow", at(-262, -196), -0.6)


## How many sluices have been opened.
func sluices() -> int:
	var n := 0
	while n < 4 and Game.has("story", "celadon.sluice.%d" % (n + 1)):
		n += 1
	return n


func _temple() -> void:
	temple = put("temple", place("temple"), land.places.temple.yaw)
	way.bridge(temple.at("gate").origin, temple.global_transform * Vector3(0, 1.0, -6.0), 0.0)      # its stairs
	way.bridge(temple.global_transform * Vector3(0, 1.0, -6.0), temple.global_transform * Vector3(0, 1.0, 0.4), 0.0)
	bells = Bells.new()
	add_child(bells)
	var given := 0
	while given < 3 and Game.has("story", "celadon.phrase.%d" % (given + 1)):
		given += 1
	bells.setup(temple, given >= 3, mini(given, 2))
	bells.answered.connect(_on_phrase)
	bells.solved.connect(_on_bells)
	bells.shining.connect(Ui.toast.bind("celadon.toast.shines"))
	beacon("temple", temple.at("beacon").origin, temple.rotation.y, given >= 3)
	put("moon_gate", at(262, -119), 0.45)


func _pinnacle() -> void:
	cloud = Cloud.new()
	add_child(cloud)
	cloud.setup(self)
	cloud.shoulder.connect(_on_shoulder)
	cloud.top.connect(_on_summit)
	cloud.helped.connect(_on_help)
	var terrace := put("cloud_terrace", place("cloud_top"), land.places.cloud_top.yaw)
	beacon("cloud", terrace.at("beacon").origin, terrace.rotation.y, Game.has("story", "celadon.cloud.3"))


func _lights() -> void:
	lamp("landing", at(17, 370.5), 1.4)
	lamp("cloud", at(87.5, -33), 0.6)
	lamp("north", at(28.5, -2.0), 0.9)
	for l: Array in [["tea", 3], ["lake", 4], ["bamboo", 5], ["temple", 6], ["pine", 7], ["mill", 9], ["village", 10], ["ridge", 11], ["shore", 12]]:
		var p: Dictionary = land.places["lamp_%d" % l[1]]
		lamp(l[0], p.p, p.yaw)

	# warm air at the foot of the crane's pine, for whoever wants to stand under it
	updraft(at(131, -29), 3.4, 48.0, 12.0)

	hush.add("cloud", at(63, -47), 17.0, 3)
	hush.add("fields", place("terrace_3"), 25.0, 4, 1)
	hush.add("temple", at(268, -128), 18.0, 4, 1)
	hush.add("tea", at(300, 197), 20.0, 4)
	hush.add("falls", at(-103, -290), 17.0, 4, 1)

	# for whoever climbs: the islet before the shore, the green hump in the west, the lake's tooth, a pillar in the south, the tallest in the east
	peak("islet", at(-36, 269, -0.1), 0.6).with("teacup", 1.0, 0.6, 0.4)
	peak("hump", at(-330, 92, -0.1), 2.0, 1.2).with("bench", 1.6, 0.8, 0.7)
	peak("tooth", Vector3(55.5, 32.1, 70.5), 1.0, 1.2).hang("wind_chime", 2.4)
	peak("pillar", at(222, 437.8, -0.1), 0.0, 2.0).with("pot_tall", 1.1, 0.6)
	peak("east", at(448, -48, -0.1), 0.0, 2.3).with("songbird", 0.9, 0.8, 1.2)
	vista("tea", place("vista_a"), Vector3(40, 4, 60))
	vista("fields", place("vista_b"), Vector3(-100, 10, -180))
	vista("falls", place("vista_c"), Vector3(-60, 10, 0))
	vista("cloud", at(45.5, -98.0), Vector3(6, 0, 370))
	vista("crane", place("crane_pine") + Vector3(-3, 0, 2.5), Vector3(-20, 4, 100))
	vista("lake", at(-13, 1.5), Vector3(-10, 6, 200))

	keepsake("shell", "shell", at(-26, -11), 0.4)
	keepsake("bottle", "bottle", workshop.at("shelf").origin, workshop.rotation.y + PI)
	keepsake("music_box", "music_box", temple.at("loft").origin, temple.rotation.y)
	if Game.has("folk", "chabo"):
		_teacup()
	_glimmers()


func _teacup() -> void:
	var k := keepsake("teacup", "teacup", pavilion.at("table").origin, pavilion.rotation.y)
	k.scale = Vector3.ONE * 0.6


func _glimmers() -> void:
	# along the shore to the ferrywoman
	glimmers_along("quay", [Vector3(6.0, 2.1, 357), Vector3(7.5, 2.4, 364), at(13, 370, 1.2)] as Array[Vector3], 3)
	glimmers_on("tea", 7, 0.08, 0.34)
	# over the stones: leap upon leap
	glimmers_along("stones", [Vector3(77.5, 2.3, 318), Vector3(73.3, 4.4, 318), Vector3(69.6, 2.6, 318), Vector3(65.5, 4.5, 318), Vector3(61.4, 2.6, 318), Vector3(57.4, 4.4, 318), Vector3(53, 2.3, 318)] as Array[Vector3], 7)
	glimmers_along("north_shore", [at(26, -4, 1.2), at(46, -17, 1.2), at(66, -28, 1.2)] as Array[Vector3], 4)
	# up the pinnacle: one over every gap
	for i in Cloud.STEPS.size():
		if Cloud.STEPS[i][3] == Cloud.STAND:
			glimmers.add("cloud_%d" % i, cloud.at[i] + Vector3.UP * 1.5)
	glimmers_along("cloud_mist", [cloud.at[5] + Vector3.UP * 14, cloud.at[5] + Vector3.UP * 42, cloud.at[6] + Vector3(4, 5, 5)] as Array[Vector3], 4)
	# and off it
	var brink := place("cloud_top")
	glimmers_along("leap_mill", [brink + Vector3(-14, 3, -8), Vector3(-20, 128, -132), Vector3(-90, 88, -156), Vector3(-150, 44, -172)] as Array[Vector3], 7)
	glimmers_along("leap_temple", [brink + Vector3(14, 3, -3), Vector3(120, 120, -124), Vector3(200, 82, -142), Vector3(256, 46, -152)] as Array[Vector3], 7)
	glimmers_along("leap_lake", [brink + Vector3(0, 3, 14), Vector3(40, 116, -30), Vector3(26, 76, 60)] as Array[Vector3], 5)
	# the other ways
	glimmers_along("pine_mist", [at(131, -29, 8.0), at(131, -29, 38.0), at(141, -29, 5.0)] as Array[Vector3], 4)
	glimmers_on("terraces", 7, 0.25, 0.95)
	glimmers_on("bamboo", 6, 0.62, 0.95)
	glimmers_on("falls", 4, 0.3, 0.95)
	glimmers_on("crane", 4, 0.3, 0.95)
	glimmers_round("ring_gate", at(-222.5, 100), 3.2, 4)


## ------------------------------------------------------------------ people

func _people() -> void:
	var here := near_landing.at("end").origin + Vector3(1.2, 0, 0)
	var wei := folk("weiniang", PEOPLE.weiniang, here, toward(here, at(104, 322)))
	wei.on_talk = _talk_weiniang
	wei.spot.reach = 3.3
	var chabo := folk("chabo", PEOPLE.chabo, _tea_place(), toward(_tea_place(), at(252, 224)))
	chabo.on_talk = _talk_chabo
	chabo.does = "work"
	var stand := mill.stands[2].global_transform
	var boy := stand * Vector3(3.6, 0, 2.6)
	boy = at(boy.x, boy.z)
	var aniu := folk("aniu", PEOPLE.aniu, boy, toward(boy, place("terrace_3")))
	aniu.on_talk = _talk_aniu
	var monk := temple.at("seat").origin
	var yisheng := folk("yisheng", PEOPLE.yisheng, monk - Vector3.UP * 0.23, temple.rotation.y)
	yisheng.on_talk = _talk_yisheng
	yisheng.does = "sit"
	yisheng.figure.perch = 0.23
	var su := folk("su", PEOPLE.su, workshop.at("bench").origin, workshop.rotation.y)
	su.on_talk = _talk_su
	su.does = "work"
	su.spot.reach = 3.2

	dafu = Figure.make(DAFU)
	var lies := stand * Vector3(0.2, 0, 1.6)
	dafu.position = at(lies.x, lies.z)
	dafu.rotation.y = mill.stands[2].rotation.y + PI * 0.5
	add_child(dafu)
	if Game.has("folk", "aniu"):
		dafu.position = _aside()
		dafu.become("buffalo_up")
	else:
		mill.blocked = 2

	ferry = Ferry.new()
	add_child(ferry)
	var south := Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(50.6, 0, 314.7))
	var north := Transform3D(Basis(), far_landing.at("boat").origin * Vector3(1, 0, 1))
	ferry.setup(self, wei, [south, north] as Array[Transform3D], [stage_at + Vector3(-3.0, 1.15, 0), far_landing.at("end").origin + Vector3(0, 0, -1.6)] as Array[Vector3],
		[south.origin, Vector3(34, 0, 306), Vector3(8, 0, 276), Vector3(-8, 0, 232), Vector3(2, 0, 190), Vector3(4, 0, 150), Vector3(8, 0, 110), Vector3(16, 0, 72), Vector3(20.5, 0, 45), north.origin] as Array[Vector3])
	ferry.landed.connect(_on_landed)
	if not Game.can("leap2"):
		ferry.wait_at(Transform3D(Basis(Vector3.UP, PI * 0.5), near_landing.at("boat").origin * Vector3(1, 0, 1)))
	_days()
	_marks()


## What they do once their worry is gone.
func _days() -> void:
	if Game.has("folk", "chabo"):
		people.chabo.routine = [{at = _tea_place(), wait = 22.0, yaw = toward(_tea_place(), pavilion.global_position)}, {at = at(296, 204), wait = 12.0, does = "work", yaw = 2.4},
			{at = at(303, 212), wait = 9.0, does = "work", yaw = -0.7}]
	if Game.has("folk", "aniu"):
		var a := at(LOTUS_AT[1].x + 9.0, LOTUS_AT[1].y + 3.0)
		var b := _aside() + (mill.stands[2].global_position - _aside()).normalized() * -2.6
		people.aniu.routine = [{at = at(b.x, b.z), wait = 16.0, yaw = toward(b, dafu.global_position), speed = 2.6}, {at = a, wait = 9.0, does = "kneel", yaw = toward(a, place("terrace_3")), speed = 3.4}]


## Below his field while it is silent, by the pavilion afterwards.
func _tea_place() -> Vector3:
	return at(287, 217.5) if Game.has("folk", "chabo") else at(268, 222)


func _aside() -> Vector3:
	var p := mill.stands[2].global_transform * Vector3(-5.2, 0, 3.2)
	return at(p.x, p.z)


## Lotus in the third terrace as soon as it has water and colour; the shards of the sky, until they are carried away.
func _find() -> void:
	for k: String in SHARDS:
		if not Game.has("item", "shard_" + k):
			var s := pickup("shard_" + k, "shard", "glaze_shard", at(SHARDS[k].x, SHARDS[k].y, 0.06), SHARDS[k].x)
			s.scale = Vector3.ONE * 1.5
			s.picked.connect(_on_shard)
	if _may_flower():
		_flower(true)


func _may_flower() -> bool:
	return mill.open >= 2 and Game.has("hush", "fields") and _lotus.is_empty()


func _flower(at_once: bool) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	for q in LOTUS_AT:
		for i in 3:
			var p := Prop.make("celadon_lotus_%d" % (i % 2), false)
			p.position = at(q.x + rng.randf_range(-2.4, 2.4), q.y + rng.randf_range(-2.4, 2.4), 0.02)
			p.rotation.y = rng.randf() * TAU
			_lotus.append(p)
			add_child(p)
	for i in 3:
		if not Game.has("folk", "aniu") and not Game.has("item", "lotus_%d" % i):
			var f := pickup("lotus_%d" % i, "lotus", "lotus", at(LOTUS_AT[i].x, LOTUS_AT[i].y, 0.22), i * 1.3)
			f.scale = Vector3.ONE * 1.5
			_lotus.append(f)
	if at_once:
		return
	for f in _lotus:
		var full := f.scale
		f.scale = Vector3.ONE * 0.01
		create_tween().tween_property(f, "scale", full, rng.randf_range(1.6, 3.2)).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## Who needs something now.
func _marks() -> void:
	people.weiniang.wants = Game.count("lamp") > 0 and not Game.can("leap2")
	people.chabo.wants = not Game.has("folk", "chabo")
	people.aniu.wants = mill.open >= 2 and not Game.has("folk", "aniu") and Game.has("hush", "fields")
	people.yisheng.wants = not Game.has("folk", "yisheng") and Game.has("hush", "temple") and (bells.done or not Game.has("story", "celadon.yisheng"))
	people.su.wants = not Game.has("folk", "su") and (not Game.has("story", "celadon.su") or shards() == 5)


func shards() -> int:
	var n := 0
	for k: String in SHARDS:
		n += int(Game.has("item", "shard_" + k))
	return n


func done(step: String) -> bool:
	return Game.has("story", "celadon." + step)


func note(step: String, light := 0) -> void:
	Game.note("story", "celadon." + step, Vector3.INF, light)


## In a later round everybody has a feeling about that lantern, once.
func _again(f: Folk) -> void:
	if Game.cycle > 1 and not done("again." + f.id):
		note("again." + f.id)
		await f.say("celadon.%s.again." % f.id)


func _talk_weiniang() -> void:
	var f: Folk = people.weiniang
	if Game.count("lamp") == 0:
		await f.say("celadon.weiniang.dark.")
	elif not Game.can("leap2"):
		await _again(f)
		await f.say("celadon.weiniang.hello.")
		f.figure.play("point")
		await gift("leap2")
		await f.say("celadon.weiniang.gift.")
		await f.say("celadon.weiniang.after.")
		note("wei")
		_bring_round()
	elif crane and crane.visible:
		await f.say("celadon.weiniang.crane.")
	else:
		await _again(f)
		await f.chat()
		# whoever has not been over the lake yet only has to speak to her
		if ferry.ready_to_go and not done("crossed") and await Ui.choose(["ui.use.board", "celadon.weiniang.stay"] as Array[String]) == 0:
			ferry.board()
	_marks()


func _bring_round() -> void:
	var from := ferry.global_position
	await ferry.bring_round([Vector3(from.x, 0, from.z), Vector3(71, 0, 310.5), Vector3(60, 0, 311.5), Vector3(50.6, 0, 314.7)] as Array[Vector3])


func _talk_chabo() -> void:
	var f: Folk = people.chabo
	await _again(f)
	if Game.has("folk", "chabo"):
		await f.chat()
	elif Game.has("hush", "tea"):
		await f.say("celadon.chabo.thanks.")
		f.thank()
		_teacup()
		_days()
	else:
		await f.say("celadon.chabo.wait." if done("chabo") else "celadon.chabo.hello.")
		note("chabo")
	_marks()


func _talk_aniu() -> void:
	var f: Folk = people.aniu
	await _again(f)
	if Game.has("folk", "aniu"):
		await f.chat()
	elif Game.bag.get("lotus", 0) >= 3:
		_dafu_rises()
		f.figure.play("cheer")
		await f.say("celadon.aniu.thanks.")
		Game.give("lotus", 3)                # only now: whoever closes the game in the middle still has them
		f.thank()
		_days()
	else:
		if not done("aniu"):
			await f.say("celadon.aniu.hello.")
			note("aniu")
			if not _lotus.is_empty():
				await f.say("celadon.aniu.water.")
				note("aniu.water")
		elif not _lotus.is_empty() and not done("aniu.water"):
			await f.say("celadon.aniu.water.")
			note("aniu.water")
		else:
			await f.say("celadon.aniu.wait.")
	_marks()


## He eats, thinks, gets up, looks at whoever brought the flowers, and goes three steps aside.
func _dafu_rises() -> void:
	mill.blocked = -1
	Fx.burst("petals", dafu.global_position + Vector3.UP * 0.8, {amount = 0.4})
	Sound.play("buffalo", dafu.global_position)
	dafu.gaze = player.figure.point("head")
	await dafu.become("buffalo_up")
	await _pause(1.6)
	if not is_inside_tree():
		return
	dafu.play("nod")
	var to := _aside()
	var from := dafu.position
	dafu.gaze = Vector3.INF
	dafu.speed = 0.9
	var t := create_tween()
	t.tween_property(dafu, "rotation:y", dafu.rotation.y + angle_difference(dafu.rotation.y, toward(from, to)), 1.2).set_trans(Tween.TRANS_SINE)
	t.parallel().tween_method(func(k: float) -> void:
		var p := from.lerp(to, k)
		dafu.position = at(p.x, p.z), 0.0, 1.0, 5.0)
	await t.finished
	dafu.speed = 0.0


func _talk_yisheng() -> void:
	var f: Folk = people.yisheng
	await _again(f)
	if Game.has("folk", "yisheng"):
		await f.chat()
	elif bells.done:
		await f.say("celadon.yisheng.thanks.")
		f.thank()
	elif not Game.has("hush", "temple"):
		await f.say("celadon.yisheng.hush.")
	else:
		await f.say("celadon.yisheng.wait." if done("yisheng") else "celadon.yisheng.hello.")
		note("yisheng")
	_marks()


func _talk_su() -> void:
	var f: Folk = people.su
	await _again(f)
	if Game.has("folk", "su"):
		await f.chat()
	elif Game.bag.get("shard", 0) >= 5:
		await f.say("celadon.su.all.")
		await _mend_the_sky()
		await f.say("celadon.su.thanks.")
		Game.give("shard", 5)
		f.thank()
	else:
		await f.say("celadon.su.wait." if done("su") else "celadon.su.hello.")
		note("su")
		if shards() > 0:
			Ui.toast("celadon.toast.shard", {n = shards()})
	_marks()


## The pieces go up, and a knuckle on the nearest hill makes the whole valley ring, hill after hill.
func _mend_the_sky() -> void:
	var f: Folk = people.su
	var eye := workshop.at("door").origin + Vector3(14, 3.2, 6)
	player.cam.shot(player.cam.global_transform, view(eye, Vector3(-188, 62, 258)), 2.6, 58.0)
	f.figure.play("point")
	for i in 5:
		Fx.burst("sparks", f.global_position + Vector3.UP * (1.8 + i * 0.4), {amount = 0.4, color = Color(0.55, 0.85, 0.78)})
		Sound.note("n_glass", i, f.global_position)
		await _pause(0.4)
	await _pause(0.6)
	for i in HILLS.size():
		var h := HILLS[i]
		Sound.note("n_bell", i - 2, Vector3.INF, -2.0 - i * 1.6)
		_shine(at(h.x, h.z))
		await _pause(0.42)
	wave(Vector3(HILLS[0].x, 0, HILLS[0].z), 6.0, 600.0)
	await _pause(1.8)


## A hill that rings: light stands up in it for a moment.
func _shine(where: Vector3) -> void:
	var light := Fx.column(Color(1.2, 2.1, 1.8), 14.0, 150.0)
	light.position = where
	light.set_instance_shader_parameter("i_on", 0.0)
	add_child(light)
	Fx.ring(where, 70.0, Color(0.62, 0.92, 0.84), 2.4)
	await Fx.fade(light, 1.0, 0.35).finished
	await Fx.fade(light, 0.0, 2.6).finished
	light.queue_free()


## ------------------------------------------------------------------ what happens

func begin(first: bool) -> void:
	Game.noted.connect(_on_story)
	player.pulsed.connect(bells.on_pulse)
	bells.awake = Game.has("hush", "temple")
	if Game.can("leap2") and near(ferry.shores_at[1], 330.0) and player.global_position.z < 170.0 and done("crossed"):
		ferry.lie_at(1)
	if done("crossed") and not Game.has("folk", "weiniang"):
		people.weiniang.thank()          # closed while she was still speaking on the far shore: across is across
	_teach()
	if first:
		await _pause(1.0)
	stir()


func _on_story(kind: String, what: String) -> void:
	_marks()
	if kind == "hush" and what == "temple":
		bells.awake = true
	elif kind == "hush" and what == "fields" and _may_flower():
		_flowers_open()
	elif kind == "hush" and what == "tea":
		Ui.toast("celadon.toast.tea")
		Fx.burst("petals", at(300, 200, 2.0), {radius = 6.0})


func _flowers_open() -> void:
	_flower(false)
	Ui.toast("celadon.toast.lotus")
	Sound.play("favour", place("terrace_3"))


## The third leap: at the stones, or below the first cushion for those who came round the lake on foot.
func _teach() -> void:
	await until(func() -> bool: return Game.can("leap2") and not player.held and (near(Vector3(78, 1, 318), 9.0) or near(cloud.at[0], 12.0)))
	await lesson("leap2", "jump", func() -> bool: return player._leaps > 1)


func _on_landed(which: int) -> void:
	if which == 1 and not done("crossed"):
		note("crossed", 20)
		var f: Folk = people.weiniang
		await _pause(0.4)
		await f.say("celadon.weiniang.there.")
		if not lamps.north.lit:
			lamps.north.kindle()
		f.thank()


func _on_sluice(n: int) -> void:
	note("sluice.%d" % n, 20)
	Ui.toast("celadon.toast.water" if n < 4 else "celadon.toast.wheel")
	if n == 4:
		beacons.mill.open()
	elif _may_flower():
		_flowers_open()
	_marks()


func _on_dry() -> void:
	Ui.toast("celadon.toast.dafu" if mill.open == 2 and mill.blocked == 2 else "celadon.toast.dry")
	if mill.open == 2 and mill.blocked == 2:
		Sound.play("buffalo", dafu.global_position, -8.0)
		dafu.play("nod")


func _on_phrase(n: int) -> void:
	note("phrase.%d" % n, 10)
	Ui.toast("celadon.toast.phrase", {n = n})


## The bells go on by themselves, and what they say runs down through the bamboo.
func _on_bells() -> void:
	player.hold(true)
	Ui.quiet(true)
	var mid := temple.global_position
	var ahead := -temple.global_basis.z.normalized()
	var side := ahead.cross(Vector3.UP)
	var a := view(mid + ahead * 12.5 - side * 1.5 + Vector3.UP * 2.6, mid + Vector3.UP * 4.0)
	var b := view(mid + ahead * 23.0 - side * 1.5 + Vector3.UP * 7.0, mid + Vector3.UP * 4.4)
	player.cam.shot(a, a, 0.0, 52.0)
	bells.ring_all(2)
	player.cam.shot(a, b, 5.4, 52.0)
	for i in 3:
		await _pause(1.0)
		Fx.ring(mid, 60.0 + i * 26.0, Color(1.0, 0.82, 0.5), 3.0)
		Fx.burst("leaves", mid + ahead * 10.0 + Vector3.UP * 5.0, {radius = 9.0, color = Color(0.36, 0.46, 0.22)})
	await _pause(1.2)
	beacons.temple.open()
	await _pause(1.4)
	await player.cam.release(1.4)
	Ui.quiet(false)
	player.hold(false)
	_marks()


func _on_shoulder(n: int) -> void:
	if not done("cloud.%d" % n):
		note("cloud.%d" % n, 15)
		Ui.toast("celadon.toast.west" if n == 1 else "celadon.toast.east")


func _on_help(how: String) -> void:
	if how == "mist":
		note("cloud.mist")
	Ui.toast("celadon.toast." + how)


## Up here the picture turns once over everything there is.
func _on_summit() -> void:
	if done("cloud.3"):
		return
	note("cloud.3", 30)
	player.hold(true)
	Ui.quiet(true)
	var mid := place("cloud_top")
	var from := view(mid + Vector3(18, 9, 15), mid + Vector3(-1, 1.0, 0))
	var to := view(mid + Vector3(7, 19, -17), Vector3(4, 70, 200))
	player.cam.shot(from, from, 0.0, 54.0)
	beacons.cloud.open()
	player.cam.shot(from, to, 5.6, 56.0)
	await _pause(5.8)
	await player.cam.release(1.5)
	Ui.quiet(false)
	player.hold(false)


func _on_shard(_which: String) -> void:
	Ui.toast("celadon.toast.shard", {n = shards()})
	_marks()


## ------------------------------------------------------------------ what comes next

func goals() -> Array[Dictionary]:
	var out: Array[Dictionary] = [
		{text = "celadon.goal.lamp", at = lamps.landing.global_position + Vector3.UP, done = func() -> bool: return Game.count("lamp") > 0},
		{text = "celadon.goal.wei", at = people.weiniang.global_position, done = func() -> bool: return Game.can("leap2")},
		{text = "celadon.goal.leap", at = stage_at + Vector3(-2.0, 1.2, 0), done = _is_over},
		{text = "celadon.goal.ferry", at = ferry.step_in.global_position, done = _is_away},
	]
	var b := _beacon_goal()
	if not b.is_empty():
		b.merge({done = _never, have = Game.count.bind("beacon"), most = 3})
		out.append(b)
	elif not Game.finished() and not _riding:
		var waits: bool = crane != null and crane.get("lying")
		out.append({text = "celadon.goal.crane" if waits else "celadon.goal.shore", at = _wing() if waits else BERTH, done = _never})
	return out


func request(who: String) -> Dictionary:
	match who:
		"weiniang":
			if Game.can("leap2"):
				return {text = "celadon.goal.ferry", at = ferry.step_in.global_position}
		"chabo":
			if Game.has("hush", "tea"):
				return back_to(who)
			if done("chabo"):
				return {text = "celadon.goal.chabo.hush", at = shade_in("tea")}
		"aniu":
			return _mill_goal() if mill.open < 4 else {}
		"yisheng":
			if bells.done:
				return back_to(who)
			if not Game.has("hush", "temple"):
				return {text = "celadon.goal.temple.hush" if near(at(268, -128), 70.0) else "celadon.goal.temple.way", at = shade_in("temple")}
			if done("yisheng"):
				return {text = "celadon.goal.temple.play", at = temple.global_position + Vector3.UP * 1.2}
		"su":
			if shards() == 5:
				return back_to(who)
			if done("su"):
				return {text = "celadon.goal.su.shards", at = nearest(SHARDS.keys().map(func(k: String) -> Vector3: return thing("shard_" + k))), have = shards, most = 5}
	return {}


func _never() -> bool:
	return false


## Over the stones, or gone another way.
func _is_over() -> bool:
	return done("over") or _is_away() or ferry.riding


func _is_away() -> bool:
	return done("crossed") or not near(Vector3(80, 0, 330), 150.0) and not ferry.riding


func _wing() -> Vector3:
	var s: Variant = crane.get("_spot")
	return s.global_position if s is Spot and is_instance_valid(s) else crane.seat.global_position


## What there is to do now for the nearest beacon that does not burn yet.
func _beacon_goal() -> Dictionary:
	match _chosen():
		"cloud":
			return _cloud_goal()
		"mill":
			return _mill_goal()
		"temple":
			if bells.done:
				return {text = "celadon.goal.temple.kindle", at = beacons.temple.global_position}
			if not Game.has("hush", "temple"):
				return {text = "celadon.goal.temple.hush" if near(at(268, -128), 70.0) else "celadon.goal.temple.way", at = shade_in("temple")}
			return {text = "celadon.goal.temple.play", at = temple.global_position + Vector3.UP * 1.2}
	return {}


## The nearest beacon, but the way does not turn round because of a few steps.
func _chosen() -> String:
	var near_one := nearest_beacon()
	if near_one == "" or _aim == "" or near_one == chosen or beacons[_aim].lit or not near(beacons[_aim].global_position, 1.7 * player.global_position.distance_to(beacons[near_one].global_position)):
		_aim = near_one
	return _aim


func _cloud_goal() -> Dictionary:
	var p := player.global_position
	if ferry.riding or p.z > 130.0 and p.x < 170.0 and p.x > -120.0:
		if ferry.side == 1 and not ferry.riding:
			return {text = "celadon.goal.cloud.call", at = ferry.calls[0].global_position + Vector3.UP}
		return {text = "celadon.goal.cloud.ferry", at = ferry.step_in.global_position}
	var summit: Vector3 = beacons.cloud.global_position
	if not Game.has("hush", "cloud") and p.y < 40.0:
		return {text = "celadon.goal.cloud.hush" if near(at(63, -47), 60.0) else "celadon.goal.cloud.way", at = shade_in("cloud")}
	if p.y > place("cloud_top").y - 4.0 and near(place("cloud_top"), 16.0) and beacons.cloud.ready_to_kindle:
		return {text = "celadon.goal.cloud.kindle", at = summit}
	if Game.can("fly"):
		return {text = "celadon.goal.cloud.fly", at = place("cloud_top") + Vector3.UP * 2.0}
	if cloud.lost:
		var over: bool = p.y > cloud.at[cloud.home].y
		return {text = "celadon.goal.cloud.caught", at = (cloud.at[cloud.home] if over or not player.is_on_floor() else cloud.under()) + Vector3.UP}
	if cloud.reached < 0:
		if cloud.rises() and p.y < 112.0:
			var ledge: Vector3 = cloud.at[Cloud.WEST]
			return {text = "celadon.goal.cloud.back", at = ledge if p.y > ledge.y + 3.0 else cloud.foot(p) + Vector3.UP}
		return {text = "celadon.goal.cloud.foot" if near(cloud.at[0], 30.0) else "celadon.goal.cloud.way", at = cloud.at[0] + Vector3.UP}
	var k := cloud.next()
	if Cloud.STEPS[cloud.reached][3] == Cloud.MIST:
		return {text = "celadon.goal.cloud.last" if k == Cloud.SUMMIT else "celadon.goal.cloud.ride", at = cloud.at[k] + Vector3.UP}
	return {text = "celadon.goal.cloud.wind" if Cloud.STEPS[k][3] == Cloud.MIST else "celadon.goal.cloud.climb", at = cloud.at[k] + Vector3.UP}


func _mill_goal() -> Dictionary:
	if mill.open >= 4:
		return {text = "celadon.goal.mill.kindle", at = beacons.mill.global_position}
	if mill.open == 0:
		return {text = "celadon.goal.mill.first" if near(place("terrace_4"), 150.0) else "celadon.goal.mill.way", at = mill.stand(0)}
	if mill.open == 2 and not Game.has("folk", "aniu"):
		if not Game.has("hush", "fields"):
			return {text = "celadon.goal.mill.hush", at = shade_in("fields")}
		if not done("aniu"):
			return {text = "celadon.goal.mill.aniu", at = people.aniu.global_position}
		var has: int = Game.bag.get("lotus", 0)
		if has < 3:
			return {text = "celadon.goal.mill.lotus", at = _nearest_lotus(), have = func() -> int: return Game.bag.get("lotus", 0), most = 3}
		return {text = "celadon.goal.mill.give", at = people.aniu.global_position}
	return {text = "celadon.goal.mill.last" if mill.open == 3 else "celadon.goal.mill.next", at = mill.stand(mill.open)}


func _nearest_lotus() -> Vector3:
	var best := place("terrace_3")
	var far := INF
	for i in 3:
		if not Game.has("item", "lotus_%d" % i):
			var p := at(LOTUS_AT[i].x, LOTUS_AT[i].y, 0.4)
			var d := p.distance_to(player.global_position)
			if d < far:
				far = d
				best = p
	return best


func tick(delta: float) -> void:
	super(delta)
	_look -= delta
	if _look > 0.0 or player == null:
		return
	_look = 0.3
	if not done("over") and Game.can("leap2") and near(stage_at + Vector3(-3.0, 1.1, 0), 3.6) and player.is_on_floor():
		note("over")
	if dafu and near(dafu.global_position, 9.0) and dafu.speed == 0.0:
		dafu.gaze = player.figure.point("head")
	elif dafu:
		dafu.gaze = Vector3.INF


## ------------------------------------------------------------------ the crane

const AHEAD := Vector3(0.15, 0, 0.989)  ## the way she looks when she has landed: out over the lake


## All beacons burn: the bells ring by themselves, and she comes down out of the mist.
func warden() -> void:
	if _awake:
		return
	_awake = true
	var again := done("crane")
	crane = Warden.of("crane")
	crane.world = self
	crane.visible = false
	add_child(crane)
	great = crane
	var berth := at(BERTH.x, BERTH.z)
	var yaw := atan2(-AHEAD.x, -AHEAD.z)
	_moonlight(berth)
	if not again:
		await _pause(5.0)
		await until(func() -> bool: return not player.held and not Ui.speech.busy() and player.mode in [Player.Mode.WALK, Player.Mode.SWIM])
		Sound.music("warden", 4.0)
		Ui.toast("celadon.toast.bells")
		_all_bells()
		await _pause(3.0)
		player.hold(true)
		Ui.quiet(true)
		crane.visible = true
		crane.come(berth, yaw)
		await _watch_her_land(berth)
		await until(func() -> bool: return crane.get("lying") != false)
		note("crane")
		await Ui.poem(["celadon.crane.1", "celadon.crane.2"] as Array[String], 3.6)
		await player.cam.release(1.6)
		Ui.quiet(false)
		player.hold(false)
	else:
		crane.visible = true
		await crane.come(berth, yaw)
	await crane.wait_for_rider()
	await _ascent()


func _all_bells() -> void:
	bells.ring_all(3)
	for i in 9:
		Sound.note("n_bell", [0, 2, 4, 3, 1, 5, 4, 2, 0][i], Vector3.INF, -9.0)
		await _pause(0.5)


## What the clouds give back, on her feathers: without it she would only be a shape at night.
func _moonlight(berth: Vector3) -> void:
	var l := OmniLight3D.new()
	l.light_color = Color(0.86, 0.90, 1.0)
	l.light_energy = 0.0
	l.omni_range = 26.0
	l.shadow_enabled = false
	l.position = berth + AHEAD * 9.0 + Vector3(5.0, 9.0, 0)
	add_child(l)
	create_tween().tween_property(l, "light_energy", 2.6, 5.0)
	await until(func() -> bool: return _riding)
	var t := create_tween()
	t.tween_property(l, "light_energy", 0.0, 4.0)
	t.tween_callback(l.queue_free)


## The picture of her coming: from the shore, following her down, and then the whole of her beside the landing.
func _watch_her_land(berth: Vector3) -> void:
	var far := berth + Vector3(7.0, 2.6, 32)
	var close := berth + Vector3(8.5, 2.4, 19)
	var eye := far
	var cam := player.cam
	var a := view(eye, berth + Vector3.UP * 38.0)
	cam.shot(a, a, 0.0, 62.0)
	var mine := cam._take
	var t := 0.0
	var look := berth + Vector3.UP * 38.0
	while t < 14.5 and mine == cam._take and is_instance_valid(crane):
		await World.frame()
		var dt := get_process_delta_time()
		t += dt
		look = look.lerp(crane.global_position + Vector3.UP * lerpf(0.0, 2.0, smoothstep(6.0, 10.0, t)), 1.0 - exp(-dt * 2.6))
		eye = far.lerp(close, smoothstep(5.0, 12.5, t))
		if mine == cam._take:
			cam._pose = view(eye, look)


## The way she takes over the valley before she turns up and out.
func _round(here: Vector3) -> Array[Vector3]:
	return [here + AHEAD * 26.0 + Vector3.UP * 9.0, Vector3(12, 12, 70), Vector3(8, 13, 112), Vector3(3, 14, 160), Vector3(-4, 17, 226), Vector3(-22, 32, 300), Vector3(-116, 58, 330), Vector3(-196, 66, 316),
		Vector3(-262, 62, 230), Vector3(-250, 52, 120), Vector3(-246, 62, 10), Vector3(-276, 82, -100), Vector3(-300, 84, -196), Vector3(-242, 74, -262), Vector3(-160, 92, -236), Vector3(-76, 138, -132),
		Vector3(-16, 164, -44), Vector3(74, 172, -48), Vector3(124, 164, -112), Vector3(172, 128, -186), Vector3(250, 84, -196)]


## Down the lake, over everything that burns again, once round the terrace of cloud, and out over the glazed edge.
func _ascent() -> void:
	_riding = true
	Ui.goal("")
	Ui.quiet(true)
	player.held = true
	Sound.music("warden", 1.0)
	var over := _round(crane.global_position)
	crane.carry(Warden.path(over, 0.6), 62.0, true, false)
	chase(crane, Vector3(15, 5, 20), Vector3(9, 6, 26), Vector3(0, 3, -4), Vector3(0, 3, -16), 8.6, 54.0)
	await _pause(8.6)
	# the lake is hers and the eyes are the traveller's
	await own_eyes(crane, 17.0, 2.0)
	await chase(crane, Vector3(-19, 10, 22), Vector3(-12, 15, 28), Vector3(-10, -8, -26), Vector3(4, -16, -34), 13.0, 58.0)
	await own_eyes(crane, 9.0, 2.0)
	await chase(crane, Vector3(24, 6, 12), Vector3(20, 9, 24), Vector3(-6, -2, -10), Vector3(-10, -8, -20), 14.4, 56.0)
	# up: a wide turn over the whole valley, and north, where the pillars stand
	var up: Array[Vector3] = [over[-1], Vector3(330, 96, -110), Vector3(316, 132, 24), Vector3(200, 168, 110), Vector3(40, 200, 100), Vector3(-70, 228, -20), Vector3(-64, 254, -180), Vector3(20, 272, -340),
		Vector3(112, 282, -520), Vector3(214, 276, -740), Vector3(320, 258, -980)]
	var curve := Warden.path(up, 0.6)
	var puffs := Puffs.new()
	add_child(puffs)
	puffs.along(curve, 80, 120.0)
	puffs.come(8.0)
	passer.grow(passer.WHOLE)
	passer.come_by(deg_to_rad(350.0), 1.0, 3200.0)          # whom one is on the way to, behind the pillars
	get_tree().create_timer(17.0, false).timeout.connect(puffs.go.bind(22.0))      # a clear night beyond the rim
	Sound.ambience({wind = 0.7, wind_high = 0.5}, 6.0)
	await break_out(curve, null, [
		[Vector3(17, 4, 19), Vector3(22, 9, 24), Vector3(0, 0, -8), Vector3(-8, -6, -14), 10.0, 56.0],
		[Vector3(-10, 14, 24), Vector3(-14, 22, 28), Vector3(0, -4, -10), Vector3(4, -16, -8), 11.0, 60.0],
		[Vector3(14, 7, 26), Vector3(10, 12, 32), Vector3(0, -2, -20), Vector3(0, -10, -34), 10.0, 60.0],
		[Vector3(-8, 5, 30), Vector3(-4, 3, 34), Vector3(0, 3, -20), Vector3(0, 8, -40), 10.0, 60.0],
	], ["celadon.up.1", "celadon.up.2"] as Array[String], "sandfall")


## ------------------------------------------------------------------ seen from the desert

func landmarks() -> Array:
	return few("tree", TREES, 8, 1.6) + few("willow", WILLOWS, 3, 1.5) + [["mill", place("mill"), land.places.mill.yaw, 1.5], ["temple", place("temple"), land.places.temple.yaw, 1.5], ["cloud_terrace", place("cloud_top"), 0.0, 1.5],
		["bamboo_house_a", place("house_a"), 0.0, 1.5], ["bamboo_house_b", place("house_b"), 1.0, 1.5], ["mender_house", place("mender"), land.places.mender.yaw, 1.5], ["tea_pavilion", place("tea"), 0.0, 1.5]]
