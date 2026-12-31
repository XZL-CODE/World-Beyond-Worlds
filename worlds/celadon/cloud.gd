extends Node3D
## The way up the Cloud Terrace: cushions of pine that hang in the air, some that throw, and mist that rises. It goes once round the
## pinnacle, with a shoulder of rock to rest on after each part. Every cushion sinks a little under the feet and sings one note higher.
## Whoever falls opens the umbrella: mist gathers under them, wherever that is, carries them up again and sets them down on the cushion
## they fell from. Whoever falls twice finds broader cushions. For those who have drifted far off there is mist at the foot of the wall,
## west and north, that leads to the west shoulder.

signal shoulder(number: int)         ## a shoulder of the pinnacle has been reached: 1 west, 2 east
signal top
signal helped(how: String)          ## "spread": the cushions are broader; "mist": the mist has come for whoever fell

const Billow := preload("res://worlds/celadon/billow.gd")

enum {STAND, THROW, MIST, ROCK}

const SIZE := Vector3(1.8, 1.45, 1.8) ## how much larger a cushion is here than the model
const ROUND := 1.36 * 1.8             ## and the radius that carries
const GRIP := 2.2                     ## how far below its edge a cushion still gives a hand up
const SPREAD := 1.25                  ## how much broader they become for those who keep falling
## x, y, z, what it is, and how high a THROW throws or a MIST carries.
const STEPS: Array = [
	[74.0, 11.0, -46.0, STAND], [66.0, 13.1, -48.5, STAND], [58.0, 15.2, -51.0, STAND], [50.5, 17.3, -52.0, STAND], [43.0, 19.4, -53.0, STAND],
	[34.5, 21.4, -55.0, MIST, 49.0],
	[20.0, 58.0, -69.0, STAND], [13.4, 59.2, -74.2, THROW, 11.5], [5.6, 65.6, -81.6, STAND], [-0.4, 67.3, -88.4, THROW, 12.0],
	[-7.4, 74.6, -97.2, THROW, 13.5], [-12.0, 84.0, -106.0, STAND], [-10.0, 85.8, -113.8, STAND],
	[-5.0, INF, -124.0, ROCK],
	[-1.0, 87.3, -138.0, STAND], [6.0, 89.5, -143.5, STAND], [13.5, 91.7, -148.5, STAND], [21.5, 93.9, -153.0, STAND], [30.0, 96.1, -157.0, STAND],
	[39.0, 98.4, -160.5, STAND], [48.5, 100.7, -162.5, STAND], [57.5, 103.0, -162.0, STAND],
	[69.5, INF, -150.0, ROCK],
	[75.0, INF, -141.0, MIST, 62.0],
	[44.0, INF, -112.0, ROCK],
]
const WEST := 13                      ## the shoulders and the summit in STEPS
const EAST := 22
const SUMMIT := 24
const BACK: Array[Vector2] = [Vector2(-24, -92), Vector2(-3, -158), Vector2(25, -178)]      ## where that mist rises: wherever one lands, one of them is near

var at: Array[Vector3] = []
var reached := -1                     ## the last step somebody stood on
var pads: Array[Node3D] = []          ## the picture of each step, null where it is rock
var returning: Array[Updraft] = []
var falls := 0
var lost := false                     ## somebody has fallen, and the mist is under them
var home := -1                        ## the step it carries them to

var _catch: Catch
var _hand: Billow                     ## what one sees of it
var _snag := 0.0                      ## seconds somebody hangs below a rock instead of rising
var _still := 0.0                     ## seconds without getting anywhere at all
var _over := 0.0                      ## metres more it lifts, when a rock is in the way of the step
var _open := false                    ## the mist at the foot of the wall rises
var _fling := 0.0                     ## how fast a throw still carries up
var _high := -INF                     ## how high one has been since the last step
var _dip := PackedFloat32Array()      ## how deep each cushion is pressed
var _pull := PackedFloat32Array()
var _bodies: Array[AnimatableBody3D] = []
var _throws: Array[Bounce] = []
var _round := ROUND
var _gleam: MeshInstance3D            ## lies on the step that comes next
var _stood := -1
var _slow := 0.0


