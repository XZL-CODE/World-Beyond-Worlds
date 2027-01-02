class_name Room
extends Node3D
## The inside of a house. World.put("house_a", ...) makes one by itself when the models of a room are there, see tools/bake/home.py:
##   house_a_door, _door_b, _door_2 ...  the leaves, hung where the house has its marks "hinge", "hinge_b", "hinge_2"
##   house_a_in                          walls, floor and furniture; drawn only while a door is open or the traveller is in there
## Marks of the room do something with E: look_1 .. says home.house_a.1, seat_1 to sit down, bed_1 to sleep, play_n_bell to ring a bell.
## Anything else a world adds: world.rooms.observatory.does("look_5", func() -> void: ...)

const NEAR := 45.0                   ## metres within which an open door shows the room
const LEFT := 24.0                   ## and how far away one is when the door falls shut again
const TAGS: Array[String] = ["", "_b", "_2", "_2_b", "_3", "_3_b"]
const USE := {look = "ui.use.look", seat = "ui.use.sit", bed = "ui.use.sleep", play = "ui.use.play"}

class Door extends Node3D:
	## One or two leaves that move together.
	signal shut
	var leaves: Array[Node3D] = []       ## each on its hinge
	var ways: Array[Transform3D] = []    ## where each goes, seen from the hinge
	var walls: Array[CollisionShape3D] = []
	var spot: Spot
	var open := false
	var far := 0.0                       ## 0 shut, 1 open
	func _process(delta: float) -> void:
		far = move_toward(far, 1.0 if open else 0.0, delta / 0.9)
		var k := smoothstep(0.0, 1.0, far)
		for i in leaves.size():
			leaves[i].transform = Transform3D(Basis(Vector3.UP, ways[i].basis.get_euler().y * k), ways[i].origin * k)
		if far == (1.0 if open else 0.0):
			set_process(false)
			if not open:
				shut.emit()

static var within: Room              ## the one the traveller is in

var id := ""
var house: Prop
var inner: Prop
var doors: Array[Door] = []
var spots: Dictionary = {}           ## mark -> Spot
var world: World
var known := false                   ## been inside before

var _sills: Array[Array] = []         ## the way from each leaf into the room: [its hinge, seen from the room, the box behind it]
var _wait := 0.0
var _deep := 0.0                     ## how far indoors the traveller is, eased; for the light and the wind


static func exists(prop: String) -> bool:
	return PropData.exists(prop + "_in")


## All models of a house, to be loaded before it is wanted.
static func parts(prop: String) -> Array[String]:
	var out: Array[String] = []
	for p: String in [prop + "_in"] + TAGS.map(func(t: String) -> String: return prop + "_door" + t):
		if PropData.exists(p):
			out.append(p)
	return out


func _init(home_id: String, of: Prop) -> void:
	id = home_id
	name = "Room"
	house = of


func _ready() -> void:
	var kind := String(house.data.resource_path.get_file().get_basename())
	inner = Prop.make(kind + "_in")
	inner.visible = false
	for m in inner.meshes:
		m.set_instance_shader_parameter("i_still", 1.0)        # neither snow nor rain nor wind
	add_child(inner)
	for i in range(0, TAGS.size(), 2):
		if PropData.exists(kind + "_door" + TAGS[i]):
			doors.append(_hang(kind, TAGS.slice(i, i + 2)))
	for mark: String in inner.data.marks:
		var what := mark.get_slice("_", 0)
		if not USE.has(what):
			continue
		var s := Spot.new(USE[what], 1.5)
		s.transform = inner.data.marks[mark]
		match what:
			"look": s.on_use = _look.bind(_words(mark.get_slice("_", 1)), s)
			"seat": s.on_use = _settle.bind(s, "sit")
			"bed": s.on_use = _settle.bind(s, "sleep")
			"play": s.on_use = _play.bind(mark.trim_prefix("play_").rstrip("0123456789").trim_suffix("_"), s)
		add_child(s)
		s.enabled = false
		spots[mark] = s
	known = Game.has("home", id)
	for d in doors:
		for i in d.leaves.size():
			_sill(d.leaves[i].get_parent(), (d.leaves[i] as Prop).data.bounds)


