class_name Cam
extends Camera3D
## The camera behind the traveller. Turns with Keys.look(), keeps out of walls and water, widens with speed,
## and can be taken over for a picture.

const HEAD := 1.35                   ## what it looks at, above the feet
const REST := -0.14                  ## the pitch it comes back to by itself
const LOW := 0.35                    ## least height above ground and water
const ROOM := 0.24                   ## the ball that must fit between things
const ALONG := 7                     ## places tried between traveller and camera

var player: Player
var yaw := 0.0                       ## the way it looks: 0 is towards -z
var pitch := -0.12
var distance := 5.2
var ride_distance := 10.0            ## how far away it stays while riding or sailing

var _focus := Vector3.ZERO           ## follows the traveller softly
var _ahead := Vector3.ZERO
var _speed := 0.0
var _heading := 0.0
var _far := 5.2                      ## the distance wanted now, eased
var _near := 1.0                     ## how much of it there is room for
var _near_v := 0.0
var _raise := 0.0                    ## lifted over ground behind
var _raise_v := 0.0
var _wide := 0.0
var _kick := 0.0
var _idle := 0.0                     ## seconds since the hands last turned it
var _facing := false
var _shake := 0.0
var _shake_fade := 1.0
var _clock := 0.0
var _pose := Transform3D.IDENTITY    ## the picture that has taken over, its lens, and how far it has
var _pose_fov := 50.0
var _taken := 0.0
var _take := 0                       ## counts pictures and turns, so a new one ends the one before
var _turn := 0
var _ball := SphereShape3D.new()
var _cast := PhysicsShapeQueryParameters3D.new()


func _init() -> void:
	far = 4000.0
	near = 0.08
	fov = 58.0
	process_priority = 20
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_ball.radius = ROOM
	_cast.shape = _ball
	_cast.collision_mask = 2


func _process(delta: float) -> void:
	var l := Keys.look(delta)
	if _taken < 1.0 and not _facing and l != Vector2.ZERO:
		yaw = wrapf(yaw - l.x, -PI, PI)
		pitch = clampf(pitch + l.y, -1.25, 0.95)
		_idle = 0.0
	else:
		_idle += delta
	_follow(delta)
	_place()


## Straight behind the traveller, at once.
func settle() -> void:
	if not is_inside_tree():
		return
	_focus = _target()
	_ahead = Vector3.ZERO
	_speed = 0.0
	_raise = 0.0
	_near = 1.0
	_far = _wanted()
	_place(true)


func _target() -> Vector3:
	return player.figure.get_global_transform_interpolated().origin + Vector3(0, HEAD, 0)


func _wanted() -> float:
	match player.mode:
		Player.Mode.GLIDE: return distance + 2.4
		Player.Mode.FLY: return distance + 3.4
		Player.Mode.RIDE: return ride_distance
	return distance


## Everything that eases: where it looks, from how far, how wide.
func _follow(delta: float) -> void:
	if delta <= 0.0:
		return
	var calm: bool = Save.prefs.calm
	var to := _target()
	if to.distance_to(_focus) > 12.0:
		_focus = to
	var was := _focus
	var quick := 26.0 if player.mode == Player.Mode.RIDE else 15.0
	# up and down follow later than sideways, unless the traveller is about to leave the picture
	var gap := absf(to.y - _focus.y)
	var k := 1.0 - exp(-delta * quick)
	_focus.x = lerpf(_focus.x, to.x, k)
	_focus.z = lerpf(_focus.z, to.z, k)
	_focus.y = lerpf(_focus.y, to.y, 1.0 - exp(-delta * (7.0 + 9.0 * clampf(gap - 0.3, 0.0, 1.5))))
	var v := (_focus - was) / delta
	var flat := Vector2(v.x, v.z)
	_speed = lerpf(_speed, flat.length(), 1.0 - exp(-delta * 4.0))
	var side := Basis(Vector3.UP, yaw).x
	var lead := side * clampf(v.dot(side) * 0.11, -0.9, 0.9) + Vector3.UP * clampf(v.y * 0.07, -0.9, 0.3)
	_ahead = _ahead.lerp(lead, 1.0 - exp(-delta * 1.8))
	_far = lerpf(_far, _wanted(), 1.0 - exp(-delta * 1.8))
	_kick *= exp(-delta * 5.0)
	var widen := clampf((_speed - 3.5) / 9.0, 0.0, 1.0) * 6.0 + _kick * 5.0
	_wide = lerpf(_wide, widen * (0.25 if calm else 1.0), 1.0 - exp(-delta * 4.0))
	_shake = maxf(0.0, _shake - delta * _shake_fade)
	_clock += delta
	if flat.length() > 1.2:
		_heading = atan2(-v.x, -v.z)
		_come_round(delta)


