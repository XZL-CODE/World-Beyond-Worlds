extends RefCounted
## The traveller on a wall: what can be held, how one goes along it, and how long the hands last.
## Player asks grab() when somebody pushes against something steep, and calls go() in every step from then on. The body stays upright and
## is drawn to the wall by its whole shape, so it rolls round corners by itself; the hands' strength is counted in metres of climbing.

const Feet := preload("res://core/player/player_feet.gd")

const OVER := -0.36                   ## upward part of the normal under an overhang of 111 degrees: no further
const UP := 1.7                       ## metres per second
const ASIDE := 2.0
const DOWN := 2.3
const HURRY := 1.55                   ## so many times as fast with the run key, for half as much strength again
const LEAP := 2.0                     ## metres of a leap along the wall, and what it costs
const LEAP_COST := 1.6
const LEAP_TIME := 0.34
const HOLD := 0.45                    ## how far the wall may recede from one step to the next
const SLIDE := 3.2                    ## metres per second with tired hands,
const LOST := 2.5                     ## until one is so many metres lower: then they hold again,
const LITTLE := 2.0                   ## for so many metres
const REST := 1.5                     ## seconds of standing after which they are as fresh as ever
const FEEL: Array[Vector2] = [Vector2(0, 0.3), Vector2(0, 0.75), Vector2(0, 1.25), Vector2(-0.25, 0.75), Vector2(0.25, 0.75)]

var n := Vector3.BACK                 ## out of the wall, smoothed
var used := 0.0                       ## metres of strength that are gone
var pace := Vector2.ZERO              ## how one goes along the wall now: x to the right, y up
var on: Object                        ## what one holds on to, null for a rock of the Scatter
var slipping := false
var away := 0.0                       ## seconds during which the hands do not take hold again: one has let go

var _p: Player
var _feet: Feet
var _held := Vector3.BACK             ## the same as n, at once
var _lost_at := INF                   ## the height at which the hands gave way
var _last := INF                      ## where tired hands last took hold again: until they have rested they never do so any higher
var _dart := 0.0                      ## seconds left of a leap along the wall
var _dart_to := Vector2.UP
var _push := Vector2.ZERO             ## the stick as it was when one took hold: that way is up until it moves
var _side := 1.0                      ## -1 when the camera looks at the traveller's face
var _shut := 0.0                      ## seconds without getting on upwards
var _none := 0.0                      ## seconds without a wall
var _beat := 0


func _init(p: Player, feet: Feet) -> void:
	_p = p
	_feet = feet


## Metres the hands still last.
func left() -> float:
	return maxf(0.0, Game.grip() - used)


## In every step on ground one can stand on, or in water.
func rest(delta: float) -> void:
	used = maxf(0.0, used - Game.grip() * delta / REST)
	_lost_at = INF
	_last = INF


## A leap in the air after a wall is no cheaper than one along it: else letting go and leaping would carry one up for nothing.
func leapt() -> void:
	if used > 0.0:
		_spend(LEAP_COST)
		if left() < 0.5:
			_spend(0.5)                   # too little to take hold with: that is as good as none


func _spend(metres: float) -> void:
	if used < Game.grip() and used + metres >= Game.grip():
		_give_way()
	used = minf(used + metres, Game.grip())


func _give_way() -> void:
	_lost_at = minf(_p.global_position.y, _last + LITTLE)


func _hold_again() -> void:
	used = Game.grip() - LITTLE
	_lost_at = INF
	_last = _p.global_position.y


## ------------------------------------------------------------------ what can be held

## Land, rocks and buildings. Not people and beasts, not what moves, not what is marked "smooth".
func _holds(what: Object, body: RID) -> bool:
	if what == null:
		return body.is_valid() and not _slim(body)
	if what is not StaticBody3D or what is AnimatableBody3D or what.has_meta("smooth"):
		return false
	var o: Node = what
	for i in 4:
		o = o.get_parent()
		if o == null:
			return true
		if o is Warden or o is Figure or o is Folk or o is Boat:
			return false
	return true


## A trunk or a culm.
static func _slim(body: RID) -> bool:
	if PhysicsServer3D.body_get_shape_count(body) == 0:
		return true
	var s := PhysicsServer3D.body_get_shape(body, 0)
	return PhysicsServer3D.shape_get_type(s) == PhysicsServer3D.SHAPE_CYLINDER and PhysicsServer3D.shape_get_data(s).radius < 0.7


