class_name Life
extends Node3D
## The small lives and weather around the traveller: birds, butterflies, fish, fireflies, drifting leaves, rain, snow, dust.
## A world says what it has in living(): {gulls = 14, butterflies = 20, leaves = 0.3, fireflies = 60 ...}; the hour decides what is out.
##
## Counted (how many):  gulls  swallows  songbirds  cranes_far  paper_cranes  ink_birds  butterflies  dragonflies  fireflies
##                      moths  white_moths  fish  glowing_fish  koi  crabs
## Measured (0..1):     petals  leaves  pollen  sand  ash  snow_up  mist        a number above 1 is taken as so many out of FULL
## In every world:      rain with its splashes and snow, as the sky says (now.fall); pollen against a low sun
## stars = 0.04         falling stars a second
## <kind>_at            a place (Vector3) or places (Array) to keep to, for swallows, gulls, dragonflies, moths, ink_birds ...
## <kind>_color         petal_color, leaf_color, moth_color ...
##
## All of it moves in shaders (shaders/life_*.gdshader), worked out from the clock. The script only decides four times a second who is
## out, and tells a bird that sat still when to fly.

const FULL := {petals = 40.0, leaves = 40.0, mist = 16.0, pollen = 40.0, sand = 40.0, ash = 40.0, snow_up = 40.0}
const WHOLE := AABB(Vector3(-900, -200, -900), Vector3(1800, 700, 1800))
const SHY := {gulls = 7.5, songbirds = 5.0}     ## metres one can come near before they fly

## The animals that share shaders/life_small.gdshader, in the order of its numbers.
const SMALL: PackedStringArray = ["bird", "crab", "fish", "flutter", "perch"]
## What the air can carry. n squares, box metres round the camera, the rest as in shaders/life_air.gdshader.
const AIR := {
	rain = {kind = 0, n = 1500, box = Vector3(26, 14, 26), fall = Vector3(0, -10.5, 0), wind = 3.0, grain = Vector2(0.0035, 0.006), color = Color(0.86, 0.90, 0.93)},
	snow = {kind = 1, n = 1500, box = Vector3(26, 13, 26), fall = Vector3(0, -1.0, 0), wind = 1.8, stir = 0.35, grain = Vector2(0.010, 0.026), color = Color(0.93, 0.95, 0.98)},
	snow_up = {kind = 1, n = 900, box = Vector3(24, 13, 24), fall = Vector3(0, 0.75, 0), wind = 0.9, stir = 0.5, grain = Vector2(0.010, 0.026), color = Color(0.93, 0.95, 0.98)},
	sand = {kind = 2, n = 1000, box = Vector3(28, 3.2, 28), fall = Vector3(0, 0, 0), wind = 11.0, stir = 0.05, grain = Vector2(0.004, 0.009), low = 1.0, color = Color(0.86, 0.74, 0.56)},
	ash = {kind = 3, n = 420, box = Vector3(22, 12, 22), fall = Vector3(0, -0.45, 0), wind = 1.2, stir = 0.5, grain = Vector2(0.012, 0.034), color = Color(0.42, 0.42, 0.44)},
	petals = {kind = 4, n = 300, box = Vector3(30, 11, 30), fall = Vector3(0, -0.55, 0), wind = 2.6, stir = 0.7, grain = Vector2(0.022, 0.042), color = Color(0.93, 0.87, 0.89)},
	leaves = {kind = 5, n = 240, box = Vector3(34, 12, 34), fall = Vector3(0, -0.85, 0), wind = 3.4, stir = 0.8, grain = Vector2(0.035, 0.075), color = Color(0.62, 0.56, 0.26)},
	pollen = {kind = 6, n = 360, box = Vector3(16, 7, 16), fall = Vector3(0, -0.04, 0), wind = 0.5, stir = 0.6, grain = Vector2(0.010, 0.022), color = Color(1.0, 0.95, 0.78)},
}

const FALLING: Array[String] = ["rain", "splashes", "snow", "petals", "leaves", "sand", "ash", "snow_up"]     ## nothing of this in a room
var world: World

