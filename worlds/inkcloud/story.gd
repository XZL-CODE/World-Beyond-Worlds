extends "res://worlds/inkcloud/world.gd"
## Who lives in Inkcloud Heights and what happens there: a blot that wants to be a mountain, three things left unfinished,
## an old man in the blank part of the paper, and a dragon without eyes.

const Poem := preload("res://worlds/inkcloud/poem.gd")
const Climb := preload("res://worlds/inkcloud/climb.gd")
const Drift := preload("res://worlds/inkcloud/drift.gd")
const Fold := preload("res://worlds/inkcloud/fold.gd")
const Helper := preload("res://worlds/inkcloud/helper.gd")

## The looks of everyone here, for whoever wants to show them again.
const PEOPLE := {
	diandian = {beast = "blot", size = 0.62},
	shiju = {robe = 0x6A7383, under = 0xDCD6C8, trim = 0x2E3138, hat = "scarf", hat_col = 0x8C93A0, hair = 0x1B1B1E, pack = "basket", pack_col = 0x8A7E68, sash = 0x3A4350, age = 0.45, eyes = "narrow", sleeve = 0.13, cut = "long"},
	yangui = {beast = "tortoise", size = 1.3},
	liubai = {robe = 0xE9E4D8, under = 0xF2EEE4, trim = 0x3A3A3E, skin = 0xF4EFE4, hair = 0xE6E2DA, hat = "straw", hat_col = 0xE4DECF, beard = 0.4, sash = 0x4A4A50, boots = 0xD8D2C4, legs = 0xE2DCCF, age = 0.9, eyes = "smile", brows = "thick", wrinkles = true},
}
const THINGS: Array[String] = ["stone_lamp", "beacon", "snow_globe", "scholar_rock", "studio", "brush_giant", "brush_rest", "ink_stone", "ink_gate", "ink_pavilion", "poem_rock", "blot", "blot_head",
	"tortoise", "tortoise_head", "tortoise_tail", "ink_boat", "fishing_rod", "ink_house", "cinnabar", "ink_box", "seal_stone", "paper_lantern_ink", "rock_step", "small_cloud", "koi", "dragon"]
## Name on the map, by the number the land gives them.
const LAMPS: Array[String] = ["arrival", "neck", "studio", "ledge", "neck_east", "tortoise", "arches", "gate", "cloud", "bridge", "poem", "water"]
## The strokes of the mountain: two short ones to learn on, and the long one round the open air.
const FIRST: Array[Vector3] = [Vector3(52, 74.15, 149.5), Vector3(46, 74.7, 149), Vector3(39, 75.5, 146.5), Vector3(32, 76.0, 142.5)]
const SECOND: Array[Vector3] = [Vector3(29.5, 76.05, 141), Vector3(20, 76.6, 137), Vector3(10, 77.6, 139.5), Vector3(1, 78.7, 144), Vector3(-6.5, 79.6, 143.8)]
const THIRD: Array[Vector3] = [Vector3(-11, 79.65, 143), Vector3(-19.5, 80.6, 136.5), Vector3(-24, 82.4, 126), Vector3(-19, 84.6, 115.5), Vector3(-8, 86.6, 111), Vector3(3, 88.6, 114),
	Vector3(12, 90.2, 121), Vector3(23, 90.4, 121), Vector3(28.5, 89, 112), Vector3(23, 87, 102.5), Vector3(13.5, 85.2, 97.5)]
const LIFTS: Array[float] = [48.0, 51.2, 92.0, 95.2]    ## where the brush leaves the paper on the third: from, to, from, to
const STONES: Array[Vector3] = [Vector3(30.7, 75.95, 141.7), Vector3(-8.8, 79.5, 143.5)]
const CLOUDS: Array[Vector3] = [Vector3(1, 119.6, -143), Vector3(9.5, 127.2, -150), Vector3(12, 134.8, -161), Vector3(6, 142.4, -171), Vector3(-1.5, 150.0, -179.5), Vector3(-6, 157.6, -190), Vector3(-11, 165.2, -200.5), Vector3(-19.5, 172.8, -208.5), Vector3(-29.5, 180.4, -214.5)]
const CLOUD_FOOT := Vector3(0, 111.9, -134)
const POOL_SWIM := Vector3(-223, 90, 112)
const HAT := Vector3(-2.0, 53.6, 386.0)    ## the cloud with Diandian's brush on it
const HAT_FOOT := Vector3(0.9, 0, 387.9)   ## under its edge: right below it one would only bump one's head
const WORD := Vector3(-86, 110.5, 4)       ## the one with Shiju's word

## Lamps at places that are hard to come to: whoever has once stood near one wakes there, lit or not. Metres round the lamp.
const WAKES := {ledge = 30.0, bridge = 22.0, water = 42.0, cloud = 24.0, gate = 20.0}

## Chains of floating stones, each in pieces with open air between them.
const CHAINS := [["steps_water_a", "steps_water_b"], ["steps_bend_a", "steps_bend_b", "steps_gate"], ["steps_south_a", "steps_south_b"]]

var strokes: Array[InkStroke] = []
var great_brush: Prop                 ## the painter's brush: it goes where something is to be painted
var poem: Poem
var climb: Climb
var hat: Drift                        ## the cloud with the brush, and the one with Shiju's word
var loose: Drift
var ferry: Fold
var dragon: Dragon
var ramp: InkStroke                   ## up to the dragon's face
var ledge := Vector3.ZERO             ## where one stands before it
var _heading := ""                    ## the beacon one is on the way to
var _awake := false
var _hung_at := Vector3.ZERO
var _aloft := Vector3.INF             ## where one last stood on something that hangs in the air, INF after firm ground
var _climbed := false                ## on the way up or down a flank with one's own hands
var _hung := 0.0                      ## seconds on a flank too steep to climb
var _missteps: Dictionary = {}        ## how often one has fallen from each chain of stones
var _dotted: Array[bool] = [false, false]
var _slips: Array[int] = [0, 0, 0]    ## how often each stroke has been lost


func props() -> Array[String]:
	return super() + THINGS


## On the table of the rock, which is turned to where one arrives: the rock itself is only what stands behind it.
func cradle() -> Dictionary:
	return {world = "clockmoon", prop = "snow_globe", at = _rock() * Vector3(0, 1.02, -0.55), yaw = 0.0, size = 1.0, inside = Vector3(0, 0.68, 0), radius = 0.52, reach = 3.4}


## The painting climbs without a stair here: what the land has of one is taken out of it.
func prepare() -> void:
	super()
	if not land.lines.has("cloud_stair"):
		return
	land.lines = land.lines.duplicate()
	land.lines.erase("cloud_stair")
	# the last stones of the southern chain come down to the flat rock they lead to
	var south: PackedVector3Array = land.lines.steps_south_a.duplicate()
	for i in 4:
		south[south.size() - 1 - i].y -= 1.2 - 0.3 * i
	land.lines.steps_south_a = south


func lay() -> void:
	await super()
	_arrival()
	_studio()
	await breathe()
	_mountain()
	await breathe()
	_water()
	_cloud()
	await breathe()
	_blank()
	_gate()
	await breathe()
	_lights()
	_people()
	_ways()
	_paint_again()


## ------------------------------------------------------------------ what stands where

func _rock() -> Transform3D:
	var here := at(-3.6, 396.4)
	var to := place("arrival") - here
	return Transform3D(Basis(Vector3.UP, atan2(-to.x, -to.z)), here)


func _arrival() -> void:
	var rock := _rock()
	put("scholar_rock", rock.origin, rock.basis.get_euler().y)
	var cloud := put("small_cloud", HAT, 0.4, 1.5)
	cloud.name = "HatCloud"
	hat = Drift.new(cloud)
	add_child(hat)
	put("seal_stone", at(-24, 398), 1.9)
	put("paper_lantern_ink", at(5.2, 383.4, 2.3), 0.0, 1.0, false)