## Hands off the look control for a while: turns behind the way that is walked, but never flips when walking towards it.
func _come_round(delta: float) -> void:
	var gliding := player.mode in [Player.Mode.GLIDE, Player.Mode.RIDE]
	if _facing or player.held or player.mode == Player.Mode.FLY or _idle < (0.6 if gliding else 1.2):
		return
	var ease_in := smoothstep(0.0, 1.0, _idle - (0.6 if gliding else 1.2)) * clampf(_speed / 4.0, 0.0, 1.3)
	var off := angle_difference(yaw, _heading)
	yaw = wrapf(yaw + sin(off) * (1.3 if gliding else 0.85) * ease_in * delta, -PI, PI)
	if _idle > 2.5:
		pitch = lerpf(pitch, REST - (0.06 if gliding else 0.0), 1.0 - exp(-delta * 0.7 * ease_in))


## Puts the lens where it belongs this frame.
func _place(at_once := false) -> void:
	var delta := get_process_delta_time()
	var look := Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, pitch)
	# beside a wall the place it looks at must not run ahead through it
	var head := _target()
	var from := _focus + _ahead
	from = head + (from - head) * _free(head, from - head)
	var back := look.z * _far
	# over rising ground the camera is lifted; where that is not enough it comes closer
	var lift_to := 0.0
	var part := 1.0
	for i in range(1, ALONG + 1):
		var t := float(i) / ALONG
		var p := from + back * t
		var need := (_floor(p) + LOW - p.y) / t
		if need > 2.2 and i > 1:
			part = float(i - 1) / ALONG
			break
		lift_to = maxf(lift_to, need)
	lift_to = clampf(lift_to, 0.0, 2.2)
	if at_once:
		_raise = lift_to
		_raise_v = 0.0
	else:
		_raise_v = _spring(_raise, _raise_v, lift_to, 13.0 if lift_to > _raise else 4.0, delta)
		_raise += _raise_v * delta
	back.y += _raise
	part = minf(part, _free(from, back))
	if at_once:
		_near = part
		_near_v = 0.0
	else:
		_near_v = _spring(_near, _near_v, part, 18.0 if part < _near else 3.5, delta)
		_near = clampf(_near + _near_v * delta, 0.05, 1.0)
	var eye := from + back * _near
	eye.y = maxf(eye.y, _floor(eye) + 0.14)
	if _raise > 0.01 or _near < 0.99:
		var d := from - eye
		if d.length() > 0.2:
			look = Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, lerpf(pitch, asin(clampf(d.normalized().y, -1.0, 1.0)), 0.75))
	player.figure.visible = _taken > 0.5 or eye.distance_to(from) > 0.75
	var here := Transform3D(look, eye)
	var lens := 58.0 + _wide
	if _taken > 0.0:
		here = here.interpolate_with(_pose, _taken)
		lens = lerpf(lens, _pose_fov, _taken)
	if _shake > 0.0:
		var a := _shake * _shake * 0.09
		here.basis *= Basis.from_euler(Vector3(sin(_clock * 47.0) + sin(_clock * 71.0 + 1.0), sin(_clock * 53.0 + 2.0) + sin(_clock * 83.0), sin(_clock * 61.0)) * a)
	global_transform = here
	fov = lens


