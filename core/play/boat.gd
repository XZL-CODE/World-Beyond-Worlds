class_name Boat
extends Node3D
## A small boat the traveller can take anywhere there is water. Forward sails, left and right steer, E steps ashore.
## Its bow is -z. It stays where it is left; when the traveller is far away it goes to the nearest of its berths.

signal boarded
signal left_boat(at: Vector3)

const DRAUGHT := 0.5                 ## metres of water it needs
const CRUISE := 9.0
const FAST := 12.0
const BACK := 2.6
const FAR := 150.0                   ## metres from the traveller at which it goes home by itself
const FLOOR := -0.06                  ## height of the floorboards in the model
const RAISED := 0.16                 ## how much higher it floats than the model, so no swell shows above the floorboards
const FEELERS: Array[Vector2] = [Vector2(0, -2.3), Vector2(-0.6, -1.4), Vector2(0.6, -1.4), Vector2(-0.8, 0.2), Vector2(0.8, 0.2), Vector2(-0.6, 1.9), Vector2(0.6, 1.9)]

static var _hull: ArrayMesh

var world: World
var manned := false
var speed := 0.0                     ## metres per second over the bow
var berths: Array[Transform3D] = []  ## where it may wait: the first is where it was first moored. Worlds add their other jetties

var _place := Vector2.ZERO
var _going := Vector2.ZERO           ## its real way over the water, which follows the bow a little late
var _yaw := 0.0
var _rudder := 0.0
var _heel := Vector2.ZERO            ## x roll, y pitch, on top of the swell
var _clear := Vector2.ZERO           ## the last place with nothing in the way
var _stuck := 0.0
var _check := 0.0
var _seen := Vector3.INF             ## where the traveller was when the boat last looked
var _creak := 2.0
var _shore := Vector3.INF            ## where one could step out now
var _moving := false                 ## the traveller is climbing in or out
var _body: AnimatableBody3D
var _shape: CollisionShape3D
var _seat: Node3D
var _seat_at := Vector3(0, FLOOR, 0.9)
var _perch := 0.36                   ## height of the thwart above the floorboards
var _spot: Spot
var _wake: Wake


func _init() -> void:
	name = "Boat"


func _ready() -> void:
	if PropData.exists("skiff"):
		var p := Prop.make("skiff", false)
		add_child(p)
		if p.has_mark("seat"):
			var thwart: Vector3 = p.data.marks.seat.origin
			_seat_at = Vector3(thwart.x, FLOOR, thwart.z)
			_perch = thwart.y - FLOOR
	else:
		var m := MeshInstance3D.new()
		m.mesh = _plain_hull()
		m.material_override = Mats.of("wood")
		add_child(m)
	_body = AnimatableBody3D.new()
	_body.sync_to_physics = false
	_body.collision_layer = 2
	_body.collision_mask = 0
	_shape = CollisionShape3D.new()
	var b := BoxShape3D.new()
	b.size = Vector3(1.3, 0.7, 4.0)
	_shape.shape = b
	_shape.position.y = 0.0
	_body.add_child(_shape)
	add_child(_body)
	_seat = Node3D.new()
	_seat.position = _seat_at
	add_child(_seat)
	_spot = Spot.new("ui.use.board", 3.4, board)
	_spot.position.y = 0.4
	_spot.rank = 1
	add_child(_spot)
	_wake = Wake.new()
	add_child(_wake)
	_place = Vector2(position.x, position.z)
	_clear = _place
	_yaw = rotation.y


func _exit_tree() -> void:
	Sound.loop("boat_water", 0.0, self)


## Puts it on the water here.
func moor(at: Vector3, yaw := 0.0) -> void:
	position = at
	rotation.y = yaw
	_place = Vector2(at.x, at.z)
	_clear = _place
	_yaw = yaw
	speed = 0.0
	_going = Vector2.ZERO
	if berths.is_empty():
		berths.append(Transform3D(Basis(Vector3.UP, yaw), at))
	if is_inside_tree():
		reset_physics_interpolation()


## The traveller climbs in.
func board() -> void:
	var p := world.player
	if manned or _moving or p == null:
		return
	manned = true
	_spot.enabled = false
	_shape.disabled = true
	_check = 0.0
	p.cam.yaw = _yaw
	_seat.global_transform = p.global_transform
	p.ride(_seat)
	Sound.play("boat_creak", global_position)
	await _carry(Transform3D(Basis(), _seat_at))
	p.figure.perch = _perch
	boarded.emit()


