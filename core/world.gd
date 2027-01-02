class_name World
extends Node3D
## One world of the nest. worlds/<id>/world.gd extends this and only says what is different about it:
##   palette() hour() stages() props() arrival()   how it looks and where one arrives
##   lay()                                          puts everything in place, with the helpers below
##   begin() goals() warden()                       what happens
## In worlds 2 to 6 world.gd is the place, and worlds/<id>/story.gd extends it with the people and what happens there.
## Main asks World.of(id) for it, calls prepare() on a thread, adds it to the tree and awaits raise().

signal raised

static var current: World
static var evening := 0.0             ## how far the lamps are lit, 0..1


var id := ""
var land: LandData
var sky: Sky3D
var post: Post
var terrain: Terrain
var sea: Sea
var scatter: Scatter
var grass: Grass
var hush: Hush
var glimmers: Glimmers
var life: Life
var beyond: Beyond
var player: Player
var great: Warden                     ## the great creature, once it has woken
var way: Way
var _solid: Array[Prop] = []          ## props the way has to go round
var ground_mat: ShaderMaterial
var lamps: Dictionary = {}            ## id -> Lamp
var beacons: Dictionary = {}          ## id -> Beacon
var people: Dictionary = {}           ## id -> Folk
var things: Dictionary = {}           ## id -> Pickup
var vistas: Dictionary = {}           ## id -> Vista
var rooms: Dictionary = {}            ## id -> Room, the houses one can enter
var peaks: Dictionary = {}            ## id -> Peak
var chosen := ""                       ## the beacon picked on the map: until it burns it is the one to go to
var bound_for := ""                    ## the one the goal points to when none was picked
var road := Road.new(self)             ## what the traveller has chosen to go to, and who waits for them
var is_raised := false
var paper := 0.0                      ## how much of this world is blank paper now: above a half, what is written over it is ink
var edge := 560.0                     ## metres from the middle where the air thickens before the glass
var roof := 460.0                     ## and metres up, for those who fly
var thick := 40.0                     ## metres further on nobody gets

const ASTRAY := 100.0
const GUIDE := 1 << 19                ## the layer of what only shows a player the way: the title looks past it

var _survey := -1                     ## the thread that reads the ways of this land
var _slice := 0
var _goal_wait := 0.0
var _astray_from := ""                ## the goal that _nearest belongs to
var _nearest := INF                   ## metres one has come up to it so far
var _astray := 0.0                    ## seconds since one last came nearer
var _patience := ASTRAY               ## seconds until the wisp is spoken of, longer every time
var _keep: Array[Resource] = []


## The world with this name, with its story if it has one. WBW_LAND=1 leaves the story out.
static func of(which: String) -> World:
	var w: World = null
	for part: String in ["story", "world"]:
		var path := "res://worlds/%s/%s.gd" % [which, part]
		if ResourceLoader.exists(path) and not (part == "story" and OS.has_environment("WBW_LAND")):
			var script: GDScript = load(path)
			if script and script.can_instantiate():
				w = script.new()
				break
			push_error("does not load: " + path)
	if w == null:
		w = World.new()
	w.id = which
	return w


## ------------------------------------------------------------------ what a world says about itself

## Colours of the ground; anything left out keeps World 1's. Linear RGB as Vector3, see PALETTE.
func palette() -> Dictionary:
	return {}


## The world's own version of an hour: Hours.make(name, {what differs}).
func hour(hour_name: String) -> Dictionary:
	return Hours.make(hour_name)


## The hours in the order the story brings them: on arrival, after the first lamp, after beacons one, two and three.
func stages() -> Array[String]:
	return ["dawn", "morning", "day", "golden", "sunset"]


## Props to load before the world opens, so nothing stutters.
func props() -> Array[String]:
	return []


## Where a new traveller stands (feet on the ground, -z is forward).
func arrival() -> Transform3D:
	return Transform3D(Basis(), land.ground(0, 0))


## Has water at y 0?
func has_sea() -> bool:
	return true


## Metres from the middle to the glass, or to whatever this world lies in. The camera of the picture mode stays inside.
func wall() -> float:
	return sky.dome_radius


## Puts everything in place. May await breathe() between heavy steps.
func lay() -> void:
	pass


## Does this world begin with a picture of its own, and show its name itself?
func opens_itself(_first: bool) -> bool:
	return false


## The traveller can move. first: never been here before.
func begin(_first: bool) -> void:
	pass


## In order; the first one that is not done is shown. {id, text, at (Vector3 or Callable), done: Callable, have: Callable, most}
func goals() -> Array[Dictionary]:
	return []


## All beacons burn: wake the great creature and carry the traveller up. Ends with Main.ascend().
func warden() -> void:
	pass


## Small lives and weather, see core/life.gd.
func living() -> Dictionary:
	return {}


## Grass, see core/grass.gd.
func turf() -> Dictionary:
	return {}


## The shaders of ground, sea and grass, where this world has its own: {ground, sea, grass}. They are chosen here and not in lay(), because
## a program that is asked for and then not used costs as much time as any other.
func skins() -> Dictionary:
	return {}