var _what: Dictionary
var _out: Dictionary = {}                 ## kind -> how many of it are out, 0..1, as the shader has it
var _mats: Dictionary = {}                ## kind -> its material
var _nodes: Dictionary = {}               ## kind -> what is hidden while none is out
var _carried: Array[String] = []          ## kinds of AIR this world has
var _gone := 0.0                          ## seconds of full wind so far
var _wait := 0.0
var _perch: Array[MultiMesh] = []         ## sitting and flying gulls: the same birds twice
var _small: MultiMesh                     ## songbirds
var _birds: Array[Shy] = []
var _next_bird := 0
var _flocks: Array[Vector3] = []          ## where gulls circle, for their voices
var _voice := 5.0
var _jump := 9.0                          ## seconds until a fish leaps
var _leap := -1.0
var _leaper: MeshInstance3D
var _leap_at: Vector3
var _leap_way: Vector3
var _rng := RandomNumberGenerator.new()


class Shy:
	## A bird that sits somewhere until one comes near.
	var gull := false
	var i := 0                            ## in its MultiMesh
	var at := Vector3.INF
	var fled := -1.0                      ## when, on the clock of the waves
	var own := Color(-1, 0, 0, 0)


func setup(w: World, what: Dictionary) -> void:
	world = w
	_what = what
	_rng.seed = hash(w.id)
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_flying()
	_fluttering()
	_swimming()
	_crawling()
	_air()
	_decide(1.0)
	_sit()


func _process(delta: float) -> void:
	if world == null or world.sky == null:
		return
	_gone = fmod(_gone + delta * world.sky.now.wind, 5000.0)
	for k in _carried:
		if _out[k] > 0.004:
			_mats[k].set_shader_parameter("u_gone", _gone * AIR[k].wind)
	_wait -= delta
	if _wait <= 0.0:
		_wait = 0.25
		_decide(0.12)
	if world.player == null:
		return
	if not _birds.is_empty():
		_watch(_birds[_next_bird])
		_next_bird = (_next_bird + 1) % _birds.size()
	_voices(delta)
	if _leaper:
		_leaping(delta)


## How many of a kind this world has; 0 if it has none.
func _many(kind: String) -> int:
	return int(_what.get(kind, 0))


func _share(kind: String) -> float:
	var a := float(_what.get(kind, 0.0))
	return a if a <= 1.0 else minf(a / FULL[kind], 1.0)


## ------------------------------------------------------------------ who is out

## k: how far to go towards what the hour wants in one step.
func _decide(k: float) -> void:
	var n := world.sky.now
	var day := 1.0 - smoothstep(0.3, 0.9, n.lamps as float)
	var rain := clampf((n.fall as Vector2).x, 0.0, 1.0)
	var dry := 1.0 - rain
	var low: float = smoothstep(2.0, 9.0, n.sun.y as float) * smoothstep(42.0, 22.0, n.sun.y as float) * (1.0 - n.moon)
	for kind: String in _mats:
		var want := 1.0
		match kind:
			"gulls": want = maxf(day, 0.25) * (1.0 - 0.5 * rain)
			"swallows": want = maxf(day, 0.0) * (1.0 - 0.7 * rain)
			"songbirds", "crabs": want = maxf(day, 0.0) * (1.0 - 0.6 * rain)
			"perched": want = maxf(day, 0.4)
			"cranes_far": want = maxf(day, 0.0) * dry
			"butterflies": want = day * dry * (1.0 - smoothstep(0.75, 1.0, n.wind as float)) * (1.0 - n.snow)
			"dragonflies": want = day * dry
			"fireflies": want = smoothstep(0.55, 0.95, n.lamps as float) * dry * (1.0 - n.snow)
			"rain", "splashes": want = rain
			"snow": want = clampf(n.fall.y, 0.0, 1.0) * float(_what.get("snow", 1.0))
			"mist": want = _share(kind) * smoothstep(0.0022, 0.011, (n.haze as Vector4).y)
			"pollen": want = maxf(_share(kind), 0.45) * low * dry * (1.0 - n.snow)
			"petals", "leaves": want = _share(kind) * (0.45 + 0.55 * n.wind) * (1.0 - 0.6 * rain)
			"sand": want = _share(kind) * smoothstep(0.05, 0.6, n.wind as float) * dry
			"ash", "snow_up": want = _share(kind)
		var is_now: float = move_toward(_out[kind], want, k)
		if kind in FALLING:
			for node: Node3D in _nodes[kind]:
				node.visible = is_now > 0.004 and Room.within == null
		if is_now == _out[kind] and k < 1.0:
			continue
		_out[kind] = is_now
		_mats[kind].set_shader_parameter("u_out", is_now)
		for node: Node3D in _nodes[kind]:
			node.visible = is_now > 0.004 and not (Room.within and kind in FALLING)