## Steps out onto the nearest dry place. Returns false when there is none.
func step_ashore() -> bool:
	_shore = _dry_place()
	if not manned or _moving or not _shore.is_finite():
		return false
	var p := world.player
	Ui.hint("")
	var way := _shore - _seat.global_position
	var to := Transform3D(Basis(Vector3.UP, atan2(-way.x, -way.z)), _shore)
	speed *= 0.2
	Sound.play("boat_creak", global_position)
	p.figure.perch = 0.0
	_seat.top_level = true
	_seat.global_transform = global_transform * Transform3D(Basis(), _seat_at)
	await _carry(to)
	manned = false
	p.ride(null)
	p.velocity = Vector3.ZERO
	_seat.top_level = false
	_seat.transform = Transform3D(Basis(), _seat_at)
	_spot.enabled = true
	_shape.disabled = false
	left_boat.emit(_shore)
	return true


## A small hop of the seat from where it is to there, with whoever is on it.
func _carry(to: Transform3D) -> void:
	_moving = true
	var from := _seat.transform
	var hop := 0.5 + maxf(to.origin.y - from.origin.y, 0.0) * 0.5
	var t := 0.0
	var secs := clampf(from.origin.distance_to(to.origin) * 0.16, 0.35, 0.8)
	while t < 1.0:
		await get_tree().physics_frame
		t = minf(1.0, t + get_physics_process_delta_time() / secs)
		var at := from.interpolate_with(to, smoothstep(0.0, 1.0, t))
		at.origin.y += hop * 4.0 * t * (1.0 - t)
		_seat.transform = at
	_moving = false


## The traveller was taken elsewhere, by the map or by something greater: the boat stays behind, empty.
func _left_alone(p: Player) -> void:
	manned = false
	_spot.enabled = true
	_shape.disabled = false
	Ui.hint("")
	if p.seat == _seat:
		p.figure.perch = 0.0
		p.ride(null)


func _process(delta: float) -> void:
	# before the traveller's own turn, which would pull them back onto the seat
	var p := world.player
	if manned and not _moving and p and (p.seat != _seat or p.global_position.distance_to(_seat.global_position) > 4.0):
		_left_alone(p)
	var t := get_global_transform_interpolated()
	_wake.follow(t * Vector3(0, 0, -2.2), clampf(_going.length() / CRUISE, 0.0, 1.0), delta)


func _physics_process(delta: float) -> void:
	var p := world.player
	if p == null:
		return
	if manned and not _moving:
		_steer(delta)
		_offer(delta)
		if Keys.hit("use"):
			if _shore.is_finite():
				step_ashore()
			else:
				Ui.toast("ui.toast.no_shore")
				Sound.play("ui_back")
	else:
		speed = move_toward(speed, 0.0, delta * 2.0)
		_rudder = move_toward(_rudder, 0.0, delta * 2.0)
		if not manned:
			_go_home(p, delta)
	_sail(delta)
	_float(delta)
	Sound.loop("boat_water", clampf(_going.length() / FAST, 0.0, 1.0) if manned else 0.0, self)


func _steer(delta: float) -> void:
	var hands := Keys.move()
	var most := FAST if Keys.down("sprint") else CRUISE
	if hands.y > 0.05:
		speed = move_toward(speed, most * hands.y, delta * (3.4 if speed < most * hands.y else 1.2))
	elif hands.y < -0.05:
		speed = move_toward(speed, BACK * hands.y, delta * (4.5 if speed > 0.0 else 2.0))
	else:
		speed *= exp(-0.42 * delta)
	_rudder = move_toward(_rudder, hands.x, delta * 2.6)
	world.player.figure.state = "row" if hands.length() > 0.1 else "ride"
	# it turns by its way through the water; standing still the oar can only nudge it round
	var way := clampf(absf(speed) / 4.0, 0.0, 1.0)
	var turn := -_rudder * lerpf(0.34, 0.92, way) * (1.0 if speed > -0.2 else -1.0) * delta
	_yaw = wrapf(_yaw + turn, -PI, PI)
	world.player.cam.yaw = wrapf(world.player.cam.yaw + turn, -PI, PI)
	_creak -= delta * (0.4 + absf(speed) * 0.12 + absf(_rudder))
	if _creak < 0.0:
		_creak = randf_range(3.0, 7.0)
		Sound.play("boat_creak", global_position, -6.0)


