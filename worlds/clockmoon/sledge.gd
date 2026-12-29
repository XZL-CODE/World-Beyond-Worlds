extends Node3D
## Aqiao's sledge, from the ridge down to the lake: steer left and right through the rings, with the dog running ahead.
## At the bottom the dog pulls it up again, so it can be done as often as one likes.

signal set_off
signal arrived(rings: int)

const HALF := 5.0                    ## metres to either side of the line
const SLOW := 6.0
const FAST := 13.5
const AHEAD := 8.0                   ## metres the dog keeps in front
const GATES := 9

var riding := false
var ready_to_go := false             ## its runners are free
var spot: Spot
var back: Spot                       ## at the lake: up again
var rings: Rings
var taken := 0                       ## rings of this run

var _world: World
var _line := Curve3D.new()
var _long := 0.0
var _sledge: Prop
var _seat: Node3D
var _dog: Node3D
var _dog_rig: Node3D
var _far := 0.0                      ## metres along the line
var _speed := 0.0
var _side := 0.0                     ## metres to the right of it
var _drift := 0.0
var _yaw := 0.0
var _tilt := Basis.IDENTITY
var _air := 0.0
var _y := 0.0
var _fall := 0.0
var _time := 0.0
var _spray := 0.0


func setup(w: World, free: bool) -> void:
	_world = w
	ready_to_go = free
	var line: PackedVector3Array = w.land.lines.sledge
	var points: Array[Vector3] = []
	for i in range(0, line.size(), 2):
		points.append(line[i])
	points.append(line[line.size() - 1])
	_line = Warden.path(points, 0.5)
	_long = _line.get_baked_length()
	_sledge = Prop.make("sledge", false) if PropData.exists("sledge") else Prop.stand_in("sledge")
	add_child(_sledge)
	_seat = Node3D.new()
	_sledge.add_child(_seat)
	if _sledge.data.marks.has("seat"):
		_seat.position = (_sledge.data.marks.seat as Transform3D).origin
	_dog = Node3D.new()
	add_child(_dog)
	_dog_rig = Node3D.new()
	_dog.add_child(_dog_rig)
	if PropData.exists("dog_run"):
		var body := Prop.make("dog_run", false)
		_dog_rig.add_child(body)
		for part: String in ["neck", "tail"]:
			var j := Node3D.new()
			j.transform = body.data.marks[part]
			j.name = part
			_dog_rig.add_child(j)
			j.add_child(Prop.make("dog_head" if part == "neck" else "dog_tail", false))
	_dog.visible = false
	spot = Spot.new("clockmoon.use.sledge", 2.8, ride)
	spot.rank = 1
	add_child(spot)
	back = Spot.new("clockmoon.use.again", 3.0, up_again)
	back.enabled = false
	add_child(back)
	rings = Rings.new()
	add_child(rings)
	rings.passed.connect(_on_ring)
	var gates: Array[Transform3D] = []
	for i in GATES:
		var d := _gate(i)
		var side := [0.0, -2.4, 2.6, 2.2, -3.0, 0.4, 3.0, -2.6, 0.0][i] as float
		var at := _place(d, side)
		gates.append(Transform3D(Basis.looking_at(_ahead(d)), at + Vector3.UP * 1.2))
	rings.lay(gates, 2.5)
	_rest_at(0.0)


## Metres along the line at which ring i hangs.
func _gate(i: int) -> float:
	return _long * (0.10 + 0.093 * i)


func top() -> Vector3:
	return _place(0.0, 0.0)


func _rest_at(far: float) -> void:
	_far = far
	_speed = 0.0
	_side = 0.0
	_pose(0.0)
	spot.position = _sledge.position
	back.position = _sledge.position
	spot.enabled = ready_to_go and far < 10.0
	back.enabled = far > 10.0


func loose() -> void:
	ready_to_go = true
	spot.enabled = true


## The line without its bumps, seen from above.
func _ahead(far: float) -> Vector3:
	far = clampf(far, 0.0, _long)          # the dog runs on past the end of it
	var a := _line.sample_baked(clampf(far - 1.5, 0.0, _long), true)
	var b := _line.sample_baked(clampf(far + 1.5, 0.0, _long), true)
	return Vector3(b.x - a.x, 0, b.z - a.z).normalized()


func _place(far: float, side: float) -> Vector3:
	var p := _line.sample_baked(clampf(far, 0.0, _long), true)
	p += _ahead(far).cross(Vector3.UP) * side
	p.y = maxf(_world.land.y_at(p.x, p.z), 0.0)
	return p


## ------------------------------------------------------------------ down

func ride() -> void:
	if riding:
		return
	var p := _world.player
	riding = true
	taken = 0
	_speed = 2.0
	_dog.visible = true
	p.cam.ride_distance = 4.6
	p.ride(_seat)
	p.figure.perch = 0.0
	p.cam.yaw = _yaw
	p.cam.pitch = -0.10
	p.cam.settle()
	rings.start()
	Sound.play("dash", _sledge.global_position)
	set_off.emit()
	while riding and is_inside_tree():
		await get_tree().physics_frame