## ------------------------------------------------------------------ making crowds

## A material of its own for this kind, known to _decide().
func _mat(kind: String, shader: String, set_to := {}, priority := 0) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/life_%s.gdshader" % ("small" if SMALL.has(shader) else shader))
	if SMALL.has(shader):
		m.set_shader_parameter("u_animal", SMALL.find(shader))
		if shader == "fish":
			m.set_shader_parameter("u_cell", 70.0)
	m.render_priority = priority
	for k: String in set_to:
		m.set_shader_parameter("u_" + k, set_to[k])
	var singular := kind.trim_suffix("s")
	var c: Variant = _what.get(singular + "_color", _what.get(kind + "_color"))
	if c is Color:
		m.set_shader_parameter("u_tint", c)
	_mats[kind] = m
	_out[kind] = 0.0
	_nodes[kind] = []
	return m


## Many of one prop, at these homes; the shader does the rest.
func _crowd(kind: String, prop: String, mat: ShaderMaterial, homes: Array[Vector3], own: Array[Color]) -> MultiMesh:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = PropData.of(prop).levels[0]
	mm.instance_count = homes.size()
	for i in homes.size():
		mm.set_instance_transform(i, Transform3D(Basis.IDENTITY, homes[i]))
		mm.set_instance_custom_data(i, own[i])
	var node := MultiMeshInstance3D.new()
	node.name = kind.to_pascal_case()
	node.multimesh = mm
	node.material_override = mat
	node.custom_aabb = WHOLE
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)
	_nodes[kind].append(node)
	return mm


## A cloud of n squares that the shader spreads round the camera.
func _squares(kind: String, n: int, mat: ShaderMaterial) -> void:
	var m := MeshInstance3D.new()
	m.name = kind.to_pascal_case()
	m.mesh = Quads.cloud(n)
	m.material_override = mat
	m.custom_aabb = WHOLE
	m.ignore_occlusion_culling = true
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(m)
	_nodes[kind].append(m)


func _chance() -> Color:
	return Color(_rng.randf(), _rng.randf(), _rng.randf(), _rng.randf())


## Where a kind keeps to: what the world says, or the first of these places it has.
func _anchors(kind: String, names: Array[String], up: float) -> Array[Vector3]:
	var out: Array[Vector3] = []
	var said: Variant = _what.get(kind + "_at")
	if said is Vector3:
		out.append(said)
	elif said is Array:
		out.assign(said)
	else:
		for n in names:
			if world.land.places.has(n):
				var p := world.place(n)
				p.y = maxf(p.y, 0.0) + up
				out.append(p)
	if out.is_empty():
		out.append(Vector3(0, maxf(world.land.y_at(0, 0), 0.0) + up, 0))
	return out


## ------------------------------------------------------------------ in the air