func _studio() -> void:
	var s := place("studio")
	put("studio", s + Vector3(8, 0, 6), toward(s + Vector3(8, 0, 6), s + Vector3(-6, 0, 0)))
	put("ink_stone", at(112, 254), 0.5)
	put("brush_rest", at(107.5, 262), 1.2)
	put("ink_house", at(140, 262), toward(at(140, 262), s))
	_shiju_home(rooms.ink_house)
	put("seal_stone", at(97, 250), 2.4)
	put("ink_pavilion", at(238, 104), 0.5)


## Her line on the wall is whole once she has her word back; and what is in the jar would like to be out of it.
func _shiju_home(home: Room) -> void:
	var line: Spot = home.spots.look_3
	home.does("look_3", func() -> void: await home._look("home.ink_house.3b" if Game.has("folk", "shiju") else "home.ink_house.3", line))
	var jar: Spot = home.spots.play_1_paper
	home.does("play_1_paper", func() -> void:
		Fx.burst("ink", home.to_global(Vector3(0.86, 1.05, 1.41)), {size = 0.45, amount = 0.6})
		await home._play("paper", jar)
		await home._look("home.ink_house.4", jar))


func _mountain() -> void:
	for p in STONES:
		put("rock_step", p - Vector3.UP * 0.08, p.x, 2.1)
	great_brush = put("brush_giant", place("mountain_a"), 0.0, 1.0, false)
	great_brush.set_meta("size", 2.1)
	var been := _strokes_done()
	for i in 3:
		var s := InkStroke.new()
		add_child(s)
		s.draw([FIRST, SECOND, THIRD][i], PackedFloat32Array(LIFTS if i == 2 else []), great_brush, 0.31 * i)
		strokes.append(s)
		if i < been:
			s.stay(true)
		s.crossed.connect(_on_crossed.bind(i))
		s.lost.connect(_on_lost.bind(i))
	beacon("mountain", at(-1.5, 99), 0.0, been >= 3)
	if been < 3:
		strokes[been].place_brush(0.0)
	else:
		_rest_brush()


func _water() -> void:
	var rock := at(-232, 97.5)
	poem = Poem.new()
	add_child(poem)
	poem.setup(put("poem_rock", rock, toward(rock, at(-214, 121)), 1.12), POOL_SWIM, _words_done())
	poem.placed.connect(_on_placed)
	poem.solved.connect(_on_poem)
	if poem.gap >= 3:
		poem.let_fish(place("pool"))
	beacon("water", at(-215, 133), 0.0, poem.gap >= 3)
	put("ink_pavilion", at(-126, 26), 0.9)
	loose = Drift.new(put("small_cloud", WORD, 1.0, 1.5))
	add_child(loose)


func _cloud() -> void:
	climb = Climb.new()
	add_child(climb)
	climb.setup(CLOUD_FOOT, CLOUDS, _clouds_done())
	climb.peak = Vector3(-39.0, 187.0, -203.5)
	climb.reached.connect(_on_cloud)
	beacon("cloud", place("cloud_top") + Vector3(-1, 0, -2), 0.6, Game.has("story", "inkcloud.top"))
	put("ink_gate", at(2, -118.5), 0.2)


func _blank() -> void:
	var b := place("blank")
	put("fishing_rod", b + Vector3(-5.7, 0.62, 0.9), PI * 0.5, 1.0, false)
	ferry = Fold.new()
	ferry.world = self
	add_child(ferry)
	ferry.berths = {
		south = [_berth(-128.6, 52.2, 307, PI * 0.5), at(-119, 307)],
		bridge = [_berth(21.6, 82.9, 95, -PI * 0.5), at(13.5, 95)],
		water = [_berth(-179.0, 88.2, 116, -PI * 0.5), at(-187.5, 115)],
		cloud = [_berth(-20.6, 111.3, -122, PI * 0.5), at(-11.5, -122)],
		blank = [_berth(-380.6, 8.3, 250, -PI * 0.5), at(-389.5, 250)],
		tortoise = [_berth(216.6, 66.8, 120, PI * 0.5), at(226.5, 119)],
	}
	ferry.setup()
	ferry.landed.connect(_on_landed)
	var s := Spot.new("inkcloud.use.sit", 2.2, _sit)
	s.position = _seat_by_the_water()
	add_child(s)
	put("rock_step", b + Vector3(-5.0, 0.04, 3.0), 0.7, 0.55)


func _berth(x: float, y: float, z: float, yaw: float) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, yaw), Vector3(x, y, z))


## The dragon on its cliff, as he left it, and the way up to its face.
func _gate() -> void:
	var g := place("dragon_gate")
	put("ink_gate", at(248, -94), PI + 0.5)
	var face: Dictionary = land.places.dragon_face
	dragon = Dragon.new()
	dragon.world = self
	add_child(dragon)
	dragon.lie_on(Transform3D(Basis(Vector3.UP, face.yaw), face.p))
	var out := -Basis(Vector3.UP, face.yaw).z
	var eyes := (dragon.eye_at(0) + dragon.eye_at(1)) * 0.5
	ledge = eyes + out * 3.6
	ledge.y = eyes.y - 1.5
	put("rock_step", ledge - Vector3.UP * 0.1, 0.4, 1.9)
	var side := out.cross(Vector3.UP)
	var foot := g + Vector3(5, 0, -1)
	foot.y = land.y_at(foot.x, foot.z) + 0.02
	var up := ledge.y - foot.y
	ramp = InkStroke.new()
	add_child(ramp)
	var way: Array[Vector3] = [foot]
	# one wide bend, away from whoever comes over the arches: nowhere steep, nowhere above itself
	for i in range(1, 8):
		var k := i / 8.0
		var mid := foot.lerp(ledge + out * 1.6, 0.5 - 0.5 * cos(PI * k)) - side * sin(PI * k) * 14.0
		mid.y = foot.y + up * k
		way.append(mid)
	way.append(ledge + out * 1.6)
	ramp.draw(way, PackedFloat32Array(), null, 0.7)
	ramp.by_itself = 1.0
	ramp.crossed.connect(_brush_leaves)
	for i in 2:
		_dotted[i] = Game.has("story", "inkcloud.eye.%d" % i)
	if _dotted[0] and not _dotted[1]:
		dragon.dot(0)
	if Game.has("story", "inkcloud.ramp") and not Game.finished():
		ramp.stay(true)
	else:
		ramp.hide()
	dragon.visible = not Game.finished()       # it has left the rock for good