## In a thick wall the room ends before the door does. Who stands right behind the leaf is indoors all the same, or the room would be gone
## as soon as it is shut.
func _sill(hinge: Node3D, leaf: AABB) -> void:
	var t := inner.global_transform.affine_inverse() * hinge.global_transform
	var thin := Vector3.BACK if leaf.size.z < leaf.size.x else Vector3.RIGHT
	for side: float in [1.0, -1.0]:
		if contains(inner.global_transform * (t * (leaf.get_center() + thin * side * 1.1))):
			var box := AABB(leaf.get_center(), Vector3.ZERO).expand(leaf.get_center() + thin * side * 0.9)
			box = box.merge(AABB(leaf.position * (Vector3.ONE - thin) + leaf.get_center() * thin, leaf.size * (Vector3.ONE - thin)))
			_sills.append([t, AABB(box.position - (Vector3.ONE - thin) * 0.05, box.size + (Vector3.ONE - thin) * 0.1)])     # nor a gap between two leaves
			return


func _exit_tree() -> void:
	if within == self:                             # carried off to another world: nothing of this one is there any more to ease it out
		within = null
		Sound.indoors(0.0)
		RenderingServer.global_shader_parameter_set("g_indoors", 0.0)


## Another meaning for one of the marks.
func does(mark: String, what: Callable) -> void:
	if spots.has(mark):
		(spots[mark] as Spot).on_use = what


func _hang(kind: String, tags: Array) -> Door:
	var d := Door.new()
	add_child(d)
	var middle := Vector3.ZERO
	for t: String in tags:
		if not PropData.exists(kind + "_door" + t):
			continue
		var hinge := Node3D.new()
		hinge.transform = house.data.marks.get("hinge" + t, Transform3D())
		d.add_child(hinge)
		var leaf := Prop.make(kind + "_door" + t)
		hinge.add_child(leaf)
		d.leaves.append(leaf)
		d.ways.append(leaf.data.marks.get("open", Transform3D()))
		if leaf.body:
			leaf.body.set_meta("smooth", true)           # to be opened, not climbed
			for c in leaf.body.get_children():
				d.walls.append(c)
		var box := leaf.data.bounds
		middle += hinge.transform * Vector3(box.get_center().x, 0.0, box.get_center().z)
	d.set_process(false)
	d.shut.connect(_is_shut.bind(d))
	d.spot = Spot.new("ui.use.open", 1.9, func() -> void: _turn(d, not d.open))
	d.spot.position = middle / d.leaves.size()
	add_child(d.spot)
	return d


func _turn(d: Door, open: bool) -> void:
	if not open and _in_the_way(d):
		return
	d.open = open
	d.spot.label = "ui.use.close" if open else "ui.use.open"
	if open:
		for c in d.walls:
			c.set_deferred("disabled", true)        # an open leaf stands beside the wall and would only be in the way
	d.set_process(true)
	inner.visible = inner.visible or open
	Sound.play("door", d.spot.global_position, -4.0 if open else -7.0)


## A leaf keeps nobody out before it is shut, or it would push whoever stands beside it into the wall. Who has slipped into its way
## meanwhile finds it swinging open again.
func _is_shut(d: Door) -> void:
	if _in_the_way(d):
		_turn(d, true)
		return
	for c in d.walls:
		c.set_deferred("disabled", false)


func _in_the_way(d: Door) -> bool:
	var who := world.player if world else null
	if who == null:
		return false
	var off := d.spot.global_transform.affine_inverse() * who.global_position
	if Vector2(off.x, off.z).length() < 0.7:
		return true
	for leaf in d.leaves:                          # where it will stand once it is shut
		var at := (leaf.get_parent() as Node3D).global_transform.affine_inverse() * who.global_position + Vector3.UP * 0.7
		if (leaf as Prop).data.bounds.grow(0.32).has_point(at):
			return true
	return false