## The wall as felt from a place beside the body's middle line, looking along -out. Empty when there is none, or none that holds.
func _touch(at: Vector3, out: Vector3, side: float, high: float, more := 0.4) -> Dictionary:
	var right := Vector3.UP.cross(out).normalized()
	var from := at + right * side + Vector3.UP * high
	# the body is upright: where the wall leans, its other end is further away
	var far := 0.28 + maxf(0.0, out.y) * maxf(0.0, high - 0.28) + maxf(0.0, -out.y) * maxf(0.0, 1.22 - high)
	var hit := _feet.cast(from, from - out * (far + more))
	return hit if hit and _holds(hit.collider, hit.rid) else {}


## Takes hold of what is ahead, if it is steep, broad and high enough. out: the way it seems to face.
func grab(out: Vector3, push: Vector2) -> bool:
	if Room.within:
		return false                      # nobody climbs the shelves
	if away > 0.0 or left() < 0.5 and _p.global_position.y > _lost_at - LOST or _outside(_p.global_position):
		return false
	var at := _p.global_position
	var low := _touch(at, out, 0.0, 0.85)
	var high := _touch(at, out, 0.0, 1.3)
	if low.is_empty() or high.is_empty():
		return false
	var sides := 0
	var sum: Vector3 = low.normal + high.normal
	for x: float in [-0.22, 0.22, -0.44, 0.44]:
		var h := _touch(at, out, x, 0.85, 0.55)
		if h:
			sides += 1
			sum += h.normal
	sum = sum.normalized()
	if sides < 2 or not _climbs(sum):
		return false
	if left() < 0.5:
		_hold_again()
	n = sum
	_held = sum
	on = low.collider
	pace = Vector2.ZERO
	slipping = false
	_push = push
	_dart = 0.0
	_shut = 0.0
	_none = 0.0
	return true


static func _climbs(out: Vector3) -> bool:
	return out.y < Feet.STEEP and out.y > OVER


## Past the edge of the world the air leans back, and so does the glass.
func _outside(at: Vector3) -> bool:
	return _p.world != null and (Vector2(at.x, at.z).length() > _p.world.edge + 1.0 or at.y > _p.world.roof + 1.0)


## ------------------------------------------------------------------ going along it

## One step on the wall. m is the stick as it is held.
func go(delta: float, m: Vector2, hands: bool) -> void:
	_beat += 1
	var want := _on_wall(m)
	if hands and _p._jump_early <= Player.FORGIVE and _dart <= 0.0:
		_p._jump_early = INF
		if want.y < -0.35 or slipping:
			_kick_off()
			return
		_leap(want)
	_choose(want, hands and Keys.down("sprint"), delta)
	var up := (Vector3.UP - n * n.y).normalized()
	var right := up.cross(n)
	var way := right * pace.x + up * pace.y
	var was := _p.global_position
	_p.velocity = way
	_p.motion_mode = CharacterBody3D.MOTION_MODE_FLOATING       # nothing is a floor here
	_p.move_and_slide()
	_p.motion_mode = CharacterBody3D.MOTION_MODE_GROUNDED
	_meet(way)
	if _outside(_p.global_position):
		_p.global_position = was
	if not _cling(way, was, delta):
		return
	_p.velocity = way
	var gone := _p.global_position - was
	_tire(Vector2(gone.dot(right), gone.dot(up)), delta, hands)
	n = (n + (_held - n) * (1.0 - exp(-delta * 9.0))).normalized()
	_p.rotation.y = lerp_angle(_p.rotation.y, atan2(n.x, n.z), 1.0 - exp(-delta * 14.0))
	if _stands(pace.y):
		_p._stand_up()
		return
	if pace.y > 0.3:
		_shut = _shut + delta if gone.dot(up) < 0.3 * pace.y * delta else maxf(0.0, _shut - delta)
		if (_beat % 3 == 0 or _dart > 0.0) and _over_the_top():
			return
		if _shut > 0.12 and _beat % 6 == 0:
			_round_the_lip()
	else:
		_shut = 0.0
	if pace.y < 0.1 and _p._depth > Player.DEEP and _p.global_position.y < _p._surface - Player.FLOAT:
		_p._drop_in()


