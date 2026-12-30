extends Node3D
## Weiniang's ferry: she rows, one sits and looks. Slow, the whole length of the lake, with a few words on the way. It waits at one of
## its two landings; a small bell calls it over when it is at the other. Whoever is in a hurry closes their eyes.

signal landed(side: int)             ## 0 south, 1 north: a passenger has stepped ashore

const PACE := 8.6                     ## metres a second in the middle of the lake
const FLOOR := 0.22                   ## where the passenger's feet are; the bench is this much higher
const BENCH := 0.37
const SCULL := 2.6                    ## seconds a stroke of the long oar takes

var side := 0
var ready_to_go := true               ## lies at a landing and takes passengers
var riding := false
var who: Folk

var _world: World
var _berths: Array[Transform3D] = []
var shores_at: Array[Vector3] = []      ## where one steps out at each
var _ways: Array[Curve3D] = []        ## from the south landing to the north one, and back
var _seat: Node3D
var _oar: Sculler
var _stand := Vector3.ZERO            ## on the boat, beside the oar
var _rows := 0.0                      ## how much she is rowing, 0..1
var step_in: Spot
var calls: Array[Spot] = []
var _wake: Wake
var _yaw := 0.0
var _speed := 0.0
var _place := Vector3.ZERO
var _clock := 0.0
var _stroke := 0.0
var _moving := false
var _asleep := false                  ## the picture is closed, now the far shore may come near
var _napping := false


## berths: how the boat lies at each landing; shores: where one steps out there; way: over the lake, both ends included.
func setup(w: World, ferrywoman: Folk, berths: Array[Transform3D], shores: Array[Vector3], way: Array[Vector3]) -> void:
	_world = w
	who = ferrywoman
	_berths = berths
	shores_at = shores
	_ways.append(Warden.path(way, 0.6))
	way.reverse()
	_ways.append(Warden.path(way, 0.6))
	var boat := w.put("ferry", Vector3.ZERO)
	boat.reparent(self, false)
	_stand = boat.data.marks.stand.origin
	_oar = Sculler.new(boat.data, Prop.make("ferry_oar", false))
	add_child(_oar)
	_seat = Node3D.new()
	_seat.position = Vector3(-0.35, FLOOR, -0.6)
	add_child(_seat)
	step_in = Spot.new("ui.use.board", 3.4, board)
	step_in.position = Vector3(0, 0.6, -1.2)
	step_in.rank = 1
	add_child(step_in)
	for i in 2:
		var bell := Prop.make("bell", false) if PropData.exists("bell") else Prop.stand_in("bell")
		var post := w.put("lantern_post", shores[i] + _off(i), 0.0, 0.8, false)
		post.add_child(bell)
		bell.position = Vector3(0.0, 1.5, 0.2)
		bell.scale = Vector3.ONE * 0.5
		var s := Spot.new("celadon.use.call", 2.4, call_over)
		s.position = shores[i] + _off(i)
		w.add_child(s)
		calls.append(s)
	_wake = Wake.new()
	add_child(_wake)
	lie_at(0)


func _off(i: int) -> Vector3:
	var b := _berths[i]
	return b.basis.z * 2.6 * (1.0 if i == 0 else -1.0)


func lie_at(which: int) -> void:
	side = which
	_put(_berths[which])
	_offer()


## The boat somewhere else than at a landing: only she can use it there.
func wait_at(t: Transform3D) -> void:
	_put(t)
	ready_to_go = false
	_offer()


## She takes the empty boat along this way and ties up at the south landing.
func bring_round(points: Array[Vector3]) -> void:
	await _hop(who, func() -> Vector3: return to_global(_stand))
	who.does = "stand"
	await _go(Warden.path(points, 0.5), 0.0, 1.0, 5.2)
	ready_to_go = true
	side = 0
	_offer()


func call_over() -> void:
	Sound.note("n_bell", 5, calls[1 - side].global_position)
	Sound.note("n_bell", 7, calls[1 - side].global_position, -6.0)
	Ui.toast("celadon.toast.boat")
	ready_to_go = false
	_offer()
	var way := _ways[side]
	side = 1 - side
	var from := 1.0 - 46.0 / way.get_baked_length()
	_put(_on(way, from * way.get_baked_length()))
	await _go(way, from, 1.0, PACE * 0.8)
	ready_to_go = true
	_offer()