func _physics_process(delta: float) -> void:
	var who := world.player if world else null
	if who == null:
		return
	_wait -= delta
	var away := who.global_position.distance_to(global_position)
	if _wait > 0.0 and within != self:
		return
	_wait = 0.1 if away < NEAR else 0.5
	var here := away < 20.0 and contains(who.global_position + Vector3.UP * 0.7) and (within == self or _roofed(who))
	if here and within != self:
		_come_in()
	elif not here and within == self:
		_leave()
	var ajar := doors.is_empty()
	for d in doors:
		if d.open and away > LEFT:
			_turn(d, false)
		ajar = ajar or d.far > 0.0 or d.open
	inner.visible = here or (ajar and away < NEAR)
	for s: Spot in spots.values():
		s.enabled = here
	if within == self or _deep > 0.0:
		_deep = move_toward(_deep, 1.0 if here else 0.0, delta * 2.0)
	_leaves_aside(who)


## An open leaf keeps nobody out, nor the camera: where it would stand between the eye and the traveller it is not drawn.
## Nor right before an eye that is pressed so close to the traveller that it would see nothing but the leaf.
func _leaves_aside(who: Player) -> void:
	var eye := get_viewport().get_camera_3d()
	var end := who.global_position + Vector3.UP * 1.1
	if eye and Vector2(eye.global_position.x - end.x, eye.global_position.z - end.z).length() < 0.5:
		end = eye.global_position - eye.global_basis.z * 0.9
	for d in doors:
		for leaf in d.leaves:
			var hides := false
			if eye and d.far > 0.0:
				var to := leaf.global_transform.affine_inverse()
				hides = (leaf as Prop).data.bounds.grow(0.06).intersects_segment(to * eye.global_position, to * end) != null
			leaf.visible = not hides


## Whoever stands on the roof is within the box of the room as well, but has the sky above. Asked only on the way in.
func _roofed(who: Player) -> bool:
	var from := who.global_position + Vector3.UP * 1.4
	return not who._feet.cast(from, from + Vector3.UP * 16.0).is_empty()


## Whether this place on the map lies under its roof, or no more than so many metres beside it.
func covers(x: float, z: float, wider := 0.0) -> bool:
	for r in inner.data.rooms:
		var q: Vector3 = (inner.global_transform * (r.at as Transform3D)).affine_inverse() * Vector3(x, 0, z)
		var half: Vector3 = r.size * 0.5
		if r.round and Vector2(q.x, q.z).length() < half.x + wider or not r.round and absf(q.x) < half.x + wider and absf(q.z) < half.z + wider:
			return true
	return false


## In front of the first door.
func door_step() -> Vector3:
	return way_out(doors[0].spot.global_position)[-1]


## From in here to the doorstep, by the nearest door.
func way_out(from: Vector3) -> PackedVector3Array:
	var out := PackedVector3Array([from])
	var close := INF
	for d in doors:
		var at := d.spot.global_position
		var far := Vector2(at.x - from.x, at.z - from.z).length() + 4.0 * absf(at.y - from.y)       # not the one a floor above
		if far > close:
			continue
		close = far
		var off := Vector3.ZERO
		for i in 16:
			var dir := Vector3.FORWARD.rotated(Vector3.UP, i * TAU / 16.0)
			if not contains(at + dir * 1.2 + Vector3.UP * 0.7) and contains(at - dir + Vector3.UP * 0.7):
				off += dir
		out = PackedVector3Array([from, at, at + off.normalized() * 1.8])
	return out