func _flying() -> void:
	# metres a second, width of the circle, rise and fall, how often they beat | beats a second, how wide, held up in a glide, stiff
	_flock("gulls", "gull", _many("gulls") - _many("gulls") / 3, _cliffs(), {fly = Vector4(8.5, 24, 9, 0.36), beat = Vector4(2.7, 0.62, 0.16, 0), size = 1.15})
	_flock("swallows", "swallow", _many("swallows"), _anchors("swallows", ["village", "observatory", "temple", "mill", "lighthouse"], 11.0), {fly = Vector4(12.5, 19, 9, 0.55), beat = Vector4(6.5, 0.85, 0.05, 0), size = 1.5})
	_flock("ink_birds", "ink_bird", _many("ink_birds"), _anchors("ink_birds", ["cloud_top", "mountain_b", "poem", "dragon_gate"], 16.0), {fly = Vector4(9.0, 34, 14, 0.45), beat = Vector4(1.7, 0.75, 0.22, 0), size = 1.5})
	_flock("paper_cranes", "paper_crane", _many("paper_cranes"), _anchors("paper_cranes", [], 58.0), {fly = Vector4(7.0, 150, 26, 0.3), beat = Vector4(0.8, 0.42, 0.20, 1), size = 5.0})
	_flock("cranes_far", "crane_far", _many("cranes_far"), _anchors("cranes_far", [], 125.0), {fly = Vector4(11.0, 360, 16, 0.75), beat = Vector4(0.85, 0.50, 0.14, 0), size = 1.7, line = 1.0})


func _flock(kind: String, prop: String, n: int, homes: Array[Vector3], look: Dictionary) -> void:
	if n <= 0:
		return
	var at: Array[Vector3] = []
	var own: Array[Color] = []
	for i in n:
		at.append(homes[i % homes.size()])
		var c := _chance()
		c.r = float(i) / 16.0 if look.has("line") else (i + 0.5) / n
		own.append(c)
	if kind == "gulls":
		_flocks = homes
	_crowd(kind, prop, _mat(kind, "bird", look), at, own)


## Gulls circle where rock stands over the sea: a few cliffs far from each other.
func _cliffs() -> Array[Vector3]:
	if _what.has("gulls_at") or not world.has_sea():
		return _anchors("gulls", [], 14.0)
	var some: Array[Vector3] = []
	for list: String in ["cliff", "boulder"]:
		var a: PackedFloat32Array = world.land.lists.get(list, PackedFloat32Array())
		for k in range(0, a.size(), 8):
			var shore := world.land.y_at(a[k] * 1.06, a[k + 2] * 1.06) < -0.5
			if shore and Vector2(a[k], a[k + 2]).length() < 480.0:
				some.append(Vector3(a[k], maxf(a[k + 1], 0.0) + 13.0, a[k + 2]))
		if some.size() > 4:
			break
	if some.is_empty():
		return _anchors("gulls", ["lighthouse", "jetty"], 14.0)
	var out: Array[Vector3] = _anchors("gulls", ["jetty", "lighthouse"], 13.0)
	while out.size() < 5:
		var best := some[0]
		var far := 0.0
		for p in some:
			var d := INF
			for q in out:
				d = minf(d, p.distance_to(q))
			if d > far:
				far = d
				best = p
		out.append(best)
	return out


func _fluttering() -> void:
	if _many("butterflies"):
		_spread("butterflies", "butterfly", _many("butterflies"), _mat("butterflies", "flutter", {size = 1.7, glow = 0.0}))
	for kind: String in ["moths", "white_moths"]:
		if _many(kind) == 0:
			continue
		var homes: Array[Vector3] = []
		if _what.has(kind + "_at") or world.lamps.is_empty() or world.land.places.has("moth_tree"):
			homes = _anchors(kind, ["moth_tree"], 2.2)
		else:
			for l: String in world.lamps:
				homes.append(world.lamps[l].global_position + Vector3.UP * 1.5)
		var at: Array[Vector3] = []
		var own: Array[Color] = []
		for i in _many(kind):
			at.append(homes[i % homes.size()])
			own.append(_chance())
		_crowd(kind, "moth", _mat(kind, "flutter", {size = 1.5, moth = 1.0, beats = 5.0, glow = 0.10}), at, own)
	if _many("dragonflies"):
		var here: Variant = _what.get("dragonflies_at")
		var m := _mat("dragonflies", "dart", {size = 1.5, round = 9.0 if here is Vector3 else 0.0})
		_spread("dragonflies", "dragonfly", _many("dragonflies"), m, here if here is Vector3 else Vector3.ZERO)
	if _many("fireflies"):
		_squares("fireflies", _many("fireflies"), _mat("fireflies", "firefly", {wet = 1.0 if world.has_sea() else 0.0}, 2))
	if float(_what.get("stars", 0.0)) > 0.0:
		_squares("stars", 4, _mat("stars", "star", {every = 1.0 / float(_what.stars), count = 4}, 1))