func setup(w: World) -> void:
	for i in STEPS.size():
		var s: Array = STEPS[i]
		var p := Vector3(s[0], s[1] if is_finite(s[1]) else w.land.y_at(s[0], s[2]), s[2])
		at.append(p)
		pads.append(null)
		_bodies.append(null)
		_dip.append(0.0)
		_pull.append(0.0)
		if s[3] == ROCK:
			continue
		if s[3] == MIST:
			var u := Updraft.new(5.0, s[4], 13.0)
			u.position = p
			add_child(u)
			if not is_finite(s[1]):
				continue
		_pad(i, p)
		if s[3] == THROW:
			var b := Bounce.new(ROUND + 0.35, s[4])     # also whoever stands on the very rim
			b.squash = pads[i]
			b.position = p
			b.threw.connect(_on_threw.bind(i))
			add_child(b)
			_throws.append(b)
	for b in BACK:
		var foot := w.at(b.x, b.y)
		var u := Updraft.new(4.2, 102.0 - foot.y, 13.0)
		u.on = false
		u.position = foot
		add_child(u)
		returning.append(u)
	_catch = Catch.new(5.0, 140.0, 13.0)
	_catch.on = false
	add_child(_catch)
	_hand = Billow.new()
	add_child(_hand)
	if Game.has("story", "celadon.cloud.1") or Game.has("story", "celadon.cloud.mist"):
		_rise()
	_gleam = Fx.gleam(Color(1.0, 0.80, 0.48, 0.8), 3.6, 0.5, true)
	_gleam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_INHERIT       # it goes with the steps, and they move in physics steps
	_gleam.visible = false
	add_child(_gleam)
	w.way.climb(PackedVector3Array(at))


func _pad(i: int, p: Vector3) -> void:
	var look := Prop.make("cloud_pad", false) if PropData.exists("cloud_pad") else Prop.stand_in("cloud_pad")
	look.scale = SIZE
	look.rotation.y = i * 2.1
	look.position = p
	look.add_child(Billow.bank(i * 1.3))
	add_child(look)
	pads[i] = look
	var b := AnimatableBody3D.new()
	b.sync_to_physics = false
	b.collision_layer = 2
	b.collision_mask = 0
	var c := CollisionShape3D.new()
	var k := CylinderShape3D.new()
	k.radius = ROUND
	k.height = 0.5
	c.shape = k
	c.position.y = -0.27
	b.add_child(c)
	b.position = p
	add_child(b)
	_bodies[i] = b


## The step to go for now: the one after the last that was reached. Rising mist counts as reached once one floats in it.
func next() -> int:
	if lost:
		return home
	return clampi(reached + 1, 0, STEPS.size() - 1)


## Is there a way back up to the west shoulder?
func rises() -> bool:
	return _open


## Where the mist rises that has come for whoever fell.
func under() -> Vector3:
	return _catch.global_position


## The foot of the nearest mist that leads there.
func foot(p: Vector3) -> Vector3:
	var best := returning[0].global_position
	for u in returning:
		if p.distance_squared_to(u.global_position) < p.distance_squared_to(best):
			best = u.global_position
	return best


func _rise() -> void:
	_open = true
	for u in returning:
		u.on = not lost


## They lean towards the next step: without any steering one comes down on it.
func _on_threw(i: int) -> void:
	var p := World.current.player
	var way := (at[i + 1] - at[i]) * Vector3(1, 0, 1)
	var top: float = STEPS[i][4]
	var secs := sqrt(2.0 * top / Player.RISE) + sqrt(2.0 * maxf(0.0, top - at[i + 1].y + at[i].y) / Player.FALL)
	way = at[i] + way - p.global_position
	p.velocity.x = way.x / secs * 1.25
	p.velocity.z = way.z / secs * 1.25
	_fling = p.velocity.y
	_found()
	_stand(i)
	Fx.burst("leaves", at[i], {amount = 0.4, color = Color(0.32, 0.42, 0.24)})


func _physics_process(delta: float) -> void:
	var p := World.current.player if World.current else null
	if p == null:
		return
	var feet := p.global_position
	var here := Vector2(feet.x - at[EAST].x, feet.z - at[EAST].z).length() < 160.0
	visible = here or get_viewport().get_camera_3d() != null and get_viewport().get_camera_3d().global_position.distance_to(at[SUMMIT]) < 420.0
	_hand.holds = lost and here
	_hand.follow(feet, p.velocity, at[home] - feet if lost and home >= 0 else Vector3.FORWARD, delta)
	if not here:
		reached = -1
		_found()
		_gleam.visible = false
		return
	var on := -1
	for i in STEPS.size():
		var flat := Vector2(feet.x - at[i].x, feet.z - at[i].z).length()
		var kind: int = STEPS[i][3]
		if kind == ROCK:
			if flat < 12.0 and absf(feet.y - at[i].y) < 6.0 and p.is_on_floor():
				on = i
		elif kind == MIST and flat < 5.0 and feet.y > at[i].y + 1.5 and feet.y < at[i].y + STEPS[i][4] and p.mode in [Player.Mode.GLIDE, Player.Mode.FLY]:
			on = i
		elif pads[i] and flat < _round + 0.3 and absf(feet.y - at[i].y) < 0.5 and p.is_on_floor():
			on = i
	_high = maxf(_high, feet.y)
	for i in STEPS.size():
		if _bodies[i]:                      # pine needles: from below one comes through
			var inside := Vector2(feet.x - at[i].x, feet.z - at[i].z).length() < _round - 0.1 and feet.y < _bodies[i].position.y - 0.2
			_bodies[i].collision_layer = 0 if inside else 2
	if lost and home >= 0 and Vector2(feet.x - at[home].x, feet.z - at[home].z).length() < ROUND and absf(feet.y - at[home].y) < 0.4:
		on = home                           # set down: the umbrella closes, and nobody floats off again
		if p.mode == Player.Mode.GLIDE:
			p.velocity = Vector3.ZERO
			p._shut()
	if on >= 0:
		_found()
		_stand(on)
	elif lost:
		_carry(p, delta)
	elif reached == SUMMIT:
		if p.is_on_floor() and feet.y < at[SUMMIT].y - 7.0:
			_leave(p)
	elif reached >= 0 and p.mode != Player.Mode.CLIMB and _missed(p):      # whoever holds on to the rock has not fallen
		if Game.can("fly"):
			_leave(p)
		else:
			_fallen(feet)
	if p.is_on_floor() or on < 0:
		_stood = on
	_help_up(p, delta)
	_sink(delta, on)
	_show_next(delta)