func tick(_delta: float) -> void:
	pass


## ------------------------------------------------------------------ opening

const PALETTE: Array[String] = ["rock_warm", "rock_cool", "rock_seam", "rock_mix", "grass_a", "grass_b", "straw", "path_a", "path_b", "sand_a", "sand_b", "bed_a", "bed_b"]
static var _first_palette: Dictionary = {}


## Reads files and unpacks the land. Safe on a thread.
func prepare() -> void:
	land = load("res://worlds/%s/land.res" % id)
	land.unpack()
	for p in props():
		if PropData.exists(p):
			_keep.append(PropData.of(p))
			for q in Room.parts(p):
				_keep.append(PropData.of(q))
		if ResourceLoader.exists("res://creatures/%s.gd" % p):
			_keep.append(load("res://creatures/%s.gd" % p))     # reading its thousand lines takes a tenth of a second


func raise() -> void:
	current = self
	name = id.to_pascal_case()
	if land == null:
		prepare()
	publish(land)
	_paint()
	sky = Sky3D.new()
	sky.water_level = 0.0 if has_sea() else -500.0
	add_child(sky)
	post = Post.new()
	add_child(post)
	sky.set_hour(hour(stage()))
	post.apply(sky.now)
	await breathe(true)
	var skin := skins()
	ground_mat = ShaderMaterial.new()
	ground_mat.shader = load("res://shaders/%s.gdshader" % skin.get("ground", "ground"))
	terrain = Terrain.new()
	terrain.sunk = -0.5 if has_sea() else -INF
	add_child(terrain)
	terrain.setup(land, ground_mat)
	await breathe(true)
	if has_sea():
		sea = Sea.new(land, skin.get("sea", "sea"))
		add_child(sea)
	scatter = Scatter.new()
	add_child(scatter)
	grass = Grass.new()
	add_child(grass)
	grass.setup(land, turf(), skin.get("grass", "grass"))
	hush = Hush.new()
	hush.world = self
	add_child(hush)
	glimmers = Glimmers.new()
	glimmers.world = self
	add_child(glimmers)
	beyond = Beyond.new()
	add_child(beyond)
	way = Way.new(land, has_sea())
	await lay()
	get_tree().call_group("evening", "evening", evening)      # some lamps have been changed since they were put down
	_bare_floors()
	_set_down_cradle()
	life = Life.new()
	life.world = self
	add_child(life)
	life.setup(self, living())
	await get_tree().physics_frame
	await get_tree().physics_frame
	await way.probe(get_world_3d().direct_space_state, _solid, breathe)
	_solid.clear()
	for r: Room in rooms.values():
		if r.doors.size():
			way.keep_out(r)
	# before the graphics chip's programs, if any are being made: otherwise whoever leaves this world soon would have to wait for those, see below
	_survey = WorkerThreadPool.add_task(way.survey, true, "survey")
	Game.noted.connect(_on_noted)
	is_raised = true
	raised.emit()
	_mind_rocks()


## Shows the ways round every great rock, a little in each frame.
func _mind_rocks() -> void:
	var rocks := scatter.big.duplicate()
	while rocks.size() and is_inside_tree():
		var began := Time.get_ticks_usec()
		while way.ready and rocks.size() and Time.get_ticks_usec() - began < 1500:
			way.mind(get_world_3d().direct_space_state, rocks.pop_back())
		await get_tree().process_frame


func _paint() -> void:
	if _first_palette.is_empty():
		for k in PALETTE:
			_first_palette[k] = ProjectSettings.get_setting("shader_globals/g_" + k).value
	var mine := palette()
	for k in PALETTE:
		RenderingServer.global_shader_parameter_set("g_" + k, mine.get(k, _first_palette[k]))


## Lets a frame pass if this one is already busy, so building a world never freezes the picture.
func breathe(always := false) -> void:
	var now := Time.get_ticks_msec()
	if always or now - _slice > 7:
		await get_tree().process_frame
		_slice = Time.get_ticks_msec()


## No thread may outlive the land it reads.
func _notification(what: int) -> void:
	if what == NOTIFICATION_EXIT_TREE and _survey >= 0:
		WorkerThreadPool.wait_for_task_completion(_survey)
		_survey = -1


## ------------------------------------------------------------------ every frame

func _process(delta: float) -> void:
	if not is_raised:
		return
	post.apply(sky.now)
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return                         # nobody is looking
	var eye := cam.global_position
	sky.follow(eye)
	terrain.follow(eye)
	grass.follow(eye)
	if player:
		var f := player.get_global_transform_interpolated().origin
		RenderingServer.global_shader_parameter_set("g_feet", Vector4(f.x, f.y, f.z, 0.95))
		_goal_wait -= delta
		if _goal_wait <= 0.0:
			_goal_wait = 0.25
			road.mind(0.25)
			show_goal()
			_mind_strays(0.25)
		if Keys.hit("guide") and not player.held:
			_astray = 0.0
			guide()
	tick(delta)