## The new speed of something drawn to a place without swinging past it.
static func _spring(now: float, speed: float, to: float, stiff: float, delta: float) -> float:
	var hold := 1.0 / (1.0 + stiff * delta)
	return (speed + (to - now) * stiff * stiff * delta) * hold * hold


## Height of land or water, whichever is higher.
func _floor(p: Vector3) -> float:
	if player.world == null or player.world.land == null:
		return -INF
	return maxf(player.world.land.y_at(p.x, p.z), player.world.water_at(p))


## How much of the way back is free of things, 0..1. Thin trunks are let past the lens.
func _free(from: Vector3, back: Vector3) -> float:
	var space := get_world_3d().direct_space_state
	var skip: Array[RID] = []
	_cast.motion = back
	for i in 5:
		_cast.exclude = skip
		_cast.transform = Transform3D(Basis(), from)
		var free := space.cast_motion(_cast)
		if free[0] >= 1.0:
			return 1.0
		_cast.transform.origin = from + back * free[1]
		var hit := space.get_rest_info(_cast)
		if hit.is_empty() or not _thin(hit.rid):
			return maxf(free[0], 0.08)
		skip.append(hit.rid)
	return 1.0


## A trunk or a post and nothing else: a house with posts must not be let past with them.
func _thin(body: RID) -> bool:
	for i in PhysicsServer3D.body_get_shape_count(body):
		var shape := PhysicsServer3D.body_get_shape(body, i)
		if PhysicsServer3D.shape_get_type(shape) != PhysicsServer3D.SHAPE_CYLINDER or PhysicsServer3D.shape_get_data(shape).radius >= 0.5:
			return false
	return true


## ------------------------------------------------------------------ pictures

## A moving picture: from one place to another, eased. Await it; then more shots, or release().
func shot(from: Transform3D, to: Transform3D, seconds: float, lens := 50.0) -> void:
	_take += 1
	var mine := _take
	_taken = 1.0
	_pose_fov = lens
	_pose = from
	var t := 0.0
	while t < seconds and mine == _take:
		await get_tree().process_frame
		t += _tick()
		if mine == _take:
			_pose = from.interpolate_with(to, _eased(t / seconds))


## Back behind the traveller.
func release(seconds := 1.4) -> void:
	if _taken <= 0.0:
		return
	_take += 1
	var mine := _take
	var was := _taken
	var t := 0.0
	_idle = 0.0
	while t < seconds and mine == _take:
		await get_tree().process_frame
		t += _tick()
		if mine == _take:
			_taken = was * (1.0 - _eased(t / seconds))
	if mine == _take:
		_taken = 0.0


## Turn to look at something, and give the camera back to the hands.
func face(at: Vector3, seconds := 0.9) -> void:
	_turn += 1
	var mine := _turn
	_facing = true
	var d := at - _target()
	var yaw_was := yaw
	var pitch_was := pitch
	var yaw_to := atan2(-d.x, -d.z)
	var pitch_to := clampf(atan2(d.y, Vector2(d.x, d.z).length()) - 0.06, -0.9, 0.5)
	var t := 0.0
	while t < seconds and mine == _turn:
		await get_tree().process_frame
		t += _tick()
		if mine == _turn:
			yaw = lerp_angle(yaw_was, yaw_to, _eased(t / seconds))
			pitch = lerpf(pitch_was, pitch_to, _eased(t / seconds))
	if mine == _turn:
		_facing = false
		_idle = 0.0


func shake(amount: float, seconds := 0.4) -> void:
	if Save.prefs.calm:
		return
	_shake = maxf(_shake, clampf(sqrt(amount), 0.0, 1.0))
	_shake_fade = _shake / maxf(seconds, 0.05)


## A short widening, for a dash.
func kick(amount: float) -> void:
	_kick = maxf(_kick, amount)


## Seconds this frame, none while the game stands still.
func _tick() -> float:
	return 0.0 if get_tree().paused else get_process_delta_time()


static func _eased(k: float) -> float:
	var x := clampf(k, 0.0, 1.0)
	return x * x * x * (x * (x * 6.0 - 15.0) + 10.0)
