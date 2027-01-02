extends World
## The mote worlds 芥子界: a small land inside a bottle, a shell, a teacup …, made up on the spot from Game.mote.seed.
##   land.gd     the shape of the land and what grows on it        moods.gd    how it looks
##   vessel.gd   the wall of the thing it lies in                  tasks/      what there is to do
## For tests and pictures Game.mote.ask may name any of: shape, mood, task, twists, folk, and a task's own choice.

const MoteLand := preload("res://worlds/mote/land.gd")
const Moods := preload("res://worlds/mote/moods.gd")
const Vessel := preload("res://worlds/mote/vessel.gd")
const Heavens := preload("res://worlds/candlestar/heavens.gd")
const Houses := preload("res://worlds/clockmoon/houses.gd")
const TASKS := {
	gather = preload("res://worlds/mote/tasks/gather.gd"), top = preload("res://worlds/mote/tasks/top.gd"),
	shades = preload("res://worlds/mote/tasks/shades.gd"), rings = preload("res://worlds/mote/tasks/rings.gd"),
	lamps = preload("res://worlds/mote/tasks/lamps.gd"), colour = preload("res://worlds/mote/tasks/colour.gd"),
	bird = preload("res://worlds/mote/tasks/bird.gd"),
}
const TWISTS: Array[String] = ["light", "wind", "night", "mist", "shades", "giant"]
const VIEWS := 8                      ## pairs of lines for the look-out
const LINES := 4                      ## lines for each kind of vessel
const THINGS: Array[String] = ["stone_lamp", "vista_stone", "fence_post", "lantern_post", "songbird", "inkcloud_step_0", "inkcloud_step_1", "inkcloud_step_2"]
const LIGHT_PULL := 9.5               ## how much of their weight things lose, m/s²

## The very small people one may meet, each with one thing to say: mote.<name>.idle.1
const FOLK := {
	sweeper = {robe = 0x6D6A5A, hat = "straw", hold = "broom", size = 0.72, age = 0.8, wrinkles = true},
	counter = {robe = 0x48566B, hat = "cap", hold = "brush", size = 0.7, age = 0.5, eyes = "narrow"},
	sleeper = {robe = 0x7C6A72, hat = "hood", size = 0.75, age = 0.6, eyes = "droop"},
	twin = {robe = 0xC2A86A, hat = "buns", size = 0.6, age = 0.0, eyes = "wide", cheeks = 0xE0A08A, cut = "short"},
	ferryman = {robe = 0x4B6157, hat = "straw", hold = "staff", size = 0.78, age = 0.9, beard = 0.4},
	painter = {robe = 0x55606A, hat = "topknot", hold = "brush", pack = "easel", size = 0.74, age = 0.5, brows = "soft"},
	widow = {robe = 0xB9B2A2, hat = "scarf", hold = "cup", size = 0.7, age = 0.7, eyes = "smile"},
	guard = {robe = 0x3C4048, hat = "wide", hold = "fan", size = 0.7, age = 0.4, brows = "stern", girth = 1.15},
}

var rng := RandomNumberGenerator.new()
var depth := 1
var kind := "bottle"
var mood_name := "pine"
var mood: Dictionary = {}
var shape := ""
var task_name := ""
var task: Node3D
var twists: Array[String] = []
var spots: Array[Vector3] = []        ## places within reach, far from each other
var vessel: Vessel
var heavens: Heavens
var next_kind := "shell"
var way_home := Vector3.INF           ## where the thread of light hangs once all is done
var rings: Rings                      ## the course of rings, if that is the task

var _look: Dictionary = {}            # the hour
var _from: World                      # the big world this one takes its colours from; never enters the tree
var _done := false
var _free := false                    # the next keepsake and the way out are there
var _inner: Keepsake                 # the next one
var _door: MeshInstance3D            # the light one can leave by at any time
var _tied := 0.0                      # seconds the traveller has been held with nothing going on
var _gust := 0.0
var _gust_way := Vector3.RIGHT


func _init() -> void:
	if Game.mote.is_empty():
		# opened by itself, by a test or for a picture
		Game.mote = {seed = 7, kind = "bottle", depth = 1, keep = "", home = "isles", lamp = "", at = [0, 0, 0, 0]}
	rng.seed = Game.mote.seed
	depth = Game.mote.depth
	kind = Game.mote.kind
	_choose()