func _physics_process(_delta: float) -> void:
	if player == null or player.mode == Player.Mode.RIDE:
		return
	var p := player.global_position
	var r := Vector2(p.x, p.z).length()
	if r > edge:
		# the glass is near: the air itself leans back
		_lean_back(Vector3(p.x, 0, p.z) / r, r - edge)
	if p.y > roof:
		_lean_back(Vector3.UP, p.y - roof)
	if p.y < land.low - 20.0 or (not has_sea() and p.y < land.y_at(p.x, p.z) - 4.0):
		player.warp(land.ground(p.x, p.z) + Vector3.UP * 0.5, player.rotation.y)


## The further past the edge, the slower one can still go that way, however fast one has become.
func _lean_back(out: Vector3, past: float) -> void:
	var over := player.velocity.dot(out) - 40.0 * maxf(0.0, 1.0 - past / thick)
	player.push(-out * (minf(past * 0.03, 1.2) + maxf(0.0, over)))


func current_goal() -> Dictionary:
	if not Game.homing:
		var own := road.goal()
		if own:
			return own
	if Game.finished(id):
		return {text = "story.goal.out"}      # also for whoever left out some of the first steps, as one may the second time round
	if three_burn() and not may_leave():
		return road.waiting_goal()
	var all: Array = goals()
	if Game.cycle > 1 and Game.count("beacon") > 0:
		all = all.slice(-1)            # whoever flew straight to a beacon is not sent back to the first lamp
	for g in all:
		if not g.done.call():
			return g
	return {}


## ---- what it takes to get out of here

func three_burn() -> bool:
	return Game.count("beacon") >= 3


## Three fires wake what sleeps here, but it does not stir while somebody still waits for help. Whoever comes round again has done all that.
func may_leave() -> bool:
	return three_burn() and (Game.cycle > 1 or road.owed().is_empty() or Game.has("story", "free", id))


var _stirred := false


## Whoever gets on its back leaves this world: nobody does that by mistake. True when they mean it.
func set_off() -> bool:
	player.hold(true)
	player.velocity = Vector3.ZERO
	await Ui.talk(null, ["ui.leave.ask"] as Array[String])
	var go := await Ui.choose(["ui.leave.go", "ui.leave.stay"] as Array[String]) == 0
	player.hold(false)
	return go


## The great creature wakes, if everything is done for it.
func stir() -> void:
	if may_leave() and not _stirred and not Game.finished(id):
		_stirred = true
		warden()


## All of the steps at the beginning are done: from here on the traveller chooses.
func past_first_steps() -> bool:
	return goals().slice(0, -1).all(func(g: Dictionary) -> bool: return g.done.call())


## What there is to do now for this person who waits for help: {text, at, to, have, most}, {} when one should simply go and talk to them.
func request(_who: String) -> Dictionary:
	return {}


## Everybody here has been helped: somebody finds a note in the lantern's handle, left by who carried one like it long ago.
func _find_note() -> void:
	if Game.has("note", "chu") or not Text.has(id + ".note.1") or road.owed().size() > 0:
		return
	await until(_at_leisure)
	if not is_inside_tree() or Game.has("note", "chu"):
		return
	Game.note("note", "chu", Vector3.INF, 0)
	Sound.play("ui_page")
	await Ui.talk(null, [_note_from()] as Array[String] + Text.keys(id + ".note."))
	Ui.toast("ui.toast.note")


func _note_from() -> String:
	return "story.note.first" if notes() == 1 else "story.note.next"


## How many of them have been found, in all worlds.
static func notes() -> int:
	return Game.WORLDS.filter(func(w: String) -> bool: return Game.has("note", "chu", w)).size()


## Neither in a talk nor in a picture, and with both feet on something.
func _at_leisure() -> bool:
	return not is_inside_tree() or player != null and not player.held and not Ui.speech.busy() and not Ui.verses.busy and Ui.page == null and player.mode == Player.Mode.WALK and player.is_on_floor()


func show_goal() -> void:
	var g := current_goal()
	if g.is_empty():
		Ui.goal("")
		return
	Ui.goal(winged(g.text), goal_place(g), int(g.have.call()) if g.has("have") else 0, int(g.get("most", 0)), g.get("args", {}))


## What is said about the umbrella has other words for those who fly: "<key>.wings".
static func winged(key: String) -> String:
	return key + ".wings" if Game.can("fly") and Text.has(key + ".wings") else key


## Who comes no nearer to the goal for a long time is told of the wisp.
func _mind_strays(seconds: float) -> void:
	var g := current_goal()
	var at := goal_place(g)
	if not at.is_finite() or player.held:
		return
	var far := player.global_position.distance_to(at)
	if g.text != _astray_from or far < _nearest - 5.0:
		_astray_from = g.text
		_nearest = far
		_astray = 0.0
	_astray += seconds
	if _astray > _patience and far > 25.0:
		_astray = 0.0
		_patience *= 2.0
		Ui.toast("story.tip.astray", {key = Keys.cap("guide")})