func contains(at: Vector3) -> bool:
	for r in inner.data.rooms:
		var q: Vector3 = (inner.global_transform * (r.at as Transform3D)).affine_inverse() * at
		var half: Vector3 = r.size * 0.5
		if q.y < 0.0 or q.y > half.y * 2.0:
			continue
		if r.round and Vector2(q.x, q.z).length() < half.x or not r.round and absf(q.x) < half.x and absf(q.z) < half.z:
			return true
	for s: Array in _sills:
		if (s[1] as AABB).has_point((inner.global_transform * (s[0] as Transform3D)).affine_inverse() * at):
			return true
	return false


func _come_in() -> void:
	within = self
	Sound.indoors(1.0)
	_shade(1.0)
	if known:
		return
	known = true
	if Text.has(_words("name")):
		Ui.toast(_words("name"))
	Game.note("home", id, global_position + Vector3.UP * 1.5)


func _leave() -> void:
	within = null
	Sound.indoors(0.0)
	_shade(0.0)


## Its own words where a world has the same house twice ("home.snow_house_a_2.1"), else those of its kind ("home.snow_house_a.1").
func _words(which: String) -> String:
	var own := "home.%s.%s" % [id, which]
	return own if Text.has(own) else "home.%s.%s" % [String(house.data.resource_path.get_file().get_basename()), which]


## Less of the sky falls on whoever is in here.
func _shade(to: float) -> void:
	if world == null or not world.is_inside_tree():
		RenderingServer.global_shader_parameter_set("g_indoors", to)
		return
	var t := world.create_tween().set_parallel()
	t.tween_method(func(k: float) -> void: RenderingServer.global_shader_parameter_set("g_indoors", k), 1.0 - to, to, 0.6)
	t.tween_property(world.post, "indoors", to, 1.4)


## ------------------------------------------------------------------ what one can do in there

func _look(key: String, s: Spot) -> void:
	var who := world.player
	who.hold(true)
	_face(who, s.global_position)
	who.figure.gaze = s.global_position + Vector3.UP * 0.6
	var all: Array[String] = [key]
	for n in 3:
		if Text.has("%s.%d" % [key, n + 2]):
			all.append("%s.%d" % [key, n + 2])
	await Ui.talk(null, all)
	who.figure.gaze = Vector3.INF
	who.hold(false)


func _play(sound: String, s: Spot) -> void:
	var who := world.player
	_face(who, s.global_position)
	who.figure.play("pulse")
	Sound.play(sound, s.global_position)
	await get_tree().create_timer(0.35, false).timeout


## Sits or lies there until a key says otherwise. Whoever has slept is well again.
func _settle(s: Spot, pose: String) -> void:
	var who := world.player
	var back := who.global_transform
	who.hold(true)
	who.warp(s.global_position, s.global_rotation.y, false)
	who.set_physics_process(false)
	who.figure.position.y = 0.0
	who.figure.speed = 0.0
	who.figure.climb = 0.0
	who.figure.grounded = true
	who.figure.state = pose
	Ui.hint("ui.use.up")
	if pose == "sleep":
		Game.heal(99)
		create_tween().tween_property(world.post, "paper", 0.0, 1.6).from(0.55)
		Sound.play("wake", s.global_position, -8.0)
	await get_tree().create_timer(0.5, false).timeout
	while is_inside_tree() and not (Keys.playing() and (Keys.hit("use") or Keys.hit("jump") or Keys.move().length() > 0.5)):
		await get_tree().physics_frame
	if not is_inside_tree():
		return
	await get_tree().physics_frame                 # the key that ends it must not begin it anew, nor be a jump
	Ui.hint("")
	who.set_physics_process(true)
	who.warp(back.origin, s.global_rotation.y, false)
	who.hold(false)


func _face(who: Player, at: Vector3) -> void:
	var d := at - who.global_position
	if Vector2(d.x, d.z).length() < 0.05:
		return
	var yaw := who.rotation.y + angle_difference(who.rotation.y, atan2(-d.x, -d.z))
	create_tween().tween_property(who, "rotation:y", yaw, 0.3).set_trans(Tween.TRANS_SINE)