## n of them that the shader sets down in a square of land that goes with the traveller.
func _spread(kind: String, prop: String, n: int, mat: ShaderMaterial, home := Vector3.ZERO) -> void:
	var at: Array[Vector3] = []
	var own: Array[Color] = []
	for i in n:
		at.append(home)
		var c := _chance()
		c.a = (i + 0.5) / n
		own.append(c)
	_crowd(kind, prop, mat, at, own)


## ------------------------------------------------------------------ in the water and on the sand

func _swimming() -> void:
	if _many("fish"):
		_shoals("fish", _many("fish"), {size = 1.5})
		_leaper = MeshInstance3D.new()
		_leaper.mesh = Mats.dress(PropData.of("fish"))
		_leaper.visible = false
		add_child(_leaper)
	if _many("glowing_fish"):
		_shoals("glowing_fish", _many("glowing_fish"), {size = 1.3, cell = 80.0, depth = Vector4(-60, -40, -0.7, -0.45), glow = 1.1, tint = Color(0.55, 0.80, 1.0), shoal = Vector3(2.6, 7.0, 0.7)})
	if _many("koi"):
		_shoals("koi", _many("koi"), {size = 1.15, cell = 46.0, depth = Vector4(-11, -6, -0.9, -0.5), koi = 1.0, shoal = Vector3(2.4, 2.6, 0.32)})


func _shoals(kind: String, n: int, look: Dictionary) -> void:
	var shoals := maxi(1, n / (5 if kind == "koi" else 10))
	var at: Array[Vector3] = []
	var own: Array[Color] = []
	for i in n:
		at.append(Vector3.ZERO)
		var c := _chance()
		c.r = (i % shoals + 0.5) / shoals
		own.append(c)
	_crowd(kind, "koi" if kind == "koi" else "fish", _mat(kind, "fish", look), at, own)


## A fish leaps now and then, where the traveller can see it.
func _leaping(delta: float) -> void:
	if _leap >= 0.0:
		_leap += delta
		var t := _leap / 0.85
		if t >= 1.0:
			_leap = -1.0
			_leaper.visible = false
			Fx.burst("ripple", _leap_at + _leap_way * 1.3, {size = 1.4})
			Sound.play("swim", _leap_at, -6.0)
			return
		var up := 4.0 * t * (1.0 - t)
		var aim := (_leap_way + Vector3.UP * (1.0 - 2.0 * t) * 1.6).normalized()
		_leaper.global_transform = Transform3D(Basis.looking_at(aim, Vector3.UP).rotated(aim, sin(t * 9.0) * 0.5).scaled(Vector3.ONE * 2.1), _leap_at + _leap_way * 1.3 * t + Vector3.UP * (up * 0.85 - 0.1))
		return
	_jump -= delta
	if _jump > 0.0:
		return
	_jump = randf_range(7.0, 18.0)
	var p := world.player.global_position
	var a := world.player.cam.yaw + randf_range(-0.9, 0.9)
	var q := p + Vector3(-sin(a), 0, -cos(a)) * randf_range(9.0, 26.0)
	var bed := world.land.y_at(q.x, q.z)
	if bed > -1.2 or world.sea == null:
		_jump = 1.5
		return
	q.y = world.sea.surface(q.x, q.z, world.sky.now.sea.w).x
	_leap_at = q
	var b := randf() * TAU
	_leap_way = Vector3(cos(b), 0, sin(b))
	_leap = 0.0
	_leaper.visible = true
	Fx.burst("splash", q, {size = 0.7, speed = 0.5, amount = 0.5})