func _sail(delta: float) -> void:
	var bow := Vector2(-sin(_yaw), -cos(_yaw))
	_going = _going.lerp(bow * speed, minf(1.0, delta * 2.2))
	var r := _place.length()
	if r > world.edge - 14.0:
		_going -= _place / r * (r - world.edge + 14.0) * delta * 3.0
	if _going.length_squared() < 0.0004 and not manned:
		return
	var out := _push_off(_place + _going * delta)
	if out != Vector2.ZERO:
		var n := out.normalized()
		var against := _going.dot(n)
		if against < -1.5:
			Sound.play("boat_creak", global_position, clampf(-against - 6.0, -4.0, 4.0))
			Fx.burst("splash", to_global(Vector3(0, 0, -2.0)))
			world.player.cam.shake(minf(-against * 0.03, 0.2), 0.3)
			_heel.y += against * 0.012
		if against < 0.0:
			_going -= n * against * 1.12
			speed *= exp(-delta * 5.0)
		_going += n * minf(out.length(), 1.0) * delta * 12.0
		_stuck += delta
		if _stuck > 2.5:
			# wedged between two things: back along the way it came
			_place = _place.move_toward(_clear, delta * 2.0)
	else:
		_stuck = 0.0
		if _place.distance_to(_clear) > 5.0:
			_clear = _place
	_place += _going * delta


## Away from shallow ground and from things in the water; zero where the way is clear.
func _push_off(at: Vector2) -> Vector2:
	var out := Vector2.ZERO
	var land := world.land
	for f in FEELERS:
		var q := at + f.rotated(-_yaw)
		var deep := -land.y_at(q.x, q.y)
		if deep < DRAUGHT:
			var n := land.normal_at(q.x, q.y, 1.6)
			var down := Vector2(n.x, n.z)
			if down.length() < 0.02:
				down = _clear - at
			out += down.normalized() * clampf(DRAUGHT - deep, 0.05, 1.0)
	var ask := PhysicsShapeQueryParameters3D.new()
	ask.shape = _shape.shape
	ask.transform = Transform3D(Basis(Vector3.UP, _yaw), Vector3(at.x, 0.25, at.y))
	ask.collision_mask = 2
	ask.exclude = [_body.get_rid()]
	var hit := get_world_3d().direct_space_state.get_rest_info(ask)
	if hit:
		var n := Vector2(hit.normal.x, hit.normal.z)
		if n.length() < 0.2:
			n = at - Vector2(hit.point.x, hit.point.z)
		out += n.normalized() * 0.6
	return out


func _float(delta: float) -> void:
	var swell: float = world.sky.now.sea.w
	var s := world.sea.surface(_place.x, _place.y, swell)
	var bow := Vector2(-sin(_yaw), -cos(_yaw))
	var right := Vector2(-bow.y, bow.x)
	var ahead := world.sea.surface(_place.x + bow.x * 1.7, _place.y + bow.y * 1.7, swell).x
	var behind := world.sea.surface(_place.x - bow.x * 1.7, _place.y - bow.y * 1.7, swell).x
	var t := Sky3D.clock
	var idle := Vector2(sin(t * 1.1) * 0.018, sin(t * 0.83 + 1.0) * 0.010)
	var lean := Vector2(-_rudder * clampf(absf(speed) / CRUISE, 0.0, 1.3) * 0.11, clampf(speed / FAST, 0.0, 1.0) * 0.035)
	_heel = _heel.lerp(lean, minf(1.0, delta * 2.6))
	var pitch := atan2(ahead - behind, 3.4) + _heel.y + idle.y
	var roll := atan(Vector2(s.y, s.z).dot(right)) + _heel.x + idle.x
	global_transform = Transform3D(Basis(Vector3.UP, _yaw) * Basis(Vector3.RIGHT, pitch) * Basis(Vector3.BACK, roll),
			Vector3(_place.x, (s.x * 2.0 + ahead + behind) * 0.25 + RAISED + 0.03 * clampf(speed / FAST, 0.0, 1.0), _place.y))


## Says on screen whether one can step out here.
func _offer(delta: float) -> void:
	_check -= delta
	if _check > 0.0:
		return
	_check = 0.25
	_shore = _dry_place() if speed < 5.0 else Vector3.INF
	Ui.hint("ui.use.ashore" if _shore.is_finite() else "")