## The stick, seen on the wall. Up is up wherever the camera is; left and right are those of the picture.
func _on_wall(m: Vector2) -> Vector2:
	if _push != Vector2.ZERO:
		if m.length() > 0.3 and absf(m.angle_to(_push)) < 0.5:
			return Vector2(0, minf(m.length(), 1.0))
		_push = Vector2.ZERO
	var along := Basis(Vector3.UP, _p.cam.yaw).x.dot(Vector3.UP.cross(n))
	if absf(along) > 0.25:
		_side = signf(along)
	return Vector2(m.x * _side, m.y)


## How fast one goes from here, and which way.
func _choose(want: Vector2, hurry: bool, delta: float) -> void:
	if _dart > 0.0:
		_dart -= delta
		pace = _dart_to * _leap_far() * 2.0 / LEAP_TIME * clampf(_dart / LEAP_TIME, 0.0, 1.0)
		return
	if slipping:
		pace = pace.move_toward(Vector2(0, -SLIDE), 9.0 * delta)
		if _p.global_position.y < _lost_at - LOST and want.length() > 0.3 and want.y > -0.35:
			slipping = false
			_hold_again()
		return
	var to := Vector2(want.x * ASIDE, want.y * (UP if want.y > 0.0 else DOWN)) * (HURRY if hurry else 1.0)
	pace = pace.move_toward(to, 14.0 * delta)


## Who jumps higher leaps further here, too.
static func _leap_far() -> float:
	return LEAP * sqrt(Game.jump_height() / 1.4)


func _leap(want: Vector2) -> void:
	_dart_to = want.normalized() if want.length() > 0.3 else Vector2(0, 1)
	_dart = LEAP_TIME
	_spend(LEAP_COST)
	Sound.play("jump", _p.global_position, -2.0, 1.12)
	Fx.burst("dust", _p.global_position + Vector3.UP * 0.2 - n * 0.2, {amount = 0.3, size = 0.6})


## Backwards into the air, where one may leap and open the umbrella as after any jump.
func _kick_off() -> void:
	_spend(LEAP_COST)
	var out := Vector3(n.x, 0, n.z).normalized()
	_p._let_go(0.3)
	_p._own_jump = true
	_p.velocity = out * 5.0 + Vector3.UP * _p._spring(Game.jump_height() * 0.8)
	Sound.play("jump", _p.global_position)
	_p.jumped.emit()


## What stood in the way: another wall is held from now on, so one goes round inner corners and up over bulges.
func _meet(way: Vector3) -> void:
	for i in _p.get_slide_collision_count():
		var c := _p.get_slide_collision(i)
		var m := c.get_normal()
		if m.dot(way) < -0.3 * way.length() and m.dot(_held) < 0.85 and _climbs(m) and _holds(c.get_collider(), c.get_collider_rid()):
			_held = m
			on = c.get_collider()


## Draws the body to the wall and feels how it lies. False when one has lost it.
func _cling(way: Vector3, was: Vector3, delta: float) -> bool:
	var at := _p.global_position
	var found := _seek(at, _held)
	if not found:
		# past an edge: the wall goes on round it, or there is none any more
		var ahead := way.normalized() if way.length() > 0.1 else Vector3.ZERO
		for k: float in [0.6, 1.5, 4.0]:
			if ahead != Vector3.ZERO and _seek(at, (_held + ahead * k).normalized()):
				found = true
				break
	if not found:
		_none += delta
		if _none < 0.1 and _dart <= 0.0:
			_p.global_position = was
			return true
		var on_top := pace.y > 0.5
		_p._let_go(0.25)
		_p.velocity = way.limit_length(5.0) - Vector3(n.x, 0, n.z) * (2.5 if on_top else 0.0)
		return false
	_none = 0.0
	return true


## Is there a wall that way? Then the body is moved up to it and _held is how it lies, over the length of the body rather than at one stone.
func _seek(at: Vector3, out: Vector3) -> bool:
	var to := _feet._go(at, -out * HOLD)
	var hit := _feet._hit
	if hit.get_collision_count() == 0 or not _holds(hit.get_collider(), hit.get_collider_rid()):
		return false
	var c := hit.get_collision_normal()
	on = hit.get_collider()
	_p.global_position = at + (to - at).limit_length(0.09)
	var sum := c if c.y > OVER else Vector3.ZERO
	for f in FEEL:
		var h := _touch(_p.global_position, out, f.x, f.y)
		if h and h.normal.y > OVER - 0.2:
			sum += h.normal
	if sum.length() < 0.3:
		return true
	sum = sum.normalized()
	sum.y = maxf(sum.y, OVER)
	_held = sum.normalized()
	return true