## The beacons one may choose between on the map, each with what there is to do for it. None while something else comes first.
func open_beacons() -> Dictionary:
	var out := {}
	var was := chosen
	for k: String in beacons:
		if not Game.has("beacon", k):
			chosen = k
			out[k] = winged(current_goal().get("text", ""))
	chosen = was
	var all := out.values()
	return out if all.any(func(t: String) -> bool: return t != all[0]) else {}


## The traveller has picked this one on the map.
func head_for(beacon_id: String) -> void:
	lead_to("beacon", beacon_id)


## The same for anything that has a sign on the map.
func lead_to(kind: String, what: String) -> void:
	road.head_for(kind, what)
	show_goal()
	guide()


## Sends a wisp along the way to the goal.
func guide() -> void:
	var g := current_goal()
	if g.is_empty() or not Wisp.send(self, goal_end(g)):
		Ui.toast("ui.toast.no_way")


## Where the goal really is: a goal may put its mark on the way there, such as at the foot of rising air.
func goal_end(g: Dictionary) -> Vector3:
	return g.to if g.has("to") else goal_place(g)


func goal_place(g: Dictionary) -> Vector3:
	var at: Variant = g.get("at", Vector3.INF)
	return at.call() if at is Callable else at


## ------------------------------------------------------------------ this world from outside, and the one inside it

## Its colour as somebody sees it who looks into the glass. Called on a thread, before anything is built. mask: see LandData.mask.
func seen_from_above(p: Vector3, up: Vector3, mask: Color) -> Color:
	var c := _own_colours()
	if has_sea() and p.y < 0.0:
		return Color(0.20, 0.42, 0.42).lerp(Color(0.030, 0.105, 0.160), clampf(-p.y / 11.0, 0.0, 1.0))
	var rock: Color = c.rock_warm.lerp(c.rock_cool, clampf(p.y / 90.0, 0.0, 1.0))
	var green: Color = c.grass_a.lerp(c.grass_b, clampf(mask.g * 1.2, 0.0, 1.0))
	var out := green.lerp(rock, smoothstep(0.86, 0.66, up.y))
	out = out.lerp(c.sand_b, clampf(mask.b + smoothstep(1.6, 0.5, p.y) * float(has_sea()), 0.0, 1.0) * smoothstep(0.6, 0.85, up.y))
	return out.lerp(c.path_b, clampf(mask.r * 1.4, 0.0, 1.0))


var _seen_in := {}


## The colours of its ground, from its palette or as the project has them. Looked up once, for they are asked for many thousand times.
func _own_colours() -> Dictionary:
	if _seen_in.is_empty():
		var mine := palette()
		for k: String in ["rock_warm", "rock_cool", "grass_a", "grass_b", "sand_b", "path_b"]:
			var v: Variant = mine.get(k)
			if v == null:
				v = ProjectSettings.get_setting("shader_globals/g_" + k).value
			_seen_in[k] = Color(v.x, v.y, v.z) if v is Vector3 or v is Vector4 else v
	return _seen_in


## How it is drawn when somebody can hold it: its skin (shaders/<skin>.gdshader) and what that skin needs, how much taller its heights
## are drawn, squares along a side.
func small() -> Dictionary:
	return {skin = "tiny", needs = {}, tall = 1.5, grid = 300}


## What one recognises from far away: [[prop, place, yaw, size], ...]. A y of INF means on the ground. Called on a thread.
func landmarks() -> Array:
	return []


## Some of what grows here, for landmarks(): every n-th of a list, so much larger than it is.
func few(list: String, plants: Array[String], every: int, size: float) -> Array:
	var out := []
	var a: PackedFloat32Array = land.lists.get(list, PackedFloat32Array())
	for i in range(0, a.size(), 8 * every):
		out.append([plants[int(a[i + 7]) % plants.size()], Vector3(a[i], INF, a[i + 2]), a[i + 3], a[i + 4] * size])
	return out


## The world one came out of stands somewhere in this one, as a thing: {world, prop, at, yaw, size, inside = Vector3, radius}.
## inside: the middle of the little land, from the prop's origin; radius: how wide it is; ball: of the round glass it lies in, if it does.
## aside: -1 if the arrival's last picture is to stand on the traveller's other side.
## Empty where there is none.
func cradle() -> Dictionary:
	return {}


var little: Tiny                      ## the world inside the thing


func _set_down_cradle() -> void:
	var c := cradle()
	if c.is_empty():
		return
	var p := put(c.prop, c.at, c.get("yaw", 0.0), c.get("size", 1.0))
	little = Tiny.new(c.world, c.radius, c.get("ball", 0.0))
	little.position = c.at + Basis(Vector3.UP, c.get("yaw", 0.0)) * (c.inside as Vector3)
	little.rotation.y = c.get("yaw", 0.0)
	add_child(little)
	little.make()
	var s := Spot.new("ui.use.enter", c.get("reach", 3.2))
	s.position = c.at
	s.on_use = func() -> void: await Main.it.descend(c.world)
	add_child(s)