## The best dry, level place within a few steps, or INF.
func _dry_place() -> Vector3:
	var space := get_world_3d().direct_space_state
	var best := Vector3.INF
	var top := INF
	for ring: float in [2.2, 3.4, 4.8, 6.2]:
		for i in 14:
			var a := i / 14.0 * TAU + ring
			var q := _place + Vector2(cos(a), sin(a)) * ring
			var ask := PhysicsRayQueryParameters3D.create(Vector3(q.x, 5.0, q.y), Vector3(q.x, 0.2, q.y), 3, [_body.get_rid()])
			var hit := space.intersect_ray(ask)
			if hit and hit.normal.y > 0.82 and hit.position.y < 3.0 and not _blocked(space, hit.position) and _free_way(space, hit.position):
				var cost: float = ring + absf(hit.position.y - 1.0) * 1.2
				if cost < top:
					top = cost
					best = hit.position + Vector3.UP * 0.05
		if best.is_finite():
			break
	return best


## Nothing between the seat and that place: rocks are hollow, so standing room alone may be the inside of one.
func _free_way(space: PhysicsDirectSpaceState3D, at: Vector3) -> bool:
	var ask := PhysicsRayQueryParameters3D.create(Vector3(_place.x, 1.7, _place.y), at + Vector3.UP * 1.1, 3, [_body.get_rid()])
	ask.hit_back_faces = true
	return space.intersect_ray(ask).is_empty()


func _blocked(space: PhysicsDirectSpaceState3D, at: Vector3) -> bool:
	var ask := PhysicsShapeQueryParameters3D.new()
	var s := SphereShape3D.new()
	s.radius = 0.35
	ask.shape = s
	ask.transform.origin = at + Vector3.UP * 0.9
	ask.collision_mask = 3
	ask.exclude = [_body.get_rid()]
	return not space.intersect_shape(ask, 1).is_empty()


## Left behind far away: it is found again at the berth nearest to the traveller, once nobody can see it arrive:
## from afar, or while the traveller is carried to another place and paper lies over the picture.
func _go_home(p: Player, delta: float) -> void:
	var here := p.global_position
	var carried := here.distance_to(_seen) > 40.0
	_seen = here
	_check -= delta
	if _check > 0.0 and not carried:
		return
	_check = 1.0
	if berths.is_empty() or here.distance_to(global_position) < FAR:
		return
	var best := berths[0]
	for b in berths:
		if b.origin.distance_squared_to(here) < best.origin.distance_squared_to(here):
			best = b
	if best.origin.distance_to(global_position) > 4.0 and (carried or best.origin.distance_to(here) > 45.0):
		moor(best.origin, best.basis.get_euler().y)


## A plain open hull, while there is no model of the skiff.
static func _plain_hull() -> ArrayMesh:
	if _hull:
		return _hull
	const N := 12
	var rib: Array[Vector2] = [Vector2(0, -0.3), Vector2(0.55, -0.22), Vector2(0.9, 0.12), Vector2(1.0, 0.5), Vector2(0.9, 0.5), Vector2(0.8, 0.16), Vector2(0, 0.14)]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_custom_format(0, SurfaceTool.CUSTOM_RGBA_FLOAT)
	st.set_custom(0, Color(0.4, 0, 0, 0))
	st.set_color(Color(0.42, 0.34, 0.27, 1.0))
	for i in N:
		for j in rib.size() - 1:
			for side: float in [1.0, -1.0]:
				var q: Array[Vector3] = []
				for c: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 1)]:
					var u := (i + c.x) / float(N) * 2.0 - 1.0
					var r := rib[j + c.y]
					var wide := 0.80 * pow(1.0 - pow(absf(u), 2.4), 0.6) + (0.28 if u > 0.0 else 0.03) * absf(u)
					q.append(Vector3(r.x * wide * side, r.y + 0.30 * u * u * (r.y + 0.35), u * 2.3))
				for k: int in ([0, 2, 1, 0, 3, 2] if side > 0.0 else [0, 1, 2, 0, 2, 3]):
					st.set_uv(Vector2(q[k].z, q[k].y + q[k].x))
					st.add_vertex(q[k])
	st.generate_normals()
	st.generate_tangents()
	_hull = st.commit()
	return _hull