## What the test or the picture wants, or what the seed says.
func asked(what: String, otherwise: Variant) -> Variant:
	return Game.mote.get("ask", {}).get(what, otherwise)


## Mood, shape, task and twists. Nothing of the mote before comes again at once.
func _choose() -> void:
	var seen: Array = Game.WORLDS if Game.cycle > 1 else Game.books.keys().filter(func(w: String) -> bool: return not Game.books[w].is_empty()) + [Game.mote.home]
	var before: Array = Game.mote.get("before", [])
	mood_name = asked("mood", _pick(Moods.known(seen), before))
	shape = asked("shape", _pick(MoteLand.SHAPES, before))
	task_name = asked("task", _pick(Array(TASKS.keys(), TYPE_STRING, "", null), before))
	Game.mote.before = [mood_name, shape, task_name]
	mood = Moods.ALL[mood_name]
	var may := TWISTS.filter(func(t: String) -> bool:
		return not (t == "shades" and task_name in ["colour", "shades", "rings", "gather"]) and not (t == "night" and mood.hour[1] == mood.dark[1]))
	for i in clampi(depth / 2, 0, 2):
		var t: String = may[rng.randi() % may.size()]
		may.erase(t)
		twists.append(t)
	twists.assign(asked("twists", twists))
	var kinds := Vessel.KINDS.filter(func(k: String) -> bool: return k != kind and PropData.exists(k))
	next_kind = kinds[rng.randi() % kinds.size()]


func _pick(from: Array[String], before: Array) -> String:
	var fresh := from.filter(func(s: String) -> bool: return s not in before)
	return (fresh if fresh.size() else from)[rng.randi() % (fresh if fresh.size() else from).size()]


## ------------------------------------------------------------------ how it looks

func has_sea() -> bool:
	return mood.around == "water"


func wall() -> float:
	return Vessel.WALLS[kind].line[1][0]


func palette() -> Dictionary:
	var p: Dictionary = _from.palette().duplicate()
	p.merge(mood.get("palette", {}), true)
	return p


func skins() -> Dictionary:
	var s := {ground = mood.ground}
	if mood.look == "inkcloud":
		s.grass = "inkcloud_grass"
	if mood.has("heavens"):
		s.sea = "candlestar_sea"
	return s


func turf() -> Dictionary:
	var t: Dictionary = _from.turf().duplicate()
	if mood.look == "isles":
		t.height = float(t.get("height", 0.36)) * 0.75
	if "giant" in twists:
		t.height = float(t.get("height", 0.36)) * 2.4
		t.width = float(t.get("width", 0.011)) * 1.8
	return t


func stages() -> Array[String]:
	return ["now"]


func hour(_h: String) -> Dictionary:
	return _look


func living() -> Dictionary:
	var l: Dictionary = mood.living.duplicate()
	var here := place("landmark", 9.0)
	for k: String in ["gulls", "swallows", "ink_birds"]:
		l[k + "_at"] = here
	l.paper_cranes_at = Vector3(0, 46, 0)
	l.white_moths_at = [place("open", 2.0), place("look", 2.2), place("landmark", 3.0)]
	if "wind" in twists:
		l.leaves = 0.8
	if "light" in twists:
		l.pollen = 1.0
	return l


## The hour of the mood, changed by the twists.
func _hour_now() -> Dictionary:
	var h: Array = mood.dark if "night" in twists else mood.hour
	var other: World = load("res://worlds/%s/world.gd" % h[0]).new()
	var look := other.hour(h[1])
	other.free()
	if h.size() > 2:
		look.merge(h[2], true)
	if has_sea() and mood.look != "candlestar":
		look.sea = Moods.SEA
	if "night" in twists:
		for k: String in ["amb_up", "amb_side", "amb_down", "sun_col"]:
			look[k] = look[k] * 0.5
	if "mist" in twists:
		look.haze = Vector4(look.haze.x + 0.007, look.haze.y + 0.012, maxf(look.haze.z, 9.0), look.haze.w)
	if "wind" in twists:
		look.wind = 1.0
	if look.has("ink"):
		look.gold = 0.0
	return look


## The kind of rock that hangs in the air here.
func stone() -> String:
	return mood.stone if mood.stone != "crystal" else "rock"