## The traveller sits down, she pushes off, and at the other side both are ashore again.
func board() -> void:
	var p := _world.player
	if not ready_to_go or p == null:
		return
	ready_to_go = false
	riding = true
	_offer()
	who.wants = false
	p.cam.yaw = _yaw
	var step := Node3D.new()
	_world.add_child(step)
	step.global_transform = p.global_transform
	p.ride(step)
	Sound.play("boat_creak", global_position)
	await _carry(step, func() -> Transform3D: return _seat.global_transform)
	p.ride(_seat)
	p.figure.perch = BENCH
	p.figure.shine(0.0)      # hull and roof stand between this lantern and the water
	step.queue_free()
	var far := p.cam.ride_distance
	p.cam.ride_distance = 9.0
	p.cam.pitch = -0.3
	_solid(false)
	_napping = false
	_talk_on_the_way()
	Ui.hint("celadon.use.nap")
	await _go(_ways[side], 0.0, 1.0, PACE)
	Ui.hint("")
	side = 1 - side
	p.cam.ride_distance = far
	p.figure.perch = 0.0
	p.figure.shine(1.0)
	step = Node3D.new()
	_world.add_child(step)
	step.global_transform = _seat.global_transform
	p.ride(step)
	var ashore := shores_at[side]
	await _carry(step, func() -> Transform3D: return Transform3D(Basis(Vector3.UP, World.toward(_seat.global_position, ashore)), ashore))
	p.ride(null)
	p.velocity = Vector3.ZERO
	step.queue_free()
	riding = false
	ready_to_go = true
	_solid(true)
	_offer()
	landed.emit(side)


## On the way nobody can bump into the boat or her, so that the eyes may stay behind the stern and look over the roof.
func _solid(on: bool) -> void:
	for b: CollisionObject3D in find_children("*", "CollisionObject3D", true, false) + who.find_children("*", "CollisionObject3D", true, false):
		b.collision_layer = 2 if on else 0


func _talk_on_the_way() -> void:
	var lines: Array[String] = ["celadon.weiniang.come.1", "celadon.weiniang.row.1", "celadon.weiniang.row.2", "celadon.weiniang.row.3"]
	if Game.has("story", "celadon.crossed"):
		lines = [""]                             # whatever comes to her mind
	for line in lines:
		await get_tree().create_timer(3.0 if line == lines[0] else 7.0, false).timeout
		if not riding or _napping:
			return
		if line:
			await Ui.talk(who, [line] as Array[String])
		else:
			await who.chat()
		if riding and not _napping:
			Ui.hint("celadon.use.nap")


func _offer() -> void:
	step_in.enabled = ready_to_go
	for i in 2:
		calls[i].enabled = ready_to_go and i != side


## A small hop of a node that somebody rides, to where a place is when it gets there.
func _carry(step: Node3D, to: Callable) -> void:
	var from := step.global_transform
	var t := 0.0
	while t < 1.0 and is_inside_tree():
		await World.frame(true)
		t = minf(1.0, t + get_physics_process_delta_time() / 0.7)
		var at := from.interpolate_with(to.call(), smoothstep(0.0, 1.0, t))
		at.origin.y += 2.4 * t * (1.0 - t)
		step.global_transform = at


func _hop(f: Folk, to: Callable) -> void:
	var from := f.global_position
	var t := 0.0
	while t < 1.0 and is_inside_tree():
		await World.frame(true)
		t = minf(1.0, t + get_physics_process_delta_time() / 0.8)
		f.global_position = from.lerp(to.call(), smoothstep(0.0, 1.0, t)) + Vector3.UP * 1.8 * t * (1.0 - t)


func _on(way: Curve3D, metres: float) -> Transform3D:
	var long := way.get_baked_length()
	var p := way.sample_baked(metres, true)
	var ahead := way.sample_baked(minf(metres + 4.0, long), true) - way.sample_baked(maxf(minf(metres, long - 4.0), 0.0), true)
	return Transform3D(Basis(Vector3.UP, atan2(-ahead.x, -ahead.z)), p)


