class_name World
extends Node3D
## One world of the nest. worlds/<id>/world.gd extends this and only says what is different about it:
##   palette() hour() stages() props() arrival()   how it looks and where one arrives
##   lay()                                          puts everything in place, with the helpers below
##   begin() goals() warden()                       what happens
## Main makes it, calls prepare() on a thread, adds it to the tree and awaits raise().

signal raised

static var current: World
static var evening := 0.0             ## how far the lamps are lit, 0..1

const EDGE := 560.0                   ## where the air thickens before the glass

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
var way: Way
var _solid: Array[Prop] = []          ## props the way has to go round
var ground_mat: ShaderMaterial
var lamps: Dictionary = {}            ## id -> Lamp
var beacons: Dictionary = {}          ## id -> Beacon
var people: Dictionary = {}           ## id -> Folk
var vistas: Dictionary = {}           ## id -> Vista
var is_raised := false

var _slice := 0
var _goal_wait := 0.0
var _keep: Array[Resource] = []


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


## Puts everything in place. May await breathe() between heavy steps.
func lay() -> void:
	pass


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
	ground_mat = ShaderMaterial.new()
	ground_mat.shader = load("res://shaders/ground.gdshader")
	terrain = Terrain.new()
	add_child(terrain)
	terrain.setup(land, ground_mat)
	await breathe(true)
	if has_sea():
		sea = Sea.new(land)
		add_child(sea)
	scatter = Scatter.new()
	add_child(scatter)
	grass = Grass.new()
	add_child(grass)
	grass.setup(land, turf())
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
	life = Life.new()
	life.world = self
	add_child(life)
	life.setup(self, living())
	await get_tree().physics_frame
	await get_tree().physics_frame
	await way.probe(get_world_3d().direct_space_state, _solid, breathe)
	_solid.clear()
	WorkerThreadPool.add_task(way.survey, false, "survey")
	Game.noted.connect(_on_noted)
	is_raised = true
	raised.emit()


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


## ------------------------------------------------------------------ every frame

func _process(delta: float) -> void:
	if not is_raised:
		return
	var cam := get_viewport().get_camera_3d()
	if cam:
		var eye := cam.global_position
		sky.follow(eye)
		terrain.follow(eye)
		grass.follow(eye)
	post.apply(sky.now)
	if player:
		var f := player.get_global_transform_interpolated().origin
		RenderingServer.global_shader_parameter_set("g_feet", Vector4(f.x, f.y, f.z, 0.95))
		_goal_wait -= delta
		if _goal_wait <= 0.0:
			_goal_wait = 0.25
			show_goal()
		if Keys.hit("guide") and not player.held:
			guide()
	tick(delta)


func _physics_process(_delta: float) -> void:
	if player == null or player.mode == Player.Mode.RIDE:
		return
	var p := player.global_position
	var r := Vector2(p.x, p.z).length()
	if r > EDGE:
		# the glass is near: the air itself leans back
		player.push(-Vector3(p.x, 0, p.z) / r * minf((r - EDGE) * 0.03, 1.2))
	if p.y < land.low - 20.0 or (not has_sea() and p.y < land.y_at(p.x, p.z) - 4.0):
		player.warp(land.ground(p.x, p.z) + Vector3.UP * 0.5, player.rotation.y)


func current_goal() -> Dictionary:
	for g in goals():
		if not g.done.call():
			return g
	return {}


func show_goal() -> void:
	var g := current_goal()
	if g.is_empty():
		Ui.goal("")
		return
	Ui.goal(g.text, goal_place(g), int(g.have.call()) if g.has("have") else 0, int(g.get("most", 0)))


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


## ------------------------------------------------------------------ hours

func stage() -> String:
	var s := stages()
	if Game.count("lamp") == 0:
		return s[0]
	return s[mini(1 + Game.count("beacon"), s.size() - 1)]


## Turns the sky to the hour the story has reached.
func to_stage(seconds := 14.0) -> void:
	sky.sweep(hour(stage()), seconds)


func _on_noted(kind: String, _id: String) -> void:
	if kind == "lamp" and Game.count("lamp") == 1:
		to_stage(20.0)
	if kind == "beacon":
		to_stage(14.0)
		if Game.count("beacon") >= 3:
			warden()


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


## Stands a prop. Quietly makes a grey box if the model does not exist yet.
func put(prop: String, where: Vector3, yaw := 0.0, size := 1.0, solid := true) -> Prop:
	if not PropData.exists(prop):
		push_warning("no prop " + prop)
		return null
	var p := Prop.make(prop, solid)
	p.position = where
	p.rotation.y = yaw
	if size != 1.0:
		p.scale = Vector3.ONE * size
	add_child(p)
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
	return p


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
	await get_tree().create_timer(0.9).timeout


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