func _crawling() -> void:
	var n := _many("crabs")
	if n == 0:
		return
	# a few beaches, some crabs on each
	var at: Array[Vector3] = []
	var own: Array[Color] = []
	for tries in 6000:
		if at.size() >= n:
			break
		var near := at.size() % 5 != 0
		var p := at[-1] + Vector3(_rng.randf_range(-7, 7), 0, _rng.randf_range(-7, 7)) if near else Vector3(_rng.randf_range(-430, 430), 0, _rng.randf_range(-430, 430))
		if at.is_empty() and tries < 1500 and world.land.places.has("beach"):
			p = world.place("beach") + Vector3(_rng.randf_range(-30, 30), 0, _rng.randf_range(-30, 30))
		p.y = world.land.y_at(p.x, p.z)
		if p.y < 0.12 or p.y > 1.7 or world.land.mask_at(p.x, p.z).b < 0.35 or world.land.normal_at(p.x, p.z).y < 0.9:
			continue
		at.append(p)
		own.append(_chance())
	if at.is_empty():
		return
	_crowd("crabs", "crab", _mat("crabs", "crab", {size = 1.35}), at, own)


## ------------------------------------------------------------------ weather

func _air() -> void:
	var falls := Vector2.ZERO
	for s in world.stages():
		var f: Vector2 = world.hour(s).fall
		falls = falls.max(f)
	for kind: String in AIR:
		var has := _share(kind) > 0.0 if FULL.has(kind) else false
		match kind:
			"rain": has = falls.x > 0.0 or _what.has("rain")
			"snow": has = falls.y > 0.0 or _what.has("snow")
			"pollen": has = has or _what.has("butterflies")
		if not has:
			continue
		var a: Dictionary = AIR[kind]
		_squares(kind, a.n, _mat(kind, "air", {kind = a.kind, box = a.box, fall = a.fall, wind = a.wind, stir = a.get("stir", 0.0), grain = a.grain, low = a.get("low", 0.0), tint = _what.get(kind.trim_suffix("s") + "_color", a.color)}, 2))
		_carried.append(kind)
	if _mats.has("rain"):
		_squares("splashes", 420, _mat("splashes", "splash", {}, 2))
	if _share("mist") > 0.0:
		_squares("mist", int(FULL.mist), _mat("mist", "mist", {}, 1))


## ------------------------------------------------------------------ birds that sit

## Finds places to sit once everything that can be stood on is there.
func _sit() -> void:
	var gulls := _many("gulls") / 3
	var small := _many("songbirds")
	if gulls + small == 0:
		return
	await get_tree().physics_frame
	await get_tree().physics_frame
	if gulls:
		var tops := _tops(gulls)
		var own: Array[Color] = []
		for p in tops:
			own.append(Color(-1.0, 0, _rng.randf(), _rng.randf()))
		if not tops.is_empty():
			_perch.append(_crowd("perched", "gull_stand", _mat("perched", "perch", {hops = 0.0, show = 1.0, fold = 0.0, size = 1.15}), tops, own))
			var flying := _mat("perched_up", "perch", {hops = 0.0, show = 2.0, fold = 0.0, size = 1.15})
			_perch.append(_crowd("perched_up", "gull", flying, tops, own))
			for i in tops.size():
				var b := Shy.new()
				b.gull = true
				b.i = i
				b.at = tops[i]
				b.own = own[i]
				_birds.append(b)
	if small:
		var at: Array[Vector3] = []
		var own: Array[Color] = []
		for i in small:
			at.append(Vector3(0, -100, 0))
			own.append(Color(-1.0, 0, _rng.randf(), (i + 0.5) / small))
			var b := Shy.new()
			b.i = i
			b.own = own[i]
			_birds.append(b)
		_small = _crowd("songbirds", "songbird", _mat("songbirds", "perch", {hops = 1.0, size = 1.25}), at, own)
	_decide(1.0)