func prepare() -> void:
	_from = load("res://worlds/%s/world.gd" % mood.look).new()
	_look = _hour_now()
	var plan: Dictionary = mood.duplicate()
	plan.grows = mood.grows.duplicate(true)
	for list: String in plan.grows:
		plan.grows[list].props = plan.grows[list].props.filter(func(p: String) -> bool: return PropData.exists(p))
	land = MoteLand.new(rng.randi()).make(shape, plan, 1.8 if "giant" in twists else 1.0)
	mood = plan
	for i in MoteLand.SPOTS:
		if land.places.has("spot_%d" % i):
			spots.append(place("spot_%d" % i))
	for p in props():
		if PropData.exists(p):
			_keep.append(PropData.of(p))


func props() -> Array[String]:
	var out: Array[String] = THINGS.duplicate()
	out.append(mood.lamp)
	out.append("vessel_" + kind)
	for m: Array in mood.marks:
		out.append(m[0])
	for g: Dictionary in mood.grows.values():
		out.append_array(g.props)
	return out


func _exit_tree() -> void:
	if _from:
		_from.free()


func arrival() -> Transform3D:
	return Transform3D(Basis(Vector3.UP, land.places.arrival.yaw), place("arrival", 0.1))


## ------------------------------------------------------------------ what stands where

func lay() -> void:
	edge = 102.0
	roof = 74.0
	thick = 16.0
	sky.dome_radius = Vessel.RIM
	sky.water_level = 0.0 if has_sea() else -0.8
	if mood.around == "cloud":
		sky.apply()                       # tells the shaders, or the cloud lies five hundred metres down
	post.ink = _look.get("ink", 0.0)
	_ground()
	vessel = Vessel.new(kind)
	add_child(vessel)
	await breathe()
	for list: String in mood.grows:
		var g: Dictionary = mood.grows[list]
		if g.props.is_empty():
			continue
		if g.has("glows"):
			for t in land.transforms(list):
				put(g.props[0], t.origin, t.basis.get_euler().y, t.basis.get_scale().x)
		else:
			var rock: bool = g.get("on", "") == "steep" or list in ["boulder", "slab", "salt"]
			scatter.add(land, list, g.props, 320.0, -1.0 if g.has("bodiless") else g.get("solid", 0.0 if rock else -1.0), list not in ["fern", "flower", "dots", "thorn"])
		await breathe()
	_landmark()
	_people()
	task = TASKS[task_name].new()
	task.world = self
	add_child(task)
	task.lay()
	task.met.connect(_on_met)
	if task_name == "rings":
		rings = task.rings
	if "shades" in twists:
		var where := apart(2, 24.0)
		for i in where.size():
			hush.add("more_%d" % i, where[i], 11.0, 2 + mini(depth / 3, 4), depth / 3)      # a hundred deep it would be 35 in one place
	_ways_of_light()
	var back := arrival().basis * Vector3(-2.2, 0, 3.0) + place("arrival")
	_door = _way_out(land.ground(back.x, back.z), 0.0)
	await breathe()


func _ground() -> void:
	ground_mat.set_shader_parameter("u_flow", 0.0)
	ground_mat.set_shader_parameter("u_wick", Vector3(9000, 9000, 1))
	if mood.look == "inkcloud":
		InkSheet.brush(ground_mat, grass)
		add_child(InkSheet.contour())
	if mood.has("heavens"):
		heavens = Heavens.new(land)
		add_child(heavens)
		heavens.tell(ground_mat)
		heavens.tell(sea.mat)
	if mood.around == "cloud":
		var c := MeshInstance3D.new()
		c.mesh = Sea._grid(70, 120)
		c.material_override = ShaderMaterial.new()
		c.material_override.shader = load("res://shaders/mote_cloud.gdshader")
		c.material_override.set_shader_parameter("u_level", _look.get("level", 1.0))
		c.material_override.set_shader_parameter("u_wide", 250.0 if Vessel.WALLS[kind].has("square") else Vessel.RIM + 6.0)      # into the corners of a box
		c.custom_aabb = AABB(Vector3(-200, -6, -200), Vector3(400, 12, 400))
		c.sorting_offset = -4000.0        # as the sea: before all else that is clear
		c.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(c)