## Coming up out of the world below: the picture begins close over the little land and draws back until the traveller stands beside it.
func arrive() -> void:
	var c := cradle()
	if c.is_empty() or player == null:
		return
	var mid := little.global_position
	var r: float = c.radius
	var feet := player.global_position
	var out := (feet - mid)
	out.y = 0.0
	out = out.normalized() if out.length() > 0.1 else Vector3.BACK
	var side := out.cross(Vector3.UP)
	player.rotation.y = toward(feet, mid)
	player.cam.yaw = player.rotation.y
	player.figure.gaze = mid
	var a := Transform3D(Basis(), mid + out * r * 0.55 + Vector3.UP * r * 0.42 + side * r * 0.2).looking_at(mid - out * r * 0.35)
	var b := Transform3D(Basis(), mid + out * r * 1.7 + Vector3.UP * r * 1.0 + side * r * 0.9).looking_at(mid)
	var far := maxf(feet.distance_to(mid) * 0.8, r) + 3.4
	var d := view(feet + out * far * 0.62 + side * far * 0.62 * float(c.get("aside", 1.0)) + Vector3.UP * 1.9, feet.lerp(mid, 0.55) + Vector3.UP * 0.75)
	player.cam.shot(a, a, 0.0, 46.0)
	await Main.seen()
	await player.cam.shot(a, b, 7.0, 46.0)
	await player.cam.shot(b, d, 6.0, 46.0)
	await get_tree().create_timer(1.6, false).timeout
	player.figure.gaze = Vector3.INF


## The ring closes here, see worlds/isles/world.gd.
func homecoming() -> void:
	pass


## ------------------------------------------------------------------ hours

## Later rounds begin at another hour. The last one stays the last: what people say and what comes then belong to it.
func stage() -> String:
	var s := stages().duplicate()
	for i in (Game.cycle - 1) % maxi(s.size() - 1, 1):
		var first: String = s.pop_front()
		s.insert(s.size() - 1, first)
	if Game.count("lamp") + Game.count("beacon") == 0:
		return s[0]
	return s[mini(1 + Game.count("beacon"), s.size() - 1)]


## Turns the sky to the hour the story has reached.
func to_stage(seconds := 14.0) -> void:
	sky.sweep(hour(stage()), seconds)


func _on_noted(kind: String, what: String) -> void:
	if kind == "lamp" and lamps.has(what):
		Game.burns(lamps[what].global_position)
	elif kind == "beacon" and beacons.has(what):
		Game.burns(beacons[what].global_position)
	if kind == "lamp" and Game.count("lamp") == 1:
		to_stage(20.0)
	if kind == "beacon":
		to_stage(14.0)
		if may_leave():
			stir()
		elif three_burn():
			_still_asleep()
	elif kind == "folk":
		_helped(what)
	if kind in ["folk", "vista", "peak", "keep"]:
		Game.store.call_deferred()     # so that little is lost if the machine goes out


## The fires burn, and nothing comes: somebody is still waiting.
func _still_asleep() -> void:
	await get_tree().create_timer(3.0, false).timeout
	await until(_at_leisure)
	if is_inside_tree() and not may_leave():
		await Ui.poem(["story.asleep.1", "story.asleep.2"] as Array[String], 4.2)


func _helped(_who: String) -> void:
	if road.owed().size() > 0:
		return
	await _find_note()
	if is_inside_tree():
		await until(_at_leisure)
		stir()


## A ring of returning colour runs over the land from here.
func wave(at: Vector3, seconds := 7.0, reach := 700.0) -> void:
	var t := create_tween()
	t.tween_method(func(k: float) -> void:
		RenderingServer.global_shader_parameter_set("g_wave", Vector4(at.x, at.z, reach * k * k, 2.2 * (1.0 - k) * smoothstep(0.0, 0.04, k))), 0.0, 1.0, seconds)


## ------------------------------------------------------------------ helpers for lay()

## y of the land, or of what is written in: put things at at(x, z) or at(x, z, metres above it).
func at(x: float, z: float, up := 0.0) -> Vector3:
	return Vector3(x, land.y_at(x, z) + up, z)


func place(place_name: String, up := 0.0) -> Vector3:
	return land.places[place_name].p + Vector3.UP * up


## Stands a prop. A grey box if the model does not exist yet: all its marks are where it stands.
func put(prop: String, where: Vector3, yaw := 0.0, size := 1.0, solid := true) -> Prop:
	var p := Prop.make(prop, solid) if PropData.exists(prop) else Prop.stand_in(prop)
	p.position = where
	p.rotation.y = yaw
	if size != 1.0:
		p.scale = Vector3.ONE * size
	add_child(p)
	if solid and Room.exists(prop):
		var nth := 1
		while rooms.has(prop if nth == 1 else "%s_%d" % [prop, nth]):
			nth += 1
		var r := Room.new(prop if nth == 1 else "%s_%d" % [prop, nth], p)
		r.world = self
		rooms[r.id] = r
		p.add_child(r)
	var box := p.data.bounds.size * size
	if solid and box.y > 1.0 and maxf(box.x, box.z) > 1.8:
		_solid.append(p)
	return p