func _lights() -> void:
	for i in LAMPS.size():
		var q: Dictionary = land.places["lamp_%d" % (i + 1)]
		lamp(LAMPS[i], at(q.p.x, q.p.z), q.yaw)
	hush.add("ledge", at(62, 158), 17.0, 3, 2)
	hush.add("middle", at(28, 4), 14.0, 4, 2)
	hush.add("water", at(-199, 108), 14.0, 4, 2)
	hush.add("east", at(281, 27), 14.0, 5, 2)
	hush.add("south", at(-113, 302), 13.0, 4, 2)

	for v: String in ["a", "b", "c"]:
		var q: Dictionary = land.places["vista_" + v]
		vista(v, at(q.p.x, q.p.z), place({a = "cloud_top", b = "mountain_b", c = "dragon_face"}[v]) + Vector3.UP * 8.0)

	# for whoever climbs: the tops of five hills nobody painted a way to, the last of them a nib
	peak("knob", Vector3(208, 74.9, 208.2), 0.6).with("teacup", 1.0, 0.6, 0.5)
	peak("brow", Vector3(-109.7, 111.3, -12.2), 1.6, 1.2).with("ink_stone", 2.0, 0.8, 0.4, 0.5)
	peak("pines", Vector3(-123.2, 72.5, 291.7), 0.0, 1.2).with("songbird", 0.9, 0.7, 1.0, 1.3)
	peak("stairless", Vector3(91.2, 69.1, 341), 2.0, 1.2).hang("wind_chime", 2.4)
	peak("nib", Vector3(164.6, 90.6, 288.9), 0.0, 1.4).hang("hand_lantern", 2.0)

	keepsake("ink_box", "ink_box", at(127, 254.5), 0.4)
	keepsake("bottle", "bottle", at(-138, 6), 0.4)
	keepsake("shell", "shell", place("blank") + Vector3(2, 0, -5.5), 0.4)
	keepsake("music_box", "music_box", place("cloud_top") + Vector3(-6, 0, 4), 0.4)

	# the way there
	glimmers_on("first", 8, 0.12, 0.95)
	glimmers_on("mountain", 4, 0.2, 0.9)
	glimmers_on("poem", 9, 0.05, 0.95)
	glimmers_on("inkstone", 7, 0.1, 0.95)
	glimmers_on("gate", 4)
	glimmers_on("lookout", 4, 0.2, 1.0)
	# up, where only the called wind goes
	glimmers_along("hat", [at(HAT_FOOT.x, HAT_FOOT.z, 2.0), Vector3(HAT_FOOT.x, HAT.y + 1.0, HAT_FOOT.z), HAT + Vector3(0.6, 2.2, 0.4)] as Array[Vector3], 5)
	glimmers_along("word", [at(-88, 9, 2.0), WORD + Vector3(0.4, 2.2, 0.6)] as Array[Vector3], 4)
	for i in CLOUDS.size():
		var from := CLOUD_FOOT if i == 0 else CLOUDS[i - 1]
		glimmers.add("climb_%d" % i, from.lerp(CLOUDS[i], 0.55) + Vector3.UP * 4.5)
	# on the strokes
	for i in 9:
		glimmers.add("stroke_%d" % i, strokes[2].point(8.0 + i * 12.5) + Vector3.UP * 1.1)
	# over the flat rocks in the middle of the chains of stones
	glimmers_along("gap_water", [Vector3(-152, 99.3, 50), Vector3(-157, 99.2, 62), Vector3(-164, 98.8, 73)] as Array[Vector3], 4)
	glimmers_along("gap_bend", [Vector3(60, 115.3, -132), Vector3(72, 115.2, -130), Vector3(84, 115.3, -128)] as Array[Vector3], 4)
	glimmers_along("gap_south", [Vector3(-76, 52.3, 340), Vector3(-73, 51.4, 352), Vector3(-70, 50.5, 363)] as Array[Vector3], 4)
	# and down again
	glimmers_along("leap_cloud", [place("cloud_top") + Vector3(6, 0, 14), Vector3(-24, 168, -160), Vector3(-10, 140, -140)] as Array[Vector3], 7)
	glimmers_round("ring_blank", place("blank"), 6.4, 8)


## What hangs in the air and can be walked, for the wisp.
func _ways() -> void:
	for s in strokes:
		var l := s.line()
		for i in range(1, l.size()):
			way.bridge(l[i - 1], l[i], 0.5)
	way.bridge(strokes[0].point(INF), strokes[1].point(0.0), 1.5)
	way.bridge(strokes[1].point(INF), strokes[2].point(0.0), 1.5)
	for pair: Array in _gaps():
		var a: PackedVector3Array = land.lines[pair[0]]
		var b: PackedVector3Array = land.lines[pair[1]]
		way.bridge(a[a.size() - 1], b[0], 1.5)
	# from the last stone onto the land
	way.bridge(land.lines.steps_south_b[-1], at(-33, 418), 1.0)
	put("rock_step", Vector3(-38.4, 38.9, 419.2), 0.9, 2.1)
	way.bridge(land.lines.steps_inkstone[-1], at(233, 137), 1.0)
	way.bridge(land.lines.steps_gate[-1], at(250, -94), 1.0)
	var up := PackedVector3Array([CLOUD_FOOT])
	for c in CLOUDS:
		up.append(c)
	up.append(place("cloud_top"))
	way.climb(up)
	way.climb(ramp.line())
	# the path along the ridge is narrow and turns between rocks
	var ridge: PackedVector3Array = land.lines.poem
	for i in range(18, ridge.size() - 1):
		way.bridge(ridge[i], ridge[i + 1], 0.9)
	way.lift(at(HAT_FOOT.x, HAT_FOOT.z), 14.0)
	way.lift(at(-88, 9), WORD.y - land.y_at(-88, 9) + 7.0)
	_no_way_through_cloud()
	_winds()


## Where one has to call the wind, and where it learns to stay.
func _winds() -> void:
	var h := Helper.new()
	h.world = self
	add_child(h)
	h.add(at(HAT_FOOT.x, HAT_FOOT.z), 15.0, Game.has.bind("item", "brush"))
	h.add(at(-88, 9), WORD.y - land.y_at(-88, 9) + 7.0, Game.has.bind("item", "word"))
	for pair: Array in _gaps():
		var a: PackedVector3Array = land.lines[pair[0]]
		var b: PackedVector3Array = land.lines[pair[1]]
		h.add(a[a.size() - 1], 22.0)
		h.add(b[0], 22.0)
	for i in CLOUDS.size() + 1:
		h.add(climb.below(i), 0.0, func() -> bool: return climb.next > i or Game.has("story", "inkcloud.top"), climb.leave_wind.bind(i))


## Under the cloud the land is level, and nobody walks there: what lies beside a bridge is closed.
func _no_way_through_cloud() -> void:
	for b: Array in way._open:
		var side: Vector3 = (b[1] - b[0]).cross(Vector3.UP).normalized()
		var ends: Vector3 = (b[1] - b[0]).normalized() * 4.0
		var from: Vector3 = b[0] - ends
		var to: Vector3 = b[1] + ends
		var n := int(from.distance_to(to)) + 1
		for i in n + 1:
			for k in range(-6, 7):
				var p := from.lerp(to, float(i) / n) + side * k
				if land.y_at(p.x, p.z) < 0.0:
					way._shut[Vector2i(int((p.x + way.reach) / way.cell), int((p.z + way.reach) / way.cell))] = true


## ------------------------------------------------------------------ what has been done before

func _strokes_done() -> int:
	return 3 if Game.has("beacon", "mountain") or Game.has("story", "inkcloud.stroke.2") else 2 if Game.has("story", "inkcloud.stroke.1") else 1 if Game.has("story", "inkcloud.stroke.0") else 0


func _words_done() -> int:
	if Game.has("beacon", "water"):
		return 3
	for i in 3:
		if not Game.has("story", "inkcloud.word.%d" % i):
			return i
	return 3


func _clouds_done() -> int:
	if Game.has("beacon", "cloud") or Game.has("story", "inkcloud.top"):
		return CLOUDS.size()
	for i in CLOUDS.size():
		if not Game.has("story", "inkcloud.cloud.%d" % i):
			return i
	return CLOUDS.size()


## The colours that have been brought already.
func _paint_again() -> void:
	for k: String in lamps:
		if lamps[k].lit:
			colour(lamps[k].position, 26.0, 0.02)
	for k: String in beacons:
		if beacons[k].lit:
			colour(beacons[k].position, 130.0, 0.02)
	for k: String in people:
		if Game.has("folk", k):
			colour(people[k].position, 34.0, 0.02)


func _on_noted(kind: String, what: String) -> void:
	super(kind, what)
	if kind == "lamp" and lamps.has(what):
		colour(lamps[what].position, 26.0, 3.0)
	elif kind == "beacon" and beacons.has(what):
		colour(beacons[what].position, 130.0, 9.0)
		_heading = ""
		_send_ferry()
		_move_dian()
	elif kind == "folk" and people.has(what):
		colour(people[what].position, 34.0, 4.0)


## ------------------------------------------------------------------ people