## What one sees first and remembers.
func _landmark() -> void:
	var there: Array = mood.marks.filter(func(m: Array) -> bool: return PropData.exists(m[0]))
	if there.is_empty():
		return
	var i: int = asked("mark", rng.randi())
	var m: Array = there[i % there.size()]
	var size: float = m[1] * (1.2 if "giant" in twists else 1.0)
	put(m[0], place("landmark", -m[2] * size), land.places.landmark.yaw, size)
	if m[0] in ["clock_house", "bell_tower"] and rooms.has(m[0]):
		Houses.furnish(rooms[m[0]])
	glimmers.trail("mark", _circle(place("landmark"), 6.6), 7, 1.0)
	_lit_from_below()


## Two lanterns where the way arrives there, and in the evening a warm light on whatever it is: seen from everywhere.
func _lit_from_below() -> void:
	var mark := place("landmark")
	var line: PackedVector3Array = land.lines.way_0
	var back := (line[maxi(line.size() - 5, 0)] - mark) * Vector3(1, 0, 1)
	for side: float in [-1.0, 1.0]:
		var at := mark + back.normalized().rotated(Vector3.UP, side * 0.32) * 8.2
		put("lantern_post", land.ground(at.x, at.z), World.toward(at, mark), 1.3, false)
	var l := OmniLight3D.new()
	l.light_color = Flame.COLOR.lerp(Color.WHITE, 0.25)
	l.light_energy = 3.2 * smoothstep(0.2, 0.9, _look.lamps)
	l.omni_range = 20.0
	l.omni_attenuation = 0.9
	l.position = mark + back.normalized() * 5.0 + Vector3.UP * 1.4
	add_child(l)


func _circle(middle: Vector3, radius: float) -> PackedVector3Array:
	var out := PackedVector3Array()
	for i in 13:
		out.append(middle + Vector3(cos(TAU * i / 13.0), 0, sin(TAU * i / 13.0)) * radius)
	return out


## A look-out, and sometimes someone very small.
func _people() -> void:
	var v := asked("view", 1 + rng.randi() % VIEWS) as int
	vista("view%d" % v, place("look"), place("landmark"))
	if rng.randf() < 0.5 and spots.size() > 9 or Game.mote.has("ask") and Game.mote.ask.has("folk"):
		var who: String = asked("folk", FOLK.keys()[rng.randi() % FOLK.size()])
		var there: Vector3 = spots.pop_back()
		folk(who, FOLK[who], there, toward(there, place("arrival")))


func _ways_of_light() -> void:
	var i := 0
	for line: String in land.lines:
		var p: PackedVector3Array = land.lines[line]
		glimmers.trail(line, p.slice(4, maxi(p.size() - 4, 5)), 16 if i == 0 else 9)
		i += 1


## A thread of light one can leave by.
func _way_out(where: Vector3, strong: float) -> MeshInstance3D:
	var n := Node3D.new()
	n.position = where
	add_child(n)
	var c := Fx.column(Color(1.0, 0.86, 0.62, 0.9), 0.45 + strong * 0.5, 120.0)
	c.set_instance_shader_parameter("i_on", 0.0)
	n.add_child(c)
	if strong > 0.0:
		Fx.fade(c, strong, 3.0)
	var ring := Fx.gleam(Color(1.0, 0.84, 0.58, 0.8), 1.4, 0.2, true)
	ring.position.y = 0.08
	n.add_child(ring)
	n.add_child(Spot.new("mote.use.out", 1.9, _leave))
	return c


## n spots one after the other, as somebody would walk them.
func trail(n: int) -> Array[Vector3]:
	var left := spots.duplicate()
	var out: Array[Vector3] = []
	var at := place("arrival")
	while out.size() < n and left.size():
		left.sort_custom(func(a: Vector3, b: Vector3) -> bool: return a.distance_squared_to(at) < b.distance_squared_to(at))
		at = left.pop_front()
		out.append(at)
	return out


## n spots far from each other and from where one arrives.
func apart(n: int, metres: float) -> Array[Vector3]:
	var out: Array[Vector3] = []
	var give := metres
	while out.size() < mini(n, spots.size()):
		for p in spots:
			if out.size() < n and p not in out and p.distance_to(place("arrival")) > minf(give, 26.0) and out.all(func(q: Vector3) -> bool: return p.distance_to(q) > give):
				out.append(p)
		give *= 0.75
	return out


## ------------------------------------------------------------------ what happens

func opens_itself(_first: bool) -> bool:
	return true