func _tire(gone: Vector2, delta: float, hands: bool) -> void:
	if slipping or not hands:
		return
	var steep := lerpf(0.4, 1.0, smoothstep(Feet.STEEP, 0.35, n.y))
	if _dart <= 0.0:
		_spend((maxf(gone.y, 0.0) + 0.3 * maxf(-gone.y, 0.0) + 0.55 * absf(gone.x)) * steep * (1.5 if Keys.down("sprint") else 1.0) + 0.03 * delta)
	if left() < 0.4 * Game.grip() and _p.world:
		_p.world.tip("grip")
	if used >= Game.grip() and _dart <= 0.0:
		slipping = true
		_give_way()
		Sound.play("step_rock", _p.global_position, -2.0, 0.75)
		Fx.burst("dust", _p.global_position + Vector3.UP * 0.6 - n * 0.2, {amount = 0.4, size = 0.7})


## Has the wall become ground? Also at its foot, when one does not want up.
func _stands(up: float) -> bool:
	if up > 0.1 and n.y < Feet.STEEP + 0.02:
		return false
	var at := _p.global_position
	_feet._go(at, Vector3.DOWN * (0.35 if n.y > Feet.STEEP else 0.1))
	var hit := _feet._hit
	if hit.get_collision_count() == 0 or hit.get_collision_normal().y < Feet.STEEP:
		return false
	return n.y > 0.85 or _feet.land == null or _p.world == null or hit.get_collider() != _p.world.terrain.collider or _feet.land.normal_at(at.x, at.z, 0.75).y > Feet.STEEP + 0.015


## An edge within reach with room to stand on it.
func _over_the_top() -> bool:
	var ahead := -Vector3(n.x, 0, n.z).normalized()
	var top := _feet.ledge(_p.global_position, ahead, Player.LEDGE)
	if top == Vector3.INF or top.y - _p.global_position.y < 0.25:
		return false
	_p._climb_onto(top, lerpf(0.3, 0.55, clampf((top.y - _p.global_position.y) / Player.LEDGE, 0.0, 1.0)))
	return true


## Something juts out overhead: out, up and in again, if the wall goes on above it.
func _round_the_lip() -> void:
	var out := Vector3(n.x, 0, n.z).normalized()
	var at := _p.global_position
	for far: float in [0.25, 0.5, 0.8, 1.1]:
		var there := _feet._go(at, out * far)
		if there.distance_to(at) < far * 0.95:
			return
		for high: float in [0.45, 0.85, 1.25, 1.6]:
			var above := _feet._go(there, Vector3.UP * high)
			if above.distance_to(there) < high * 0.95:
				break
			var back := _feet._go(above, -out * (far + 0.4))
			var hit := _feet._hit
			if hit.get_collision_count() and hit.get_collision_normal().y > OVER and _holds(hit.get_collider(), hit.get_collider_rid()):
				var m := hit.get_collision_normal()
				if back.y - at.y > 0.3 and _climbs(m):
					_spend(high)
					_shut = 0.0
					_p._climb_onto(back, 0.4, Player.Mode.CLIMB)
					return


## How far the wall stands out under the left hand, the right hand and the feet, against how it lies on the whole. For the figure.
func bumps() -> PackedFloat32Array:
	var out := PackedFloat32Array([0.0, 0.0, 0.0, 0.0])
	var up := (Vector3.UP - n * n.y).normalized()
	var right := up.cross(n)
	var mid := _p.global_position + Vector3.UP * (0.28 if n.y > 0.0 else 1.22) - n * 0.28       # where the body leans on it
	mid += up * (_p.global_position + Vector3.UP * FigurePose.CHEST_ON_WALL - mid).dot(up)
	for i in 4:
		var q: Vector2 = FigurePose.HOLDS[i]
		var from := mid + right * q.x + up * q.y + n * 0.35
		var hit := _feet.cast(from, from - n * 0.6)
		out[i] = clampf(0.35 - from.distance_to(hit.position), -0.2, 0.2) if hit else -0.08
	return out