func _people() -> void:
	for k: String in PEOPLE:
		var spot_at: Vector3 = {diandian = at(11.6, 391.6), shiju = at(-110, 21), yangui = place("tortoise"), liubai = place("blank") + Vector3(-4.6, 0, 0.6)}[k]
		var looks_to: Vector3 = {diandian = at(4, 398), shiju = at(-104, 13), yangui = at(240, 126), liubai = place("blank") + Vector3(-60, 0, 2)}[k]
		var f := folk(k, PEOPLE[k], spot_at, toward(spot_at, looks_to))
		f.on_talk = {diandian = _talk_dian, shiju = _talk_shiju, yangui = _talk_yangui, liubai = _talk_liubai}[k]
	people.liubai.does = "sit"
	people.shiju.does = "work"
	people.shiju.routine = [{at = at(-110, 21), wait = 14.0, does = "work"}, {at = at(-114, 13), wait = 9.0, does = "work"}, {at = at(-105, 17), wait = 11.0, does = "stand"}]
	if not Game.has("item", "brush"):
		var b := pickup("brush", "brush", "brush_giant", HAT + Vector3(0.2, 0.12, 0.1))
		b.scale = Vector3.ONE * 0.42
		hat.carry(b)
		b.rotation = Vector3(0.0, 0.6, 1.2)
	if not Game.has("item", "word"):
		loose.carry(pickup("word", "word", "", WORD + Vector3(0, 0.9, 0)))
		var l := poem._label("外", 1.1)
		l.name = "LooseWord"
		l.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
		l.outline_size = 14
		l.outline_modulate = Poem.PAPER
		l.position = WORD + Vector3(0, 1.4, 0)
		add_child(l)
		loose.carry(l)
	if not Game.has("item", "great_brush"):
		var b := pickup("great_brush", "great_brush", "brush_giant", at(290, 22, 0.35))
		b.rotation = Vector3(0.0, 0.9, 1.35)
	_move_dian()
	_marks()


## Who needs something now.
func _marks() -> void:
	people.diandian.wants = Game.count("lamp") > 0 and (not Game.has("story", "inkcloud.dian") or Game.bag.has("brush"))
	people.shiju.wants = not Game.has("folk", "shiju") and (not Game.has("story", "inkcloud.shiju") or Game.bag.has("word"))
	people.yangui.wants = not Game.has("folk", "yangui") and (not Game.has("story", "inkcloud.yangui") or Game.bag.has("great_brush"))
	people.liubai.wants = may_leave() and not Game.has("story", "inkcloud.cinnabar") or not Game.has("folk", "liubai")


## Someone from an earlier round: they know the lantern, and cannot say from where.
func _again(f: Folk) -> void:
	if Game.cycle > 1 and not Game.has("story", "inkcloud.again." + f.id):
		Game.note("story", "inkcloud.again." + f.id, Vector3.INF, 0)
		await f.say("inkcloud.%s.again." % f.id)


## The blot runs ahead and stands about wherever something is unfinished.
func _move_dian() -> void:
	if not Game.has("folk", "diandian"):
		return
	var to := at(48.5, 159)
	if Game.count("beacon") >= 3:
		to = at(254, -112)
	elif Game.has("beacon", "mountain"):
		to = at(-201, 124.5) if not Game.has("beacon", "water") else at(8, -126)
	var f: Folk = people.diandian
	if f.position.distance_to(to) < 2.0:
		return
	if near(f.position, 30.0):
		await until(func() -> bool: return not near(f.position, 30.0))
		_move_dian()                 # by then it may be somewhere else
		return
	f.position = to
	f.reset_physics_interpolation()


func _talk_dian() -> void:
	var f: Folk = people.diandian
	await _again(f)
	if Game.has("folk", "diandian"):
		var topic := "last" if may_leave() else "mountain" if f.position.z > 140.0 else "cloud" if f.position.z < 0.0 else "water"
		var n: int = f.get_meta(topic, 0)
		f.set_meta(topic, n + 1)
		await Ui.talk(f, ["inkcloud.diandian.%s.%d" % [topic, n % 2 + 1]] as Array[String])
	elif Game.count("lamp") == 0:
		await f.say("inkcloud.diandian.dark.")
	elif Game.has("story", "inkcloud.dian") and Game.bag.has("brush"):
		f.figure.play("cheer")
		await f.say("inkcloud.diandian.thanks.")
		Game.give("brush")                   # only now: whoever closes the game in the middle still has it
		f.thank()
		_scamper()
	elif Game.has("story", "inkcloud.dian"):
		await f.say("inkcloud.diandian.wait." if not Game.can("fly") else "inkcloud.diandian.fly.")
	else:
		if Game.can("gale"):
			await Ui.talk(f, ["inkcloud.diandian.hello.1", "inkcloud.diandian.hello.2"] as Array[String])
		else:
			await f.say("inkcloud.diandian.hello.")
		Game.note("story", "inkcloud.dian", Vector3.INF, 0)
		await gift("gale")
		_teach()
	_marks()


## Off he goes, with too many steps for the distance.
func _scamper() -> void:
	var f: Folk = people.diandian
	await until(func() -> bool: return not player.held)
	await f.walk_to(at(16, 386), 3.4)
	if not is_inside_tree():
		return
	f.figure.play("bow")
	await _pause(0.9)
	await f.walk_to(at(30, 374), 4.2)
	await until(func() -> bool: return not near(f.position, 30.0))
	_move_dian()


func _teach() -> void:
	await until(func() -> bool: return not player.held)
	await lesson("gale", "ability", func() -> bool: return Keys.hit("ability") or Game.has("item", "brush"))


func _talk_shiju() -> void:
	var f: Folk = people.shiju
	await _again(f)
	if Game.has("folk", "shiju"):
		await f.chat()
	elif Game.has("story", "inkcloud.shiju") and Game.bag.has("word"):
		await f.say("inkcloud.shiju.thanks.")
		Game.give("word")
		f.thank()
	elif not Game.has("story", "inkcloud.shiju"):
		await f.say("inkcloud.shiju.hello.")
		Game.note("story", "inkcloud.shiju", Vector3.INF, 0)
	else:
		await f.say("inkcloud.shiju.word." if poem.gap >= 3 else "inkcloud.shiju.wait.")
	_marks()


func _talk_yangui() -> void:
	var f: Folk = people.yangui
	await _again(f)
	if Game.has("story", "inkcloud.cinnabar") and not Game.has("story", "inkcloud.yangui.last"):
		Game.note("story", "inkcloud.yangui.last", Vector3.INF, 0)
		await f.say("inkcloud.yangui.last.")
	elif Game.has("folk", "yangui"):
		await f.chat()
	elif Game.bag.has("great_brush"):
		var b := put("brush_giant", f.position + f.global_basis * PEOPLE_POOL, 0.0, 1.0, false)
		b.rotation = Vector3(0.22, 0.4, 0.12)
		Fx.burst("ink", b.position, {size = 1.2})
		Sound.play("splash", b.position, -6.0, 0.8)
		await f.say("inkcloud.yangui.thanks.")
		Game.give("great_brush")
		f.thank()
	elif not Game.has("story", "inkcloud.yangui"):
		await f.say("inkcloud.yangui.hello.")
		Game.note("story", "inkcloud.yangui", Vector3.INF, 0)
	else:
		await f.say("inkcloud.yangui.wait.")
	_marks()


const PEOPLE_POOL := Vector3(0, 1.05, -0.42)       ## the ink on the tortoise's back


func _talk_liubai() -> void:
	var f: Folk = people.liubai
	await _again(f)
	if may_leave() and not Game.has("story", "inkcloud.cinnabar"):
		await f.say("inkcloud.liubai.give.")
		f.figure.play("point")
		Sound.play("pickup", f.position)
		Fx.burst("light", f.position + Vector3.UP, {size = 0.8})
		Game.take("cinnabar")
		Game.note("story", "inkcloud.cinnabar", f.position, 20)
		Ui.toast("ui.toast.got", {thing = Text.t("inkcloud.item.cinnabar")})
		await f.say("inkcloud.liubai.after.")
		_send_ferry()
	elif Game.has("folk", "liubai"):
		await f.chat()
	elif not Game.has("story", "inkcloud.liubai"):
		await f.say("inkcloud.liubai.hello.")
		Game.note("story", "inkcloud.liubai", Vector3.INF, 0)
	else:
		await f.say("inkcloud.liubai.wait.")
	_marks()


## Ten breaths beside the fisherman, doing nothing. Something bites.
func _sit() -> void:
	var p := player
	p.hold(true)
	var here := place("blank") + Vector3(-5.0, 0.14, 3.0)
	p.warp(here, PI * 0.5)
	p.pose = "sit"
	p.cam.shot(view(here + Vector3(4.6, 1.9, 2.2), here + Vector3(-6, 0.4, -1.5)), view(here + Vector3(5.6, 2.6, -0.4), here + Vector3(-9, 0.2, -1.2)), 12.0, 44.0)
	Ui.quiet(true)
	Sound.dip(14.0, 11.0)
	await _pause(9.0)
	var bite := here + Vector3(-5.4, -0.4, -2.0)
	Sound.note("n_glimmer", 7, bite)
	Fx.burst("light", bite, {size = 1.2})
	Fx.ring(bite, 2.4)
	await _pause(2.4)
	Game.heal(9)
	p.pose = ""
	Ui.quiet(false)
	p.cam.release(1.0)
	p.hold(false)
	Ui.toast("inkcloud.toast.fish")
	if Game.has("story", "inkcloud.liubai") and not Game.has("folk", "liubai"):
		await people.liubai.say("inkcloud.liubai.thanks.")
		people.liubai.thank()
		_marks()