func begin(_first: bool) -> void:
	Sound.ambience(mood.air)
	_name_it()
	task.begin()
	var p := player
	p.hold(true)
	Ui.quiet(true)
	var mark := place("landmark", 5.0)
	var here := place("arrival")
	var back := (here - mark)
	back.y = 0.0
	back = back.normalized()
	var side := back.cross(Vector3.UP)
	var far := view(here + back * 7.0 + side * 6.0 + Vector3.UP * 13.0, here.lerp(mark, 0.75) + Vector3.UP * 9.0)
	# it stands beside the traveller in the picture, not behind their hat, on the side away from what there is to do
	var to: Vector3 = goal_place(current_goal()) - here
	var aside := 0.24 if to.is_finite() and back.cross(to).y < 0.0 else -0.24
	var ahead := (mark - here).rotated(Vector3.UP, aside)
	ahead.y = minf(ahead.y, Vector2(ahead.x, ahead.z).length() * 0.13)
	var near := view(here + back.rotated(Vector3.UP, aside) * 5.0 + Vector3.UP * 2.6, here + ahead)
	p.cam.shot(far, far, 0.0, 58.0)
	await Main.seen()
	Ui.place("mote.here", "mote.%s.%d" % [kind, 1 + rng.randi() % LINES])
	await p.cam.shot(far, near, 3.8, 58.0)
	p.cam.face(here + ahead, 0.1)
	Fx.fade(_door, 0.3, 4.0)
	p.cam.release(1.2)
	p.hold(false)
	Ui.quiet(false)
	tip("mote")
	for t in twists:
		await get_tree().create_timer(1.8, false).timeout
		Ui.toast("mote.twist." + t)


## "芥子界 · 第二重": the only line that is put together while playing.
func _name_it() -> void:
	const TENS := "一二三四五六七八九十"
	const WORDS: Array[String] = ["", "one", "two", "three", "four", "five", "six", "seven", "eight", "nine", "ten", "eleven", "twelve"]
	var n := str(depth)
	if depth <= 10:
		n = TENS[depth - 1]
	elif depth < 100:
		n = (TENS[depth / 10 - 1] if depth >= 20 else "") + "十" + (TENS[depth % 10 - 1] if depth % 10 else "")
	Text.all()["mote.here"] = ["芥子界 · 第%s重" % n, "A mote world, %s deep" % (WORDS[depth] if depth < WORDS.size() else str(depth))]


func goals() -> Array[Dictionary]:
	if task == null:
		return []
	var g: Dictionary = task.goal()
	g.id = task_name
	g.done = task.done
	var out: Array[Dictionary] = [g]
	if _done and _awaited():
		out.append({id = "on", text = "mote.goal.home", at = way_home + Vector3.UP if _free else Vector3.INF, done = func() -> bool: return false})
	elif _done:
		out.append({id = "on", text = "mote.goal.on", at = _inner.position + Vector3.UP if _free else Vector3.INF, done = func() -> bool: return false})
	return out


## Whether somebody outside has sent the traveller in here and wants to hear what it was like.
func _awaited() -> bool:
	var from: String = Game.mote.get("home", "")
	match from:
		"isles":
			return Game.has("story", "li", from) and not Game.has("folk", "li", from)
		"sandfall":
			return Game.mote.keep == "bottle" and Game.has("story", "sandfall.liu", from) and not Game.has("folk", "liu", from)
	return false


## Done: light runs round the wall, and the ways on appear.
func _on_met() -> void:
	if _done:
		return
	_done = true
	var p := player
	Sound.play("favour", p.global_position)
	wave(p.global_position, 5.0, 170.0)
	vessel.shine(7.0)
	Game.finish_mote(p.global_position)
	if p.is_on_floor() and not p.held:
		p.hold(true)
		Ui.quiet(true)
		var here := p.global_position
		var out := here - place("landmark")
		out.y = 0.0
		out = out.normalized() if out.length() > 6.0 else arrival().basis.z
		var from := view(here + out * 6.0 + Vector3.UP * 3.2, here + Vector3.UP * 3.0)
		var to := view(here + out * 12.0 + Vector3.UP * 8.5, here - out * 30.0 + Vector3.UP * 17.0)
		p.cam.shot(from, to, 6.0, 60.0)
		await Ui.poem(["mote.mood.%s" % mood_name], 4.4)
		_ways_on()
		await p.cam.release(1.4)
		Ui.quiet(false)
		p.hold(false)
	else:
		await get_tree().create_timer(3.0, false).timeout
		_ways_on()