## A leap in the middle of a throw takes nothing away from it, and whoever comes a little short gets hold of the needles.
func _help_up(p: Player, delta: float) -> void:
	_fling = maxf(0.0, _fling - Player.RISE * delta)
	if p.mode != Player.Mode.AIR or p._climb >= 0.0:
		return
	if _fling > 8.0 and p._leaps > 0:
		p.velocity.y = maxf(p.velocity.y, _fling)
		p._own_jump = false
		p._leaps = 0
	var k := next()
	if pads[k] == null or p.velocity.y > 0.5 or Keys.move().length() < 0.3:
		return
	var top := _bodies[k].position
	var off := (p.global_position - top) * Vector3(1, 0, 1)
	var deep := top.y - p.global_position.y
	if deep > 0.3 and deep < GRIP and off.length() < _round + 0.5:
		p._climb_onto(top + off.limit_length(_round - 0.5), 0.5)


## Below the step one was on, so far that there is no leaping back.
func _missed(p: Player) -> bool:
	var deep := at[reached].y - p.global_position.y
	if _over_the_mist():
		return p.global_position.y < at[reached + 1].y - 4.0
	if pads[reached] == null:
		return deep > (3.0 if p.is_on_floor() else 7.0)
	return deep > (0.7 if p.is_on_floor() else 3.5)


## Has the rising mist done its part? Then what one missed is the step after it.
func _over_the_mist() -> bool:
	return STEPS[reached][3] == MIST and _high > at[reached + 1].y + 1.0


## Has somebody come across to a shoulder and only landed too low on it?
func _at_its_foot(feet: Vector3, near := 16.0) -> bool:
	if reached >= SUMMIT or STEPS[reached + 1][3] != ROCK or STEPS[reached][3] == MIST:
		return false
	var d := at[reached + 1] - feet
	return Vector2(d.x, d.z).length() < near and d.y < 12.0


func _fallen(feet: Vector3) -> void:
	lost = true
	_snag = 0.0
	_over = 0.0
	_still = 0.0
	home = reached + 1 if _over_the_mist() or _at_its_foot(feet) else reached
	while STEPS[home][3] == THROW:          # to where one can stand and look
		home -= 1
	_catch.global_position = feet
	_catch.on = true
	falls += 1
	_rise()
	if falls == 1:
		helped.emit("mist")
	elif falls == 2:
		_spread()
		helped.emit("spread")


func _found() -> void:
	if not lost:
		return
	lost = false
	_catch.on = false
	for u in returning:
		u.on = _open


## Too far away: from here one begins at the shoulder one stands on, or at the foot of the wall.
func _leave(p: Player) -> void:
	_found()
	var y := p.global_position.y if p.is_on_floor() else -INF
	reached = EAST if y > at[EAST].y - 4.5 else (WEST if y > at[WEST].y - 4.5 else -1)