## ------------------------------------------------------------------ what happens

func begin(_first: bool) -> void:
	_wake()
	Game.noted.connect(_after_noted)
	Sound.ambience({wind = 0.45, wind_high = 0.25}, 3.0)
	_send_ferry()
	if Game.can("gale") and not Game.has("item", "brush"):
		_teach()
	stir()


## Who closed the game half way up the clouds wakes on the one reached last, and on the peak while its fire is still to be kindled.
func _wake() -> void:
	var i := _clouds_done()
	if Game.lamp != "cloud" or Game.has("beacon", "cloud") or i == 0:
		return
	if not Game.has("story", "inkcloud.top"):
		player.warp(climb.below(i) + Vector3.UP * 0.2, toward(climb.below(i), CLOUDS[i] if i < CLOUDS.size() else climb.peak))
		return
	var top := place("cloud_top")
	player.warp(top + Vector3(3, 0.2, 3), toward(top + Vector3(3, 0, 3), beacons.cloud.global_position))


## A hard way that has been gone once need not be gone again.
func _remember_way() -> void:
	for k: String in WAKES:
		var l: Lamp = lamps[k]
		if Game.has("story", "inkcloud.way." + k) or not near(l.global_position, WAKES[k]) or absf(l.global_position.y - player.global_position.y) > 12.0:
			continue
		if k == "ledge" and not Game.has("hush", "ledge"):
			continue
		Game.note("story", "inkcloud.way." + k, Vector3.INF, 0)
		Game.lamp = k
		Game.store()


func _after_noted(kind: String, _what: String) -> void:
	if kind == "hush":
		_remember_way()
	_marks()


func goals() -> Array[Dictionary]:
	var out: Array[Dictionary] = [
		{text = "inkcloud.goal.lamp", at = lamps.arrival.global_position + Vector3.UP, done = func() -> bool: return Game.count("lamp") > 0},
		{text = "inkcloud.goal.dian", at = people.diandian.global_position, done = func() -> bool: return Game.has("story", "inkcloud.dian")},
		{text = "inkcloud.goal.brush", at = HAT + Vector3.UP * 0.6, done = func() -> bool: return Game.has("item", "brush")},
		{text = "inkcloud.goal.brush.back", at = people.diandian.global_position, done = func() -> bool: return Game.has("folk", "diandian")},
	]
	var g := _beacon_goal() if Game.count("beacon") < 3 else _last_goal()
	if not g.is_empty():
		g.done = func() -> bool: return false
		out.append(g)
	return out


## The nearest beacon that does not burn, but not another one at every step.
func _towards() -> String:
	var best := nearest_beacon()
	if best == "" or _heading == "" or best == chosen or Game.has("beacon", _heading):
		_heading = best
	elif best != _heading and near(beacons[best].global_position, 70.0) and not near(beacons[_heading].global_position, 110.0):
		_heading = best
	return _heading


func _beacon_goal() -> Dictionary:
	var g := _off_the_white()
	match _towards() if g.is_empty() else "":
		"mountain":
			var k := _strokes_done()
			if k >= 3:
				g = {text = "inkcloud.goal.mountain.kindle", at = beacons.mountain.global_position}
			elif not Game.has("hush", "ledge"):
				g = {text = "inkcloud.goal.mountain.hush" if near(place("mountain_a"), 45.0) else "inkcloud.goal.mountain.way", at = shade_in("ledge")}
			elif strokes[k].state == InkStroke.Is.WET:
				g = {text = "inkcloud.goal.mountain.run", at = strokes[k].point(INF) + Vector3.UP * 0.4}
			else:
				g = {text = "inkcloud.goal.mountain.start", at = strokes[k].point(1.2) + Vector3.UP * 0.2}
		"water":
			if poem.gap >= 3:
				g = {text = "inkcloud.goal.water.kindle", at = beacons.water.global_position}
			elif not Game.has("story", "inkcloud.shiju") and not near(POOL_SWIM, 40.0):
				g = {text = "inkcloud.goal.water.shiju", at = people.shiju.global_position}
			elif not near(POOL_SWIM, 34.0):
				g = {text = "inkcloud.goal.water.way", at = at(-216, 116, 1.0)}
			elif poem.held:
				g = {text = "inkcloud.goal.water.set", at = poem.foot()}
			else:
				g = {text = "inkcloud.goal.water.catch", at = POOL_SWIM + Vector3.UP}
			if poem.gap < 3 and near(POOL_SWIM, 34.0):
				g.merge({have = func() -> int: return poem.gap, most = 3})
				return g
		"cloud":
			var top: Vector3 = beacons.cloud.global_position
			if beacons.cloud.ready_to_kindle and player.global_position.y > top.y - 2.0 and near(top, 40.0):
				g = {text = "inkcloud.goal.cloud.kindle", at = top}
			elif not near(CLOUD_FOOT, 34.0) and climb.under(player.global_position) < 0 and player.global_position.y < CLOUDS[0].y:
				g = {text = "inkcloud.goal.cloud.way", at = CLOUD_FOOT}
			else:
				# in the air it stays the one that was aimed for, and wings aim for what is above them
				var up := climb.above(player.global_position.y) if Game.can("fly") else climb.wanted
				g = {text = "inkcloud.goal.cloud.climb", at = climb.top_of(up) + Vector3.UP * 1.2} if up < CLOUDS.size() else {text = "inkcloud.goal.cloud.top", at = top}
				g.merge({have = func() -> int: return climb.next, most = CLOUDS.size()})
				return g
	g.merge({have = Game.count.bind("beacon"), most = 3})
	return g


## Nothing else can be reached from the white except by boat.
func _off_the_white() -> Dictionary:
	return {text = "inkcloud.goal.blank.back", at = ferry.shore()} if near(place("blank"), 60.0) and ferry.lies != "" else {}


func _seat_by_the_water() -> Vector3:
	return place("blank") + Vector3(-4.6, 0, 3.0)


func request(who: String) -> Dictionary:
	if who != "liubai" and _off_the_white():
		return _off_the_white()
	match who:
		"diandian":
			if Game.has("story", "inkcloud.dian"):
				return back_to(who) if Game.bag.has("brush") else {text = "inkcloud.goal.brush", at = HAT + Vector3.UP * 0.6}
		"shiju":
			if Game.has("story", "inkcloud.shiju"):
				return back_to(who) if Game.bag.has("word") else {text = "inkcloud.goal.shiju.word", at = thing("word")}
		"yangui":
			if Game.has("story", "inkcloud.yangui"):
				return back_to(who) if Game.bag.has("great_brush") else {text = "inkcloud.goal.yangui.brush", at = thing("great_brush")}
		"liubai":
			if not near(place("blank"), 60.0):
				return {text = "inkcloud.goal.boat", at = ferry.shore()}
			if Game.has("story", "inkcloud.liubai"):
				return {text = "inkcloud.goal.liubai.sit", at = _seat_by_the_water()}
	return {}