func lamp(lamp_id: String, where: Vector3, yaw := 0.0) -> Lamp:
	var l := Lamp.new(lamp_id)
	l.world = self
	l.position = where
	l.rotation.y = yaw
	add_child(l)
	lamps[lamp_id] = l
	if Game.has("lamp", lamp_id):
		l.kindle(true)
	return l


## ready: its challenge was met before this visit.
func beacon(beacon_id: String, where: Vector3, yaw := 0.0, ready := false) -> Beacon:
	var b := Beacon.new(beacon_id)
	b.world = self
	b.ready_to_kindle = ready
	b.position = where
	b.rotation.y = yaw
	add_child(b)
	beacons[beacon_id] = b
	if Game.has("beacon", beacon_id):
		b.kindle(true)
	return b


func vista(vista_id: String, where: Vector3, toward: Vector3) -> Vista:
	var v := Vista.new(vista_id)
	v.world = self
	v.position = where
	v.toward = toward
	add_child(v)
	vistas[vista_id] = v
	return v


## A high place worth the climb: a cairn with a pennant. where: the ground it stands on, so high that nobody comes there by a road.
func peak(peak_id: String, where: Vector3, yaw := 0.0, size := 1.0) -> Peak:
	var p := Peak.new(peak_id, size)
	p.world = self
	p.position = where
	p.rotation.y = yaw
	add_child(p)
	peaks[peak_id] = p
	return p


func folk(folk_id: String, look: Dictionary, where: Vector3, yaw := 0.0) -> Folk:
	var f := Folk.new(folk_id, look)
	f.world = self
	f.position = where
	f.rotation.y = yaw
	add_child(f)
	people[folk_id] = f
	return f


func updraft(where: Vector3, radius := 3.0, height := 24.0, strength := 9.0) -> Updraft:
	var u := Updraft.new(radius, height, strength)
	u.position = where
	add_child(u)
	if player == null:
		way.lift(where, height)        # part of the land, not one the traveller called up
	return u


func bounce(where: Vector3, radius := 1.2, height := 6.0, model := "") -> Bounce:
	var b := Bounce.new(radius, height, model)
	b.position = where
	add_child(b)
	return b


func pickup(pickup_id: String, item: String, model: String, where: Vector3, yaw := 0.0) -> Pickup:
	var p := Pickup.new(pickup_id, item, model)
	p.position = where
	p.rotation.y = yaw
	add_child(p)
	things[pickup_id] = p
	return p


## Where this thing lies, or INF once it has been taken.
func thing(pickup_id: String) -> Vector3:
	var p: Variant = things.get(pickup_id)
	return (p as Node3D).global_position if is_instance_valid(p) and not Game.has("item", pickup_id) else Vector3.INF


## Back to somebody who waits for what one brings.
func back_to(who: String) -> Dictionary:
	return {text = "ui.goal.back", args = {name = "@%s.%s.name" % [id, who]}, at = people[who].global_position + Vector3.UP * 0.6}


## The nearest of these places that is still worth going to, INF when there is none.
func nearest(places: Array) -> Vector3:
	var best := Vector3.INF
	for p: Vector3 in places:
		if p.is_finite() and player.global_position.distance_to(p) < player.global_position.distance_to(best):
			best = p
	return best


func keepsake(keep_id: String, model: String, where: Vector3, yaw := 0.0, depth := 1) -> Keepsake:
	var k := Keepsake.new(keep_id, model, depth)
	k.world = self
	k.position = where
	k.rotation.y = yaw
	add_child(k)
	return k


## ------------------------------------------------------------------ glimmers in rows

## n of them along a path of the land (land.lines), from..to of its length, 0..1.
func glimmers_on(line: String, n: int, from := 0.0, to := 1.0, up := 1.1) -> void:
	var p: PackedVector3Array = land.lines.get(line, PackedVector3Array())
	if p.size() < 2:
		return
	for i in n:
		var k := lerpf(from, to, (i + 0.5) / n) * (p.size() - 1)
		var q := p[int(k)].lerp(p[mini(int(k) + 1, p.size() - 1)], k - int(k))
		glimmers.add("%s_%d" % [line, i], at(q.x, q.z, up))


## n of them along a smooth curve through these points, ends included: over roofs, up cliffs, through the air.
func glimmers_along(glimmer_id: String, points: Array[Vector3], n: int) -> void:
	var c := Warden.path(points, 0.5)
	for i in n:
		glimmers.add("%s_%d" % [glimmer_id, i], c.sample_baked(c.get_baked_length() * i / maxf(n - 1, 1.0), true))


## A ring of them over the ground round a place.
func glimmers_round(glimmer_id: String, centre: Vector3, radius: float, n: int, up := 1.1) -> void:
	for i in n:
		var a := TAU * i / n
		var p := centre + Vector3(cos(a), 0, sin(a)) * radius
		glimmers.add("%s_%d" % [glimmer_id, i], Vector3(p.x, maxf(land.y_at(p.x, p.z), 0.0) + up, p.z))


## ------------------------------------------------------------------ telling the story