## The mist stays under whoever fell, lifts them over the step and lets them down on it.
func _carry(p: Player, delta: float) -> void:
	var feet := p.global_position
	if home == reached and _at_its_foot(feet, 11.0):
		home += 1
	var to := Vector2(at[home].x, at[home].z)
	var here := Vector2(feet.x, feet.z)
	var far := here.distance_to(to)
	if far > 40.0:
		_leave(p)
		return
	_still = _still + delta if p.mode == Player.Mode.GLIDE and p.get_position_delta().length() < 0.3 * delta else 0.0
	if _still > 3.0:                        # wedged in a cleft: the mist closes for a moment, and one stands on the step
		_still = 0.0
		var on := at[clampi(home + 1, 0, SUMMIT)] - at[home]
		p.warp(at[home] + Vector3.UP * 0.5, atan2(-on.x, -on.z))
		Fx.burst("mist", at[home], {amount = 1.0, size = 2.0})
		return
	var mid := Vector2(_catch.global_position.x, _catch.global_position.z)
	if feet.y > at[home].y + (0.0 if far < ROUND else 0.8):
		_snag = 0.0
		var gone := p.get_position_delta() * Vector3(1, 0, 1)
		if far > ROUND and gone.length() < 0.6 * delta and p.mode == Player.Mode.GLIDE:
			_over = minf(_over + 3.0 * delta, 16.0)
		mid = here + (mid.move_toward(to, 6.0 * delta) - here).limit_length(3.4)
	else:
		var hangs := p.mode == Player.Mode.GLIDE and p.get_position_delta().y < delta
		_snag = clampf(_snag + (delta if hangs else -0.5 * delta), 0.0, 2.5)
		if _snag > 0.8:                     # out from under it, away from the pinnacle
			mid = here + (here - Vector2(at[SUMMIT].x, at[SUMMIT].z)).normalized() * 3.4
		mid = here + (mid - here).limit_length(3.4 if _snag > 0.8 else 2.0)
	var foot := minf(feet.y, maxf(0.0, World.current.land.y_at(mid.x, mid.y)))
	_catch.global_position = Vector3(mid.x, foot, mid.y)
	_catch.height = at[home].y + 6.0 + _over - foot
	_catch.lifts = 0.1 if far < 1.6 and feet.y > at[home].y else clampf((at[home].y + 2.0 + _over - feet.y) * 2.5, 0.1, 13.0)


## All cushions grow broader, those that throw as well.
func _spread() -> void:
	_round = ROUND * SPREAD
	var full := SIZE * Vector3(SPREAD, 1.0, SPREAD)
	for i in STEPS.size():
		if pads[i] == null:
			continue
		var k: CylinderShape3D = _bodies[i].get_child(0).shape
		k.radius = _round
		create_tween().tween_property(pads[i], "scale", full, 2.0).set_trans(Tween.TRANS_SINE)
	for b in _throws:
		b.radius = _round + 0.35
		b._size = full


func _stand(i: int) -> void:
	var far := i > reached
	if reached != i:
		_high = -INF
	reached = i
	if _stood == i:
		return
	_stood = i
	if pads[i] and STEPS[i][3] == STAND:
		_pull[i] = -1.6
		Fx.burst("mist", at[i] - Vector3.UP * 0.8, {amount = 0.35, size = 1.2})
		Sound.play("step_grass", at[i])
	Sound.note("n_chime", i % 11, at[i], -4.0)
	if not far:
		return
	if i == WEST or i == EAST:
		shoulder.emit(1 if i == WEST else 2)
		_rise()
		Fx.ring(at[i], 9.0, Color(0.86, 0.93, 0.88), 1.4)
	elif i == SUMMIT:
		top.emit()


## Every cushion gives under the feet and comes back; those between the shoulders also ride slowly on the air.
func _sink(delta: float, on: int) -> void:
	_slow += delta
	for i in STEPS.size():
		if pads[i] == null or STEPS[i][3] == THROW:
			continue
		var want := -0.22 if i == on else 0.0
		_pull[i] += ((want - _dip[i]) * 46.0 - _pull[i] * 6.5) * delta
		_dip[i] += _pull[i] * delta
		var ride := 0.35 * sin(_slow * 0.7 + i * 1.7) if i > WEST and i < EAST else 0.0
		var y := at[i].y + _dip[i] + ride
		pads[i].position.y = y
		_bodies[i].position.y = y


func _show_next(delta: float) -> void:
	var k := next()
	var shown := pads[k] != null and k > 0 and (lost or k > reached)
	_gleam.visible = shown
	if shown:
		_gleam.position = _gleam.position.lerp(pads[k].position + Vector3.UP * 0.15, 1.0 - exp(-delta * 9.0))


## Mist that goes where it is needed and lifts no higher than it has to.
class Catch extends Updraft:
	var lifts := 0.0

	## The hand is what one sees; the column only breathes about it.
	func _process(delta: float) -> void:
		super(delta)
		_look.set_instance_shader_parameter("i_air", Vector4(radius, height, _blows * 0.3, clampf(strength / 9.0, 0.5, 1.8) * 24.0 / maxf(height, 8.0)))

	func pull(at: Vector3) -> float:
		return lifts if Vector2(at.x - global_position.x, at.z - global_position.z).length() < radius and at.y < global_position.y + height else 0.0