## After the third beacon: the vermilion, and the dragon.
func _last_goal() -> Dictionary:
	if Game.finished():
		return {}
	var here := player.global_position
	if _awake and dragon.carries(player):
		return {}
	if _awake and dragon.lying:
		return {text = "inkcloud.goal.ride", at = dragon.seat.global_position}
	if _awake or _dotted[0] and _dotted[1]:
		return {text = "inkcloud.goal.dragon", at = place("dragon_gate")}
	if not Game.has("story", "inkcloud.cinnabar"):
		if near(place("blank"), 60.0):
			return {text = "inkcloud.goal.blank", at = people.liubai.global_position}
		return {text = "inkcloud.goal.boat", at = ferry.shore()}
	if ferry.lies != "" and (near(place("blank"), 60.0) or here.x < 130.0 and near(ferry.shore(), 160.0)):
		return {text = "inkcloud.goal.blank.boat", at = ferry.shore()}
	if not Game.has("story", "inkcloud.ramp") or not near(place("dragon_gate"), 60.0):
		return {text = "inkcloud.goal.gate", at = ramp.point(3.0) + Vector3.UP}
	var eye := 0 if not _dotted[0] else 1
	if here.y > ledge.y - 2.0 and near(ledge, 7.0):
		return {text = "inkcloud.goal.eye.%d" % eye, at = dragon.eye_at(eye), to = ledge}
	return {text = "inkcloud.goal.face", at = ledge + Vector3.UP, to = ledge}


func tick(delta: float) -> void:
	super(delta)
	paper = smoothstep(0.1, 0.5, sky.now.mid.y)       # words are ink on the pale sheet, and light when night has washed over it
	if player == null:
		return
	if not player.held and Engine.get_process_frames() % 20 == 0:
		_remember_way()
	_look_down(delta)
	var k := _strokes_done()
	if k < 3 and not strokes[k].ready_to_run and Game.has("hush", "ledge"):
		strokes[k].ready_to_run = true
	if k < 3 and strokes[k].state != InkStroke.Is.WET:
		strokes[k].place_brush(delta)
	if not Game.has("story", "inkcloud.top") and player.global_position.y > 184.0 and near(beacons.cloud.global_position, 15.0) and player.is_on_floor():
		_on_top()
	if Game.has("story", "inkcloud.cinnabar") and not Game.has("story", "inkcloud.ramp") and near(ramp.point(0.0), 22.0) and not player.held:
		_paint_ramp()
	if ferry.lies == "blank" and not player.held and player.mode != Player.Mode.RIDE and not near(place("blank"), 80.0):
		_send_ferry()                # its passenger has fallen off the paper and been carried home
	elif Game.count("beacon") >= 3 and not Game.finished() and not player.held and ferry.lies in ["south", "bridge", "water", "cloud"] \
			and player.global_position.distance_to(ferry.shore()) > 60.0 + player.global_position.distance_to(ferry.berths[_nearest_berth()][1]):
		_send_ferry()                # whoever went another way finds it at the nearest shore
	var sign_ := get_node_or_null("LooseWord") as Label3D
	if sign_ and Game.has("item", "word"):
		sign_.queue_free()


## On a chain of stones the camera looks over the hat, so that the next stone is seen behind the one underfoot. Hands go first.
## Whoever flies off goes where the camera looks: it must not draw them down.
func _look_down(delta: float) -> void:
	if dabs.on() and player.mode != Player.Mode.FLY and not player.held and player.cam._idle > 0.5:
		player.cam.pitch = lerpf(player.cam.pitch, -0.36, 1.0 - exp(-delta * 2.2))


## Somebody who slides about on a steep flank half way down has fallen too: the cloud comes up for them. Not for whoever
## climbs there, nor while they rest on a ledge.
func _watch(delta: float) -> void:
	var p := player.global_position
	var way := _carry - p
	if _carry != Vector3.INF and way.y > 1.0 and Vector2(way.x, way.z).length() < 1.6:
		# right under the place: straight up beside it, or the land would let go down here
		_carried += delta
		var out := Vector3(-way.x, 0, -way.z).limit_length(1.0) * 1.5
		player.velocity = player.velocity.lerp(out + Vector3.UP * clampf(way.y * 1.5, 3.0, 16.0), minf(1.0, delta * 3.5)) \
				+ Vector3.UP * (Player.FALL if player.velocity.y < 0.0 else Player.RISE) * delta
		sheet.puff(p)
		return
	super(delta)
	p = player.global_position
	if player.mode == Player.Mode.CLIMB:
		_climbed = true
	elif _climbed and player.is_on_floor() and _is_firm(p):
		_climbed = false
	if player.is_on_floor() and Engine.get_physics_frames() % 10 == 0:
		_aloft = _hangs_under(p)
	if _carry == Vector3.INF:
		var back := _missed()
		if back != Vector3.INF:
			_fetch(back)
	if _carry != Vector3.INF or _climbed or player.is_on_floor() and _aloft != Vector3.INF or p.y > _stood.y - 4.0 or p.y < 1.0 or p.distance_to(_hung_at) > 3.0 or _is_firm(p):
		_hung = 0.0
		_hung_at = p
		return
	_hung += delta
	if _hung > 1.6:
		_hung = 0.0
		_fetch(_landing(p))


func _fetch(to: Vector3) -> void:
	_carry = _over(to)
	_carried = 0.0
	player.held = true
	_solid_to = player.collision_mask
	player.collision_mask = 0


## Whoever falls from the same chain of stones for the third time has tried enough, and is carried to the end one had not come from.
func _over(back: Vector3) -> Vector3:
	if back != _aloft:
		return back
	for chain: Array in CHAINS:
		var stones := PackedVector3Array()
		for piece: String in chain:
			stones.append_array(land.lines[piece])
		if not Array(stones).any(func(q: Vector3) -> bool: return q.distance_squared_to(back) < 1.0):
			continue
		_missteps[chain[0]] = _missteps.get(chain[0], 0) + 1
		if _missteps[chain[0]] < 3:
			return back
		return (stones[0] if stones[0].distance_to(_stood) > stones[-1].distance_to(_stood) else stones[-1]) + Vector3.UP * 0.4
	return back


## Two pieces of a chain each, with nothing in between.
func _gaps() -> Array[Array]:
	var out: Array[Array] = []
	for chain: Array in CHAINS:
		for i in range(1, chain.size()):
			out.append([chain[i - 1], chain[i]])
	return out


## Off a cloud or off a stroke: the sea need not be waited for, and one begins again where one slipped.
func _missed() -> Vector3:
	if player.held or player.mode == Player.Mode.FLY:
		return Vector3.INF
	if not Game.has("story", "inkcloud.top"):
		var cloud := climb.missed(player)
		if cloud != Vector3.INF:
			return cloud
	if player.is_on_floor():
		return Vector3.INF
	if Game.has("story", "inkcloud.top") and not Game.has("beacon", "cloud") and _stood.y > 180.0 and player.velocity.y < -1.0 and player.global_position.y < _stood.y - 9.0 and near(_stood, 45.0):
		return _stood                    # off the peak, with the fire still to be kindled
	var k := _strokes_done()
	if k < 3 and Game.has("hush", "ledge") and (k > 0 or _stood.distance_to(FIRST[0]) < 20.0):
		var start: Vector3 = STONES[k - 1] if k > 0 else _stood
		var p := player.global_position
		var d := p - start
		if d.y < -7.0 and player.velocity.y < -12.0 and Vector2(d.x, d.z).length() < 60.0 and land.y_at(p.x, p.z) < p.y - 5.0:
			return start + Vector3.UP * 0.3
	if _aloft != Vector3.INF and player.velocity.y < -12.0 and player.global_position.y < _aloft.y - 7.0 and near(_aloft, 40.0):
		return _aloft
	return Vector3.INF


## The middle of the stroke, the stone or the arch underfoot, INF when it is the land itself.
func _hangs_under(p: Vector3) -> Vector3:
	if land.y_at(p.x, p.z) > p.y - 3.0:
		return Vector3.INF
	for s in strokes:
		if s.state != InkStroke.Is.SET:
			continue
		var i := 0.0
		while i < s.long:
			if s.point(i).distance_squared_to(p) < 5.0:
				return s.point(i) + Vector3.UP * 0.3
			i += 1.5
	for k: String in land.lines:
		var l: PackedVector3Array = land.lines[k]
		if k.begins_with("steps"):
			for q in l:
				if q.distance_squared_to(p) < 12.5:      # out to the rim of the largest
					return q + Vector3.UP * 0.4
		elif k.begins_with("arch"):
			var q := Geometry2D.get_closest_point_to_segment(Vector2(p.x, p.z), Vector2(l[0].x, l[0].z), Vector2(l[-1].x, l[-1].z))
			if q.distance_to(Vector2(p.x, p.z)) < 3.5:
				return Vector3(q.x, p.y + 0.3, q.y)
	return Vector3.INF