## The tops of posts, boats and rocks near the water, found by feeling from above.
func _tops(n: int) -> Array[Vector3]:
	var out: Array[Vector3] = []
	var space := get_world_3d().direct_space_state
	var from: Array[Vector2] = []
	for c in world.get_children():
		if c is Prop and c.position.y < 4.0:
			var file: String = c.data.resource_path.get_file().get_basename()
			if file in ["jetty", "pier_small", "sea_marker", "buoy", "wreck", "fence_post", "net_rack"]:
				var b: AABB = c.data.bounds
				for i in 14:
					var q: Vector3 = c.global_transform * Vector3(_rng.randf_range(b.position.x, b.end.x), 0, _rng.randf_range(b.position.z, b.end.z))
					from.append(Vector2(q.x, q.z))
	for p in _flocks:
		for i in 26:
			from.append(Vector2(p.x, p.z) + Vector2(_rng.randf_range(-20, 20), _rng.randf_range(-20, 20)))
	for q in from:
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(q.x, 60, q.y), Vector3(q.x, 0.4, q.y), 3))
		if hit.is_empty() or hit.normal.y < 0.86 or hit.position.y > 34.0:
			continue
		if hit.collider and not hit.collider.get_parent() is Prop and world.land.normal_at(q.x, q.y).y > 0.9:
			continue
		var alone := true
		for o in out:
			alone = alone and o.distance_to(hit.position) > 2.0
		if alone:
			out.append(hit.position)
		if out.size() >= n:
			break
	return out


## One bird a frame: has somebody come too near, or is it time to come back?
func _watch(b: Shy) -> void:
	var p := world.player.global_position
	var now := Sky3D.clock
	if b.fled >= 0.0:
		var gone := fposmod(now - b.fled, Sky3D.ROUND)
		if gone > 18.0 and (not b.gull or gone > 45.0 and b.at.distance_to(p) > 30.0):
			b.fled = -1.0
			if not b.gull:
				b.at = Vector3.INF
			_tell(b)
		return
	var d := b.at.distance_to(p) if b.at.is_finite() else INF
	if b.gull:
		if d < SHY.gulls + b.own.a * 3.0:
			_flee(b, p)
	elif d > 48.0:
		_settle(b, p)
	elif d < SHY.songbirds + b.own.a * 2.0:
		_flee(b, p)


func _flee(b: Shy, p: Vector3) -> void:
	b.fled = Sky3D.clock
	b.own.g = atan2(b.at.z - p.z, b.at.x - p.x) + randf_range(-0.5, 0.5)
	_tell(b)
	Sound.play("gull" if b.gull else "songbird", b.at, -4.0)


## A songbird that is far away comes down somewhere in the grass ahead.
func _settle(b: Shy, p: Vector3) -> void:
	var a := world.player.cam.yaw + randf_range(-1.3, 1.3)
	var q := p + Vector3(-sin(a), 0, -cos(a)) * randf_range(22.0, 42.0)
	var m := world.land.mask_at(q.x, q.z)
	var y := world.land.y_at(q.x, q.z)
	if y < 0.8 or m.g < 0.3 or world.land.normal_at(q.x, q.z).y < 0.85:
		return
	b.at = Vector3(q.x, y, q.z)
	_small.set_instance_transform(b.i, Transform3D(Basis.IDENTITY, b.at))
	_tell(b)


func _tell(b: Shy) -> void:
	b.own.r = b.fled
	if b.gull:
		for m in _perch:
			m.set_instance_custom_data(b.i, b.own)
	else:
		_small.set_instance_custom_data(b.i, b.own)


## Now and then one of them is heard.
func _voices(delta: float) -> void:
	_voice -= delta
	if _voice > 0.0:
		return
	_voice = randf_range(5.0, 14.0)
	var p := world.player.global_position
	if not _flocks.is_empty() and _out.get("gulls", 0.0) > 0.4 and randf() < 0.5:
		var best := _flocks[0]
		for f in _flocks:
			if f.distance_squared_to(p) < best.distance_squared_to(p):
				best = f
		Sound.play("gull", best + Vector3(randf_range(-20, 20), 4, randf_range(-20, 20)))
	elif _out.get("songbirds", 0.0) > 0.4:
		var b: Shy = _birds.pick_random()
		if not b.gull and b.at.is_finite():
			Sound.play("songbird", b.at)