func _pause(seconds: float) -> void:
	await get_tree().create_timer(seconds, false).timeout


## Teaches a new ability, with its picture on the screen.
func gift(ability: String) -> void:
	if not Game.can(ability):
		Game.learn(ability)
		await Ui.ability(ability)
		if player and is_inside_tree():
			player.figure.weave(Game.threads(), true)
			Ui.toast("story.thread")


## A place to use once: waits until the traveller has pressed the key there and the hands are done.
func use_once(label: String, where: Vector3, gesture := "pick", reach := 2.4) -> void:
	var s := Spot.new(label, reach)
	s.position = where
	add_child(s)
	var done := [false]
	s.on_use = func() -> void:
		s.enabled = false
		player.figure.play(gesture)
		await _pause(0.35)
		done[0] = true
	await until(func() -> bool: return done[0])
	s.queue_free()


## The nearest beacon that does not burn yet, "" when all do.
func nearest_beacon() -> String:
	if chosen != "" and not Game.has("beacon", chosen):
		return chosen
	var far := {}
	for k: String in beacons:
		if not Game.has("beacon", k):
			far[k] = player.global_position.distance_to(beacons[k].global_position)
	bound_for = stay(bound_for, far) if far else ""
	return bound_for


## Which of several things a goal shall point to: far says how far it is to each. The nearest, but once it has pointed to one it stays with
## it until another is much nearer. What merely lies nearest changes on a winding way, and whoever followed that would turn round for ever.
static func stay(was: Variant, far: Dictionary) -> Variant:
	var best: Variant = null
	for k: Variant in far:
		if best == null or far[k] < far[best]:
			best = k
	return was if far.has(was) and far[best] > 0.6 * far[was] else best


## The end of every ride: up this curve and out through the skin of the world, just as the music breaks open in its fortieth second.
## shots: [[from, to, look_from, look_to, seconds, lens], ...] as chase() takes them; together 40 seconds or a little more.
## pane: the skin that breaks, in the tree already, or null where there is only light. lines: the poem on the way up.
func break_out(curve: Curve3D, pane: Pane, shots: Array, lines: Array[String], next: String) -> void:
	Ui.goal("")
	Ui.quiet(true)
	Sound.music("ascent", 0.6)
	great.carry(curve, 40.6, false, false)
	Ui.poem(lines, 4.5)
	_film(shots)
	await _pause(31.5)
	if pane:
		Sound.play("glass_ring" if pane.mat.get_shader_parameter("u_paper") < 0.5 else "paper")
	await _pause(8.04)
	if pane:
		await pane.shatter(0.46)
		player.cam.shake(0.8, 1.2)
	else:
		await _pause(0.46)
	await _pause(0.12)
	var about := "story.home" if next == Game.WORLDS[0] else next + ".rise"
	Main.it.ascend(next, [about + ".1", about + ".2"] as Array[String])


## For so many seconds of a ride the eyes are the traveller's own, from behind the great creature. Left alone they turn with it.
func own_eyes(on: Node3D, seconds: float, soft := 1.6) -> void:
	player.cam.yaw = on.global_basis.get_euler().y
	player.cam.pitch = -0.2
	player.held = false
	player.cam.release(soft)
	await _pause(seconds)
	player.held = true


## One picture after another round the great creature.
func _film(shots: Array) -> void:
	for s: Array in shots:
		await chase(great, s[0], s[1], s[2], s[3], s[4], s[5])


## Waits until this is true.
func until(true_now: Callable) -> void:
	while not true_now.call():
		await get_tree().process_frame


## A card that teaches one key and stays until it has been done. Each is shown once in a journey. The words are text "story.step.<id>".
func lesson(lesson_id: String, action: String, done: Callable) -> void:
	if Game.steps.has(lesson_id) or Game.steps.has("all"):
		return
	Ui.step(lesson_id, action, "story.step." + lesson_id)
	while not done.call() and not Game.steps.has("all"):
		await get_tree().process_frame
	Game.steps[lesson_id] = true
	Ui.step_done(lesson_id)
	await get_tree().create_timer(0.9, false).timeout


## One line of help at the side, once in a journey: text "story.tip.<id>".
func tip(tip_id: String, args := {}) -> void:
	if not Game.steps.has(tip_id):
		Game.steps[tip_id] = true
		Ui.toast("story.tip." + tip_id, args)


## Where to go in a silent place: the nearest shade that is left there, or its middle.
func shade_in(hush_id: String) -> Vector3:
	var q: Variant = hush.places.get(hush_id)
	if q == null:
		return Vector3.INF
	var best := Vector3(q.at.x, land.y_at(q.at.x, q.at.y) + 1.0, q.at.y)
	var close := INF
	for s: Shade in q.shades:
		var d := s.global_position.distance_to(player.global_position) if player else 0.0
		if d < close:
			close = d
			best = s.global_position
	return best