## Rows along a way from one part of it to another, quicker in the middle than at the ends, and turns to lie as it should at a landing.
func _go(way: Curve3D, from: float, to: float, pace: float) -> void:
	_moving = true
	who.set_physics_process(false)
	var long := way.get_baked_length()
	var at := from * long
	var end := to * long
	var lie := _yaw
	if _berths.size() and way in _ways:
		lie = _berths[1 if way == _ways[0] else 0].basis.get_euler().y
	else:
		lie = _berths[0].basis.get_euler().y
	while at < end - 0.02 and is_inside_tree():
		await World.frame(true)
		var dt := get_physics_process_delta_time()
		if riding and Keys.hit("use") and not Ui.speech.busy() and not _napping and at < end - 50.0:
			_napping = true
			Ui.hint("")
			_nap()
		if _napping and _asleep:
			at = maxf(at, end - 40.0)
			_asleep = false
		var want := minf(pace, minf(0.8 + (at - from * long) * 0.4, 0.4 + (end - at) * 0.42))
		_speed = move_toward(_speed, want, dt * 2.0) if want > _speed else want
		at = minf(end, at + _speed * dt)
		var t := _on(way, at)
		var aim := t.basis.get_euler().y
		aim = lerp_angle(aim, lie, smoothstep(14.0, 3.0, end - at))
		var was := _yaw
		_yaw = lerp_angle(_yaw, aim, 1.0 - exp(-dt * clampf(_speed * 0.45, 0.1, 1.6)))
		if riding:
			_world.player.cam.yaw = wrapf(_world.player.cam.yaw + angle_difference(was, _yaw), -PI, PI)
		_place = t.origin
	_speed = 0.0
	_moving = false
	who.set_physics_process(true)
	who.figure.holds.assign([Vector3.INF, Vector3.INF])


func _nap() -> void:
	var t := create_tween()
	t.tween_property(_world.post, "paper", 1.0, 1.1)
	t.tween_callback(func() -> void: _asleep = true)
	t.tween_interval(0.5)
	t.tween_property(_world.post, "paper", 0.0, 1.6)


func _put(t: Transform3D) -> void:
	_place = t.origin
	_yaw = t.basis.get_euler().y
	_float()
	reset_physics_interpolation()


func _physics_process(delta: float) -> void:
	_clock += delta
	_float()
	Sound.loop("boat_water", clampf(_speed / PACE, 0.0, 1.0) * 0.6, self)
	_rows = move_toward(_rows, 1.0 if _moving else 0.0, delta * 1.5)
	if _moving:
		_stroke += delta
		if _stroke > SCULL:
			_stroke = 0.0
			Sound.play("boat_creak", global_position, -9.0)


func _exit_tree() -> void:
	Sound.loop("boat_water", 0.0, self)


func _process(delta: float) -> void:
	_wake.follow(get_global_transform_interpolated() * Vector3(0, 0, -3.6), clampf(_speed / 9.0, 0.0, 1.0), delta)


func _float() -> void:
	var y: float = _world.sea.surface(_place.x, _place.z, _world.sky.now.sea.w).x
	var her := _oar.go(_stroke / SCULL, _rows)
	var push := _oar.push
	global_transform = Transform3D(Basis(Vector3.UP, _yaw + push * 0.012) * Basis(Vector3.RIGHT, sin(_clock * 0.9) * 0.006 + 0.004 * push)
		* Basis(Vector3.BACK, sin(_clock * 1.15) * 0.012 + push * 0.018), Vector3(_place.x, y + 0.02, _place.z))
	if who and (_moving or ready_to_go):
		who.global_position = to_global(her.origin)
		if _moving:
			var turned := her.basis.get_euler().y
			who.rotation.y = lerp_angle(who.rotation.y, _yaw + turned, smoothstep(0.0, 1.0, _rows))
			who.figure.holds.assign(_oar.grips(Transform3D(Basis(Vector3.UP, who.rotation.y - _yaw), her.origin)))
			who.figure.lean = Vector2(push * 0.5, 0.25)
			who.figure.state = "walk"
			who.figure.speed = 0.0