## The next keepsake and the thread of light, near the landmark.
func _ways_on() -> void:
	var there := _free_place("nest")
	var k := keepsake("inner", next_kind, there, toward(there, place("landmark")) + PI, depth + 1)
	_inner = k
	k.spot.on_use = _go_deeper.bind(k)
	k.scale = Vector3.ONE * 0.05
	create_tween().tween_property(k, "scale", Vector3.ONE, 1.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	var c := Fx.column(Color(1.0, 0.72, 0.42, 0.8), 0.5, 14.0)
	c.position = there
	c.set_instance_shader_parameter("i_on", 0.5)
	add_child(c)
	Fx.burst("light", there + Vector3.UP, {size = 1.5})
	way_home = _free_place("out")
	_way_out(way_home, 1.0)
	_free = true


## This place, or one further round the landmark where nothing stands in the way. The middle of a rock is empty to a ball that asks what it
## touches: so the sky has to be open above it as well.
func _free_place(place_name: String) -> Vector3:
	var space := get_world_3d().direct_space_state
	var ask := PhysicsShapeQueryParameters3D.new()
	ask.shape = SphereShape3D.new()
	ask.shape.radius = 1.5
	ask.collision_mask = 2
	var mark := place("landmark")
	var from := place(place_name) - mark
	var turn := 1.0 if place_name == "nest" else -1.0
	for i in 14:
		var p := mark + from.rotated(Vector3.UP, turn * 0.42 * (i % 7)) * (1.0 + 0.2 * (i / 7))
		p.y = land.y_at(p.x, p.z)
		ask.transform.origin = p + Vector3.UP * 1.9
		var above := PhysicsRayQueryParameters3D.create(p + Vector3.UP * 40.0, p + Vector3.UP * 0.4, 2)
		if absf(p.y - mark.y) < 1.2 and space.intersect_shape(ask, 1).is_empty() and space.intersect_ray(above).is_empty():
			var there := way.walk(place("arrival"), p)
			if there.size() and there[-1].distance_to(p) < 2.0:
				return p
	return place(place_name)


## The same way into a keepsake as in the big worlds, then a step deeper.
func _go_deeper(k: Keepsake) -> void:
	player.hold(true)
	Ui.quiet(true)
	Sound.play("keepsake_in", k.global_position)
	var mid := k.global_position + Vector3.UP * 0.45
	var eye := player.cam.global_transform
	var close := mid + (eye.origin - mid).normalized() * 0.18
	create_tween().tween_property(post, "passing", 1.0, 1.5).set_ease(Tween.EASE_IN)
	await player.cam.shot(eye, Transform3D(Basis(), close).looking_at(mid), 1.6, 50.0)
	await Main.it.deeper(next_kind)
	_untie()                              # one is still here: no way opened


func _untie() -> void:
	post.passing = 0.0
	player.cam.release(0.6)
	player.hold(false)
	Ui.quiet(false)


func _leave() -> void:
	await Main.it.leave_mote()


## ------------------------------------------------------------------ every frame

func tick(delta: float) -> void:
	if heavens:
		heavens.follow(get_viewport().get_camera_3d().global_position)
		heavens.apply(sky.now)
	if "wind" in twists and player:
		_gust = move_toward(_gust, maxf(0.0, sin(Sky3D.clock * 0.55) * 1.6 - 0.5), delta)
	# nothing in here ties the hands for longer than a poem, or than somebody takes to read what they are told
	_tied = _tied + delta if player and player.held and Main.it and not Main.it.travelling and not Ui.verses.busy and not Ui.speech.busy() and Ui.on_paper() < 0.4 else 0.0
	if _tied > 9.0:
		_untie()


func _physics_process(delta: float) -> void:
	super(delta)
	if player == null or player.held:
		return
	if "light" in twists and player.mode == Player.Mode.AIR:
		player.velocity.y += LIGHT_PULL * delta * (0.4 if task_name == "top" and not _done else 1.0)      # not past every stone of a stair
	if "wind" in twists and _gust > 0.0:
		_gust_way = _gust_way.rotated(Vector3.UP, delta * 0.08)
		player.push(_gust_way * _gust * delta * (9.0 if player.mode in [Player.Mode.AIR, Player.Mode.GLIDE] else 14.0) * (0.35 if task_name == "top" else 1.0))