func _physics_process(delta: float) -> void:
	if not riding:
		return
	var p := _world.player
	if p == null or p.seat != _seat:
		riding = false
		return
	_time += delta
	var hands := Keys.move() if not p.held else Vector2.ZERO
	var ahead := _place(_far + 3.0, _side)
	var steep := clampf((_place(_far, _side).y - ahead.y) / 3.0, -0.2, 0.6)
	var want := lerpf(SLOW, FAST, clampf(steep * 2.2 + 0.25 + hands.y * 0.25, 0.0, 1.0))
	var left := _long - _far
	if left < 26.0:
		want = maxf(left * 0.42, 0.6)
	_speed = move_toward(_speed, want, (4.0 if want > _speed else 5.0) * delta)
	_far += _speed * delta
	_drift = lerpf(_drift, hands.x * 6.4, 1.0 - exp(-delta * 4.2))
	_side += _drift * delta
	if absf(_side) > HALF:
		# soft snow at the edge of the run carries one back
		_side = move_toward(_side, signf(_side) * HALF, delta * 7.0)
		_drift *= 0.9
	_pose(delta)
	if rings.running and rings.next < GATES and _far > _gate(rings.next) + 3.0:
		# gone past: the next one shines
		if rings.next + 1 < GATES:
			rings.next += 1
		else:
			rings.clear()
	_spray -= delta * _speed
	if _spray < 0.0 and _air <= 0.01:
		_spray = 2.2
		Fx.burst("snow", _sledge.global_position + _sledge.global_basis.z * 0.8, {amount = clampf(0.25 + absf(_drift) * 0.12, 0.2, 1.0), size = 1.1, dir = _sledge.global_basis.z + Vector3.UP})
	Sound.loop("glide", clampf(_speed / FAST, 0.0, 1.0), _sledge)      # its own: the traveller's is set to nothing every frame on foot
	if left < 1.2:
		_arrive()


## Sledge and dog where they belong now.
func _pose(delta: float) -> void:
	var at := _place(_far, _side)
	var dir := _ahead(_far)
	var quick := 1.0 - exp(-delta * 9.0) if delta > 0.0 else 1.0
	# over an edge it flies a little
	if delta > 0.0 and riding:
		_fall += 15.0 * delta
		_y -= _fall * delta
		if _y <= at.y:
			var was := _fall
			_fall = clampf((_y - at.y) / maxf(delta, 0.001) * -0.2, -3.0, 0.0) if _y < at.y else 0.0
			_y = at.y
			if _air > 0.25:
				Sound.play("land", at, clampf(was * 2.0 - 14.0, -14.0, 0.0))
				Fx.burst("snow", at)
			_air = 0.0
		else:
			_air += delta
	else:
		_y = at.y
	at.y = _y
	var n := _world.land.normal_at(at.x, at.z)
	n = n.lerp(Vector3.UP, 0.25).normalized()
	var yaw := atan2(-dir.x, -dir.z) - clampf(_drift / maxf(_speed, 3.0), -0.6, 0.6) * 0.8
	_yaw = lerp_angle(_yaw, yaw, quick)
	var f := Vector3(-sin(_yaw), 0, -cos(_yaw))
	f = (f - n * f.dot(n)).normalized()
	_tilt = _tilt.slerp(Basis.looking_at(f, n) * Basis(Vector3.BACK, -_drift * 0.035), quick).orthonormalized()
	_sledge.transform = Transform3D(_tilt, at)
	if not _dog.visible:
		return
	var d := minf(_far + AHEAD, _long + 3.0)
	var there := _place(d, _side * 0.6)
	var way := _ahead(d)
	var stride := _time * lerpf(9.0, 17.0, _speed / FAST)
	_dog.position = there
	_dog.basis = Basis.looking_at((way + Vector3.UP * clampf((_place(d + 1.5, 0.0).y - _place(d - 1.5, 0.0).y) / 3.0, -0.7, 0.4)).normalized())
	_dog_rig.position.y = absf(sin(stride * 0.5)) * 0.28
	_dog_rig.rotation.x = 0.17 * sin(stride + 0.6)
	var neck := _dog_rig.get_node_or_null("neck") as Node3D
	if neck:
		neck.rotation = Vector3(-0.12 * sin(stride), 0.5 * sin(_time * 0.7), 0)
		(_dog_rig.get_node("tail") as Node3D).rotation = Vector3(0, 0.6 * sin(_time * 11.0), 0)


func _on_ring(_i: int) -> void:
	taken += 1
	_speed = minf(_speed + 2.2, FAST + 2.0)
	_world.player.cam.kick(0.6)


func _arrive() -> void:
	riding = false
	Sound.loop("glide", 0.0, _sledge)
	rings.clear()
	var p := _world.player
	p.ride(null)
	p.cam.ride_distance = 10.0
	var side := _ahead(_long).cross(Vector3.UP)
	p.warp(_sledge.position + side * 1.6 + Vector3.UP * 0.1, _yaw, false)
	_rest_at(_long)
	arrived.emit(taken)


## ------------------------------------------------------------------ and up

func up_again() -> void:
	var p := _world.player
	p.hold(true)
	Sound.play("camel", _sledge.global_position, -6.0, 1.9)
	var t := create_tween()
	t.tween_property(_world.post, "paper", 1.0, 0.7)
	await t.finished
	if not is_inside_tree():
		return
	rings.clear()
	_yaw = World.toward(_place(0.0, 0.0), _place(4.0, 0.0))
	_dog.visible = false
	_rest_at(0.0)
	p.warp(_place(0.0, 2.0) + Vector3.UP * 0.1, _yaw)
	t = create_tween()
	t.tween_interval(0.4)
	t.tween_property(_world.post, "paper", 0.0, 0.9)
	await t.finished
	p.hold(false)


## When nobody is near it is back at the top by itself.
func _process(_delta: float) -> void:
	if not riding and back.enabled and _world.player and _world.player.global_position.distance_to(_sledge.global_position) > 90.0:
		_dog.visible = false
		_rest_at(0.0)