## When the fire on the peak burns there is nothing left to do up there: whoever falls from it is set down at its foot.
func _landing(from: Vector3) -> Vector3:
	if _stood.y > 150.0 and Game.has("beacon", "cloud"):
		return CLOUD_FOOT
	if ferry.lies == "blank" and _stood.distance_to(place("blank")) < 30.0:
		return _stood                    # the boat waits here
	if _aloft != Vector3.INF and near(Vector3(_aloft.x, from.y, _aloft.z), 60.0):
		return _aloft
	return super(from)


## A short picture of what has changed, with a line.
func _picture(from: Transform3D, to: Transform3D, seconds: float, line := "", lens := 46.0) -> void:
	player.hold(true)
	Ui.quiet(true)
	if line != "":
		Ui.poem([line] as Array[String], maxf(1.0, seconds - 2.0))
	await player.cam.shot(from, to, seconds, lens)
	player.cam.release(1.4)
	Ui.quiet(false)
	player.hold(false)


## The sign for what was unfinished stands in the sky for a while, in pale ink.
func _sign(key: String, where: Vector3, eye: Vector3, high: float) -> void:
	var l := poem._label(Text.t(key), high)
	l.modulate = Color(0.05, 0.055, 0.07, 0.0)
	l.position = where
	add_child(l)
	l.look_at(eye)
	l.rotate_object_local(Vector3.UP, PI)
	var t := create_tween()
	t.tween_property(l, "modulate:a", 0.55, 2.6)
	t.tween_interval(6.0)
	t.tween_property(l, "modulate:a", 0.0, 6.0)
	t.tween_callback(l.queue_free)


func _on_lost(i: int) -> void:
	_slips[i] += 1
	var enough := 1 if i == 2 else 2         # the long one takes pity at once
	if _slips[i] == enough:
		strokes[i].ease()
	Ui.toast("inkcloud.toast.eased" if _slips[i] == enough else "inkcloud.toast.lost")


func _on_crossed(i: int) -> void:
	Game.note("story", "inkcloud.stroke.%d" % i, player.global_position, 10)
	Sound.note("n_bell", [0, 4, 7][i], player.global_position)
	Sound.loop("boat_water", 0.0, strokes[i])
	colour(player.global_position, 20.0 + 14.0 * i, 3.0)
	if i < 2:
		Ui.toast("inkcloud.toast.short" if i == 0 else "inkcloud.toast.long")
		return
	_rest_brush()
	beacons.mountain.open()
	var eye := Vector3(66, 104, 190)
	_sign("inkcloud.mountain.sign", Vector3(-40, 150, -30), eye, 70.0)
	await _picture(view(eye, Vector3(4, 92, 118)), view(Vector3(44, 112, 186), Vector3(2, 98, 110)), 5.5, "inkcloud.bridge.1")


## Leans by the beacon of the mountain until something is to be painted again.
func _rest_brush() -> void:
	great_brush.position = at(-5.0, 97.5)
	great_brush.rotation = Vector3(0.14, 0.5, -0.10)
	great_brush.scale = Vector3.ONE * 2.1


## The way up is painted: it flies home, and does not stand in front of the face.
func _brush_leaves() -> void:
	ramp.brush = null
	var t := create_tween()
	t.tween_property(great_brush, "position", great_brush.position + Vector3(0, 60, 0), 1.6).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	t.tween_callback(_rest_brush)


func _on_placed(gap: int) -> void:
	Game.note("story", "inkcloud.word.%d" % (gap - 1), poem.foot(), 10)
	colour(poem.foot(), 14.0 + 8.0 * gap, 3.0)


func _on_poem() -> void:
	beacons.water.open()
	await _pause(1.0)
	poem.let_fish(place("pool"))
	var eye := Vector3(-208, 97.5, 132)
	_sign("inkcloud.water.sign", Vector3(-300, 160, 60), eye, 70.0)
	player.hold(true)
	Ui.quiet(true)
	player.cam.shot(view(at(-222, 113, 2.2), poem._rock.at("gap_2").origin), view(at(-219, 117, 2.6), poem._rock.at("gap_2").origin), 4.5, 44.0)
	await Ui.poem(["inkcloud.poem.whole.1", "inkcloud.poem.whole.2"] as Array[String], 3.2)
	await _picture(view(eye, place("pool")), view(eye + Vector3(8, 6, 6), Vector3(-250, 104, 100)), 5.0, "inkcloud.spring.1")


func _on_cloud(i: int) -> void:
	Game.note("story", "inkcloud.cloud.%d" % i, Vector3.INF, 5)
	if i == 0:
		Ui.toast("inkcloud.toast.cloud")


func _on_top() -> void:
	Game.note("story", "inkcloud.top", player.global_position, 20)
	beacons.cloud.open()
	var top := place("cloud_top")
	var eye := top + Vector3(26, 10, 34)
	_sign("inkcloud.cloud.sign", top + Vector3(-160, 60, -190), eye, 70.0)
	await _picture(view(eye, top + Vector3(0, 2, 0)), view(top + Vector3(40, 24, 52), top + Vector3(-4, 4, -6)), 5.5, "inkcloud.peak.1")


## ------------------------------------------------------------------ the boat

func _nearest_berth() -> String:
	var best := "south"
	var far := INF
	for k: String in ["south", "bridge", "water", "cloud"]:
		var d: float = player.global_position.distance_to(ferry.berths[k][1])
		if d < far:
			far = d
			best = k
	return best


## Where the boat lies now and where it goes.
func _send_ferry() -> void:
	if player == null:
		return
	var ready := Game.has("story", "inkcloud.cinnabar")
	if near(place("blank"), 40.0):
		ferry.lie("blank", "tortoise" if ready else "south")
	elif Game.count("beacon") >= 3:
		ferry.lie(_nearest_berth(), "tortoise" if ready else "blank")
	else:
		ferry.lie("south", "blank")


func _on_landed(_where: String) -> void:
	_send_ferry()


## ------------------------------------------------------------------ the dragon

## The brush comes flying and paints a way up to the face.
func _paint_ramp() -> void:
	Game.note("story", "inkcloud.ramp", Vector3.INF, 0)
	ramp.show()
	ramp.brush = great_brush
	ramp.place_brush(0.0)
	Ui.toast("inkcloud.toast.brush")
	var up := place("dragon_face")
	var out := (ledge - dragon.global_position)
	out.y = 0.0
	out = out.normalized()
	ramp.run(maxf(9.0, ramp.long / 5.6))
	await _picture(view(up + out * 52.0 + Vector3(0, 2, 0), up + Vector3.UP * 2.0), view(up + out * 44.0 + Vector3.UP * 8.0, up + Vector3.UP * 4.0), 6.0)


func warden() -> void:
	if _awake:
		return
	if not Game.has("story", "warden"):
		await until(func() -> bool: return Game.has("story", "inkcloud.cinnabar") and Game.has("story", "inkcloud.ramp") and near(place("dragon_gate"), 60.0))
		for eye in 2:
			if not _dotted[eye]:
				await _dot(eye)
		Game.give("cinnabar")
		Game.note("story", "warden", Vector3.INF, 0)
	_awake = true
	great = dragon
	var g := place("dragon_gate")
	var stand := at(249, -108)
	var fresh := near(ledge, 12.0)
	if fresh:
		player.hold(true)
		Ui.quiet(true)
		Sound.music("warden", 3.0)
		Sound.ambience({wind = 0.6, wind_high = 0.4}, 4.0)
	ramp.fall()
	_rest_brush()
	if fresh:
		player.cam.shot(view(g + Vector3(8, 9, 24), dragon.global_position), view(g + Vector3(6, 9, 19), dragon.global_position + Vector3.UP * 2.0), 5.0, 58.0)
		player.warp(stand, toward(stand, g))
		player.cam.shot(view(g + Vector3(8, 9, 24), dragon.global_position), view(g + Vector3(6, 9, 19), dragon.global_position + Vector3.UP * 2.0), 5.0, 58.0)
		_watch_it_come()
	await dragon.come(g, PI - 0.25)
	if fresh:
		await Ui.poem(["inkcloud.dragon.1", "inkcloud.dragon.2"] as Array[String], 3.4)
		player.cam.release(1.6)
		player.figure.gaze = Vector3.INF
		Ui.quiet(false)
		player.hold(false)
	await dragon.wait_for_rider()
	await _ride()