## A picture that travels with something: from and to are places of the eye seen from it (x right, y up, z behind), look is what it looks at.
## Ends after that many seconds and holds the last picture: another shot, or player.cam.release(), must follow.
func chase(on: Node3D, from: Vector3, to: Vector3, look_from: Vector3, look_to: Vector3, seconds: float, lens := 52.0) -> void:
	var cam := player.cam
	var pose := func(k: float) -> Transform3D:
		var f := on.global_basis.z
		var level := Basis(Vector3.UP, atan2(f.x, f.z))
		var eye: Vector3 = on.global_position + level * from.lerp(to, k)
		eye.y = maxf(eye.y, maxf(land.y_at(eye.x, eye.z), water_at(eye)) + 0.4)
		return Transform3D(Basis(), eye).looking_at(on.global_position + level * look_from.lerp(look_to, k))
	cam.shot(pose.call(0.0), pose.call(0.0), 0.0, lens)
	var mine := cam._take
	var t := 0.0
	while t < seconds and mine == cam._take and is_instance_valid(on):
		await get_tree().process_frame
		if not get_tree().paused:
			t += get_process_delta_time()
		if mine == cam._take:
			cam._pose = pose.call(smoothstep(0.0, 1.0, t / seconds))


## The next frame in which the world moves: it stands still while a page is open. Every loop that moves something awaits this.
static func frame(physics := false) -> void:
	var tree := Engine.get_main_loop() as SceneTree
	await (tree.physics_frame if physics else tree.process_frame)
	while tree.paused:
		await (tree.physics_frame if physics else tree.process_frame)


## Is the traveller this near?
func near(p: Vector3, metres: float) -> bool:
	return player != null and player.global_position.distance_to(p) < metres


## The turn about y with which something standing at a looks towards b.
static func toward(a: Vector3, b: Vector3) -> float:
	return atan2(a.x - b.x, a.z - b.z)


## A camera that stands here and looks there, never under the ground.
func view(eye: Vector3, look: Vector3) -> Transform3D:
	eye.y = maxf(eye.y, maxf(land.y_at(eye.x, eye.z), 0.0 if has_sea() else -INF) + 0.5)
	return Transform3D(Basis(), eye).looking_at(look)


## ------------------------------------------------------------------ asking about a place

## Height of the water here, or -INF where there is none.
func water_at(p: Vector3) -> float:
	if sea == null or land.y_at(p.x, p.z) > 1.5:
		return -INF
	return sea.surface(p.x, p.z, sky.now.sea.w).x


## What feet land on: grass path sand rock wood snow water. floor_body: what the traveller stands on, null for the land.
func footing(p: Vector3, floor_body: Object = null) -> String:
	if floor_body and floor_body != terrain.collider:
		return "wood"
	if sky.now.snow > 0.5:
		return "snow"
	var m := land.mask_at(p.x, p.z)
	if m.r > 0.45:
		return "path"
	if m.b > 0.4:
		return "sand"
	if land.normal_at(p.x, p.z).y < 0.76:
		return "rock"
	return "grass" if m.g > 0.15 else "path"


## ------------------------------------------------------------------ for shaders

static var _height: ImageTexture


## No grass grows through the floor of a house one can enter, and no twig through its walls.
func _bare_floors() -> void:
	if rooms.is_empty():
		return
	var m: Image = land.mask.duplicate()
	var n := m.get_width()
	var cell := land.span / n
	for r: Room in rooms.values():
		var a := r.house.global_transform * r.inner.data.bounds
		for j in range(int((a.position.z / land.span + 0.5) * n), int((a.end.z / land.span + 0.5) * n) + 1):
			for i in range(int((a.position.x / land.span + 0.5) * n), int((a.end.x / land.span + 0.5) * n) + 1):
				var x := ((i + 0.5) / n - 0.5) * land.span
				var z := ((j + 0.5) / n - 0.5) * land.span
				if i >= 0 and j >= 0 and i < n and j < n and r.covers(x, z, cell * 0.6):
					var c := m.get_pixel(i, j)
					m.set_pixel(i, j, Color(c.r, 0.0, c.b, c.a))
	m.generate_mipmaps()
	_mask.update(m)
	var n_moved := scatter.make_way(rooms.values(), land)
	if n_moved and OS.has_feature("editor"):
		print("%d plants stepped back from the houses" % n_moved)


static var _mask: ImageTexture
static var _hush: ImageTexture


## Hands a land's height and cover to the shaders.
static func publish(l: LandData) -> void:
	var h: Image = l.height.duplicate()
	if h.generate_mipmaps() != OK:
		push_warning("no mipmaps for heights")
	var g := RenderingServer.global_shader_parameter_set
	_height = ImageTexture.create_from_image(h)
	var m: Image = l.mask.duplicate()
	m.generate_mipmaps()
	_mask = ImageTexture.create_from_image(m)
	_hush = ImageTexture.create_from_image(Image.create(4, 4, false, Image.FORMAT_L8))
	g.call("g_height", _height)
	g.call("g_mask", _mask)
	g.call("g_hush", _hush)
	g.call("g_land", Vector4(l.span, l.size, l.low, l.high - l.low))
	g.call("g_wave", Vector4.ZERO)