## The hand with the vermilion, close to the huge face.
func _dot(eye: int) -> void:
	await until(func() -> bool: return not player.held)
	var here := ledge + (dragon.eye_at(eye) - ledge) * Vector3(0.22, 0.0, 0.22)     # still on the stone
	await use_once("inkcloud.use.dot", here, "point", 3.4)
	player.hold(true)
	Ui.quiet(true)
	var at_eye := dragon.eye_at(eye)
	var out := (ledge - at_eye) * Vector3(1, 0, 1)
	var side := out.normalized().cross(Vector3.UP) * (1.0 if eye == 0 else -1.0)
	player.figure.gaze = at_eye
	player.cam.shot(player.cam.global_transform, Transform3D(Basis(), ledge + out.normalized() * 2.6 + side * 2.2 + Vector3.UP * 2.1).looking_at(at_eye), 0.8, 44.0)
	_dotted[eye] = true
	Game.note("story", "inkcloud.eye.%d" % eye, at_eye, 10)
	await _pause(0.5)
	dragon.dot(eye)
	await _pause(1.3)
	var far := ledge + out.normalized() * 34.0 + Vector3.UP * 4.0
	await player.cam.shot(view(ledge + out.normalized() * 9.0 + side * 6.0 + Vector3.UP * 3.0, at_eye), view(far, place("dragon_face") + Vector3.UP * 1.0), 2.6, 50.0)
	if eye == 0 and not _dotted[1]:
		player.cam.release(1.2)
		Ui.quiet(false)
		player.hold(false)


func _watch_it_come() -> void:
	var cam := player.cam
	await _pause(5.0)
	var g := place("dragon_gate")
	await cam.shot(view(g + Vector3(26, 6, 28), g + Vector3(-8, 14, -4)), view(g + Vector3(24, 9, 32), g + Vector3(0, 9, 0)), 6.4, 62.0)
	await cam.shot(view(g + Vector3(20, 4, 20), g + Vector3(0, 5, 2)), view(g + Vector3(15, 3.0, 17), g + Vector3(-1, 2.4, 3)), 6.0, 52.0)


## Out through the gate and over everything that has colour again, then up to the seal that is the sun, and through the paper.
func _ride() -> void:
	Ui.goal("")
	Ui.quiet(true)
	player.held = true
	Sound.music("warden", 1.0)
	var g := dragon.global_position
	var over: Array[Vector3] = [g, g + Vector3(3, 3, 16), Vector3(253, 122, -70), Vector3(262, 118, -20), Vector3(244, 104, 44), Vector3(232, 92, 104), Vector3(196, 88, 170), Vector3(140, 88, 226), Vector3(84, 96, 220),
		Vector3(46, 104, 170), Vector3(6, 108, 130), Vector3(-44, 112, 92), Vector3(-104, 118, 66), Vector3(-168, 112, 92), Vector3(-226, 104, 146), Vector3(-300, 66, 200), Vector3(-372, 30, 262), Vector3(-404, 26, 330), Vector3(-360, 34, 392), Vector3(-280, 46, 400),
		Vector3(-196, 60, 350), Vector3(-128, 84, 262), Vector3(-104, 108, 160), Vector3(-120, 132, 50), Vector3(-136, 150, -70)]
	_grown_blot(Vector3(-250, -3, 340))
	passer.come_by(deg_to_rad(-6.0), 1.0, 3600.0)       # she looks into the painting when they turn north to the peak, and is gone before the paper gives way
	dragon.carry(Warden.path(over), 52.0, true, false)
	chase(dragon, Vector3(15, 4, 13), Vector3(14, 6, 20), Vector3(0, 1, -5), Vector3(0, 2, -12), 8.0, 54.0)
	await _pause(7.8)
	await chase(dragon, Vector3(-13, 7, 20), Vector3(-9, 10, 27), Vector3(4, -4, -18), Vector3(8, -10, -30), 10.0, 60.0)
	# a while in one's own hands, until the way dips and climbs: there the long body would come over the eyes
	await own_eyes(dragon, 11.3)
	# round the new mountain, which nods to them over the dragon's back
	await chase(dragon, Vector3(18, 10, 14), Vector3(16, 14, 24), Vector3(-14, -8, -22), Vector3(-18, -4, -14), 11.7, 60.0)
	await chase(dragon, Vector3(-12, 5, 26), Vector3(-6, 9, 34), Vector3(0, 6, -20), Vector3(0, 14, -40), 10.0, 60.0)
	# round the tallest peak, wider and higher, and into the seal
	var to_sun := sky.sun
	to_sun.y = maxf(to_sun.y, 0.42)
	to_sun = to_sun.normalized()
	var pane := Pane.new(640.0, to_sun, true)
	add_child(pane)
	var gate := to_sun * 612.0
	var up: Array[Vector3] = [over[-1]]
	var peak := place("cloud_top")
	var d0 := over[-1] - peak
	var a0 := atan2(d0.x, d0.z)
	var flat := Vector3(gate.x, 0, gate.z) - Vector3(peak.x, 0, peak.z)
	# it goes round clockwise as it comes in, and leaves when it faces the sun
	var a1 := atan2(flat.x, flat.z) + 1.1
	var turn := -(fposmod(a0 - a1, TAU) + TAU)
	for i in range(1, 11):
		var k := i / 10.0
		var a := a0 + turn * k
		var r := lerpf(Vector2(d0.x, d0.z).length(), 86.0, smoothstep(0.0, 0.5, k))
		up.append(Vector3(peak.x + sin(a) * r, lerpf(over[-1].y, 226.0, k), peak.z + cos(a) * r))
	var last := up[-1]
	for i in range(1, 6):
		var k := i / 5.0
		up.append(last.lerp(gate, k) + Vector3.UP * 26.0 * sin(PI * k))
	var curve := Warden.path(up)
	var puffs := Puffs.new()
	add_child(puffs)
	puffs.along(curve, 70, 215.0)
	puffs.come(8.0)
	Sound.ambience({wind = 0.7, wind_high = 0.5}, 6.0)
	await break_out(curve, pane, [
		[Vector3(18, 8, 16), Vector3(24, 3, 18), Vector3(0, 0, -6), Vector3(0, 4, -12), 10.0, 58.0],
		[Vector3(-12, 14, 24), Vector3(-18, 22, 28), Vector3(4, -8, -10), Vector3(8, -20, -14), 11.0, 60.0],
		# the seal before them, until the paper hides it
		[Vector3(9, 5, 28), Vector3(6, -3, 36), Vector3(0, 4, -20), Vector3(0, 20, -40), 10.5, 58.0],
		[Vector3(6, -4, 36), Vector3(2, 2, 30), Vector3(0, 20, -40), Vector3(0, 6, -60), 9.6, 60.0],
	], ["inkcloud.up.1", "inkcloud.up.2"] as Array[String], "candlestar")


## The sea was short of a mountain. There is one now; it has eyes.
func _grown_blot(where: Vector3) -> void:
	if not Game.has("folk", "diandian"):
		return
	var b := put("blot", where, 0.0, 46.0, false)
	var h := put("blot_head", b.at("neck").origin, toward(where, Vector3(-404, 0, 330)), 46.0, false)
	b.rotation.y = h.rotation.y
	put("small_cloud", h.position + Vector3(0, 12.6, 0), 0.8, 7.0, false)
	colour(where, 90.0, 0.1)
	await until(func() -> bool: return dragon.global_position.distance_to(h.position) < 130.0)
	var t := h.create_tween().set_loops(6)
	t.tween_property(h, "rotation:x", -0.16, 0.9).set_trans(Tween.TRANS_SINE)
	t.tween_property(h, "rotation:x", 0.10, 0.9).set_trans(Tween.TRANS_SINE)
