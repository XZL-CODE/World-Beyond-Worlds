class_name Crane
extends Warden
## The red-crowned crane, warden of the second world: 26 m from wing tip to wing tip, 13 m tall when she stands.
##   var c := Crane.new();  c.world = self;  add_child(c)
##   await c.come(place("ferry_b"), yaw)        down out of the mist, two careful steps; ends kneeling at that place, one wing laid out
##   await c.wait_for_rider()                   until the traveller has gone up the wing and sits between its roots
##   await c.carry(Warden.path([...]), 60.0)    three running steps and up, onto the curve; from the air she just flies on into it
##   await c.go()                               up and away into the mist
## call_out() and beat() can be used at any time. tools/bake/crane.py made her with open wings, neck and legs stretched; here 28 bones
## are moved from there, and shaders/crane.gdshaderinc hangs the skin on them and folds the feathers.

signal alighted                      ## her feet are on the ground

const TALL := 7.15                    ## how high her middle is when she stands, kneels, and at the end of a run
const LOW := 1.74
const CROUCH := 5.9
const LEAN := 0.30                   ## how far her breast is raised when she stands
const PACE := 1.75                   ## one careful step
const NECK := Vector3(0, 0.5, -2.2)  ## where the bones turn, the same numbers as in crane.py and crane.gdshaderinc
const LINK := 5.9 / 11.0
const JAW := Vector3(0, 0.42, -8.86)
const KNEE := Vector3(0.62, -0.72, 0.7)
const THIGH := 2.9
const SHANK := 3.6
const SHOULDER := Vector3(0.95, 0.75, -1.35)
const ELBOW := Vector3(3.70, 0.80, -0.80)
const WRIST := Vector3(7.45, 0.85, -1.75)
const TIP := Vector3(12.9, 0.7, -0.5)
const TAIL := Vector3(0, 0.45, 2.9)
const TURNS := Vector3(1.51, -1.13, 1.50)
const MIRROR := Basis(Vector3(-1, 0, 0), Vector3.UP, Vector3.BACK)
const FOLDED := -1.36                ## how a shut wing hangs down her side
## How the neck stands: pitch a third of the way up, at two thirds, below the head, and of the bill; seen from the horizon.
const HOLD := {
	fly = Vector4(0.0, 0.03, -0.05, -0.04),
	land = Vector4(0.55, 0.75, 0.10, -0.35),
	tall = Vector4(1.05, 1.95, 1.30, -0.06),
	walk = Vector4(0.80, 1.90, 1.25, -0.18),
	rest = Vector4(0.45, 2.25, 1.50, -0.10),
	bow = Vector4(0.20, 1.55, 0.75, -0.35),
	call = Vector4(1.20, 1.60, 1.50, 1.05),
	preen = Vector4(1.35, 1.10, -0.55, -0.95),
}
const TRAIL := 36                    ## places kept of the way each wing tip has gone

var data: PropData
var lying := false                   ## kneels and waits
var hold := "fly"                    ## see HOLD
var gaze := Vector3.INF              ## a point she looks at, or INF
var mouth := 0.0

var _mesh: MeshInstance3D
var _mats: Array[ShaderMaterial] = []
var _bones: Array[Transform3D] = []
var _flat := PackedFloat32Array()    ## the same for the shader
var _body: StaticBody3D
var _ramp: CollisionShape3D
var _seat_at: Vector3
var _seen := 1.0                     ## 0 while still inside the mist
var _clock := 0.0
var _grounded := false
var _velocity := Vector3.ZERO
var _last := Vector3.INF
var _tilt := 0.0                     ## her breast raised against her path, radians
var _tilt_to := 0.0
var _heave := 0.0
# wings: right, left
var _open: Array[float] = [1.0, 1.0]
var _open_to: Array[float] = [1.0, 1.0]
var _laid: Array[float] = [0.0, 0.0]  ## laid out as a ramp
var _laid_to: Array[float] = [0.0, 0.0]
var _phase := 0.0                    ## of the beat: 0 wings up, PI down
var _amp := 0.0
var _amp_to := -1.0                  ## a beat somebody asked for; below 0 she beats as the way needs
var _rate := 0.5
var _bout := 2.0                     ## seconds until she begins or ends a few beats
var _beating := true
var _tuck := 0.0
var _load := Vector2.ZERO
var _shiver := 0.0
var _ruffle := 0.0
# neck and head
var _pitch: Vector4 = HOLD.fly
var _yaw := Vector4.ZERO
var _roll := 0.0
var _blink := 0.0
var _next_blink := 2.0
var _call := 0.0
var _aside := 1.0                    ## which eye she turns to things
var _head := Transform3D.IDENTITY
var _idle := 4.0
# legs: right, left
var _feet: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
var _from: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
var _to: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
var _swing: Array[float] = [-1.0, -1.0]
var _swing_secs := 1.0
var _swing_high := 1.0
var _hang := 1.0                     ## 1 trailing behind, 0 on the ground
var _hang_to := 1.0
var _reach := 0.0                    ## stretched forward to land
var _reach_to := 0.0
# air
var _tips: Array[MeshInstance3D] = []
var _way: Array[PackedVector3Array] = [PackedVector3Array(), PackedVector3Array()]
var _mark := 0.0
var _puffs: GPUParticles3D
var _spot: Spot
var _was_far := -1.0                 ## the riding distance of the camera before her


func _init() -> void:
	super()
	name = "Crane"
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	data = PropData.of("crane")
	_seat_at = data.marks.seat.origin + Vector3(0, 0.05, 0)
	_bones.resize(28)
	_bones.fill(Transform3D.IDENTITY)
	_flat.resize(28 * 16)
	_mesh = MeshInstance3D.new()
	_mesh.mesh = data.levels[0]
	for i in data.kinds[0].size():
		var m := _material(data.kinds[0][i])
		_mesh.set_surface_override_material(i, m)
		_mats.append(m)
	_mesh.custom_aabb = AABB(Vector3(-14, -11, -12), Vector3(28, 24, 22))
	add_child(_mesh)
	_make_solid()
	_make_air()


func _ready() -> void:
	_pose(0.0)


func _exit_tree() -> void:
	if _was_far > 0.0 and is_instance_valid(world) and is_instance_valid(world.player):
		world.player.cam.ride_distance = _was_far


## ------------------------------------------------------------------ what the story asks for

## Comes gliding down out of the mist in a long turn, brakes, lands, walks two steps to this place, looks at the traveller and kneels.
func come(at: Vector3, yaw := 0.0) -> void:
	var ahead := Vector3(-sin(yaw), 0, -cos(yaw))
	at.y = _ground(at)
	var touch := at - ahead * PACE * 2.0
	touch.y = _ground(touch)
	var gate := touch - ahead * 21.0 + Vector3.UP * 19.0
	var way := _spiral(gate, ahead)
	lying = false
	_grounded = false
	_hang = 1.0
	_hang_to = 1.0
	_open_to = [1.0, 1.0]
	_open = [1.0, 1.0]
	_seen = 0.0
	hold = "fly"
	var first := way.sample_baked(4.0, true) - way.sample_baked(0.0, true)
	global_transform = Transform3D(Basis.looking_at(first.normalized()), way.sample_baked(0.0, true))
	speed = 24.0
	effort = 0.0
	_last = Vector3.INF
	_beating = false
	_bout = 5.0
	_forget_way()
	create_tween().tween_property(self, "_seen", 1.0, 2.6)
	_call_later(1.1)
	await _along(way, 6.6, 1.15, 0.75)
	await _alight(touch, yaw, 2.7)
	_amp_to = 0.0
	hold = "walk"
	_open_to = [0.62, 0.62]
	await _walk(ahead, 2, PACE, 0.98)
	hold = "tall"
	_open_to = [0.0, 0.0]
	_look_at_traveller()
	await _wait(1.0)
	await _kneel(1.6)


## Waits until the traveller has gone up the lowered wing and sat down behind her neck.
func wait_for_rider() -> void:
	var p := world.player
	if not lying:
		await _kneel(1.6)
	_spot = Spot.new("ui.use.ride", 3.6)
	_spot.rank = 2
	add_child(_spot)
	_spot.on_use = func() -> void: await _climb_on(p)
	while p.mode != Player.Mode.RIDE and is_inside_tree():
		_offer_wing(p)
		await get_tree().process_frame
	_spot.queue_free()
	_was_far = p.cam.ride_distance
	p.cam.ride_distance = 21.0
	mounted.emit()


## Three running steps and up, then along the curve with whoever sits on her; in the air already, she only flies on into it.
func carry(curve: Curve3D, seconds: float, ease_in := true, ease_out := true) -> void:
	lying = false
	gaze = Vector3.INF
	_solid(false)
	var left := seconds
	if _grounded:
		left -= await _take_off(minf(4.4, seconds * 0.4))
	var way := _join(curve)
	await _along(way, left, minf(3.0, speed * left / maxf(way.get_baked_length(), 1.0)), 0.0 if ease_out else 1.0)


## The plain way along a curve, from Warden, with her own way of flying.
func follow(curve: Curve3D, seconds: float, ease_in := true, ease_out := true) -> void:
	await _along(curve, seconds, 0.0 if ease_in else 1.0, 0.0 if ease_out else 1.0)


## Up and away, until the mist has closed behind her.
func go() -> void:
	gaze = Vector3.INF
	lying = false
	_solid(false)
	if _grounded:
		await _take_off(4.4)
	var ahead := -global_basis.z
	ahead = Vector3(ahead.x, 0, ahead.z).normalized()
	var turn := ahead.cross(Vector3.UP)
	var points: Array[Vector3] = [global_position]
	for q: Vector3 in [Vector3(4, 14, 34), Vector3(22, 32, 72), Vector3(62, 54, 96), Vector3(112, 78, 92)]:
		points.append(global_position + turn * q.x + Vector3.UP * q.y + ahead * q.z)
	create_tween().tween_property(self, "_seen", 0.0, 3.6).set_delay(5.0)
	_call_later(2.0)
	await _along(Warden.path(points), 9.0, 0.6, 1.0)
	visible = false


## She lifts her bill and calls over the valley.
func call_out() -> void:
	_call = 2.6
	Sound.play("crane", global_transform * _mesh.transform * _head.origin, 4.0)


## Beats her wings this strongly, 0..1, whatever the way needs; below 0 she decides again.
func beat(strength: float) -> void:
	_amp_to = strength


## ------------------------------------------------------------------ in the air

## Flies along a curve. from and to: how fast she is at both ends, 1 is the middle speed.
func _along(curve: Curve3D, seconds: float, from: float, to: float) -> void:
	_grounded = false
	var long := curve.get_baked_length()
	var off := global_position - curve.sample_baked(0.0, true)
	var aim := -global_basis.z
	var lean := bank
	var t := 0.0
	while t < 1.0 and is_inside_tree():
		await get_tree().process_frame
		var dt := get_process_delta_time()
		if dt <= 0.0:
			continue
		t = minf(1.0, t + dt / seconds)
		var k := (t * t * t - 2.0 * t * t + t) * from + (3.0 - 2.0 * t) * t * t + (t * t * t - t * t) * to
		var p := curve.sample_baked(clampf(k, 0.0, 1.0) * long, true) + off * (1.0 - smoothstep(0.0, 3.0, t * seconds))
		var before := clampf(k * long + clampf(speed * 0.45, 3.0, 14.0), 0.0, long)
		var ahead := curve.sample_baked(before, true) - p
		if ahead.length() < 1.5 or before >= long:
			ahead = curve.sample_baked(long, true) - curve.sample_baked(maxf(long - 3.0, 0.0), true)
		ahead = ahead.normalized()
		var was := aim
		aim = aim.slerp(ahead, 1.0 - exp(-dt * 2.4)).normalized()
		var turn := Vector2(was.x, was.z).angle_to(Vector2(aim.x, aim.z)) / dt
		var now := p.distance_to(global_position) / dt
		var push := (now - speed) / dt
		speed = lerpf(speed, now, 1.0 - exp(-dt * 4.0))
		lean = lerpf(lean, clampf(atan(turn * speed / 9.8) * 0.62, -0.75, 0.75), 1.0 - exp(-dt * 1.9))
		bank = lerpf(bank, lean, 1.0 - exp(-dt * 2.6))
		effort = lerpf(effort, clampf(0.26 + aim.y * 1.5 + clampf(push * 0.03, -0.2, 0.3), 0.0, 1.0), 1.0 - exp(-dt * 1.4))
		global_position = p
		global_basis = Basis.looking_at(aim, Vector3.UP if absf(aim.y) < 0.98 else global_basis.y).rotated(aim, bank)


## Her way from here onto a curve: into its beginning if that is far, or onto a place a little along it.
func _join(curve: Curve3D) -> Curve3D:
	var here := global_position
	var ahead := -global_basis.z
	var long := curve.get_baked_length()
	if not _grounded and here.distance_to(curve.sample_baked(0.0, true)) < 1.0:
		return curve
	var at := 0.0
	var gap := here.distance_to(curve.sample_baked(0.0, true))
	if gap < 45.0:
		while at < minf(long * 0.4, 90.0) and (curve.sample_baked(at, true) - here).dot(ahead) < 30.0:
			at += 2.0
	var to := curve.sample_baked(at, true)
	gap = here.distance_to(to)
	var out := Curve3D.new()
	out.bake_interval = 1.0
	out.add_point(here, Vector3.ZERO, ahead * minf(gap * 0.4, 40.0))
	var step := clampf((long - at) / 60.0, 4.0, 16.0)
	var n := maxi(1, roundi((long - at) / step))
	for i in n + 1:
		var s := at + (long - at) * i / n
		var d := curve.sample_baked(minf(s + 1.0, long), true) - curve.sample_baked(maxf(s - 1.0, 0.0), true)
		d = d.normalized() * (long - at) / n / 3.0
		out.add_point(curve.sample_baked(s, true), -d if i > 0 else -d.normalized() * minf(gap * 0.4, 40.0), d)
	return out


## Down out of the mist: most of a circle, over whichever side has more room.
func _spiral(gate: Vector3, ahead: Vector3) -> Curve3D:
	var right := ahead.cross(Vector3.UP)
	var best: Array[Vector3] = []
	var least := INF
	for side: float in [1.0, -1.0]:
		var way: Array[Vector3] = []
		var high := 0.0
		for i in 15:
			var k := i / 14.0
			var a := (1.0 - k) * TAU * 0.80
			var r := 27.0 * (1.0 + 0.45 * (1.0 - k))
			var p := gate + right * side * 27.0 - (right * side * r).rotated(Vector3.UP, side * a)
			p.y = gate.y + 44.0 * pow(1.0 - k, 1.35) + 5.0 * (1.0 - k)
			var land := _ground(p) + 12.0
			high += maxf(0.0, land - p.y)
			p.y = maxf(p.y, land)
			way.append(p)
		if high < least:
			least = high
			best = way
	return Warden.path(best, 0.5)


## Throws herself back against the air with great slow beats, legs reaching forward, and comes down here.
func _alight(at: Vector3, yaw: float, seconds: float) -> void:
	var from := global_position
	var turned := global_basis.orthonormalized()
	var level := Basis(Vector3.UP, yaw)
	var end := at + Vector3.UP * (TALL - 0.5)
	var v0 := _velocity * seconds
	var v1 := (-level.z * 1.2 + Vector3.DOWN * 2.2) * seconds
	hold = "land"
	_reach_to = 1.0
	_hang_to = 1.0
	_amp_to = 1.0
	_phase = -0.6
	gaze = at - level.z * 6.0
	var t := 0.0
	while t < 1.0 and is_inside_tree():
		await get_tree().process_frame
		var dt := get_process_delta_time()
		t = minf(1.0, t + dt / seconds)
		_rate = lerpf(0.95, 1.2, t)
		var p := from * (2.0 * t * t * t - 3.0 * t * t + 1.0) + v0 * (t * t * t - 2.0 * t * t + t) + end * (3.0 * t * t - 2.0 * t * t * t) + v1 * (t * t * t - t * t)
		_tilt_to = 1.05 * smoothstep(0.0, 0.45, t) * (1.0 - 0.72 * smoothstep(0.70, 1.0, t))
		speed = p.distance_to(global_position) / maxf(dt, 0.001)
		global_transform = Transform3D(turned.slerp(level, smoothstep(0.0, 0.6, t)), p)
		bank = lerpf(bank, 0.0, 1.0 - exp(-dt * 4.0))
		effort = 1.0
	_grounded = true
	_hang_to = 0.0
	_hang = 0.0
	_reach_to = 0.0
	_tilt_to = LEAN
	for i in 2:
		_feet[i] = _beside(at, level, i, -0.15)
		_swing[i] = -1.0
	_step_down(0, 1.0)
	_step_down(1, 0.6)
	Sound.play("land", at, 4.0, 0.55)
	_wash(1.0)
	alighted.emit()


## ------------------------------------------------------------------ on her feet

## Where a foot stands, for a body here.
func _beside(at: Vector3, level: Basis, leg: int, ahead := 0.0) -> Vector3:
	var p := at + level.x * (0.62 if leg == 0 else -0.62) - level.z * (ahead - 0.22)
	p.y = _bed(p) + 0.08
	return p


func _step(leg: int, to: Vector3, seconds: float, high: float) -> void:
	_from[leg] = _feet[leg]
	_to[leg] = to
	_swing[leg] = 0.0
	_swing_secs = seconds
	_swing_high = high


## Goes forward by so many steps; her body follows her feet.
func _walk(ahead: Vector3, steps: int, pace: float, seconds: float) -> void:
	var level := global_basis
	var from := Vector3(global_position.x, 0, global_position.z)
	var high := global_position.y - _ground(global_position)
	var t := 0.0
	for i in steps:
		var leg := i % 2
		_step(leg, _beside(from + ahead * pace * (i + 1.0), level, leg, 0.25 if i < steps - 1 else 0.0), seconds * 0.72, 1.0)
		var u := 0.0
		while u < 1.0 and is_inside_tree():
			await get_tree().process_frame
			var dt := get_process_delta_time()
			u = minf(1.0, u + dt / seconds)
			t += dt
			var gone := (i + smoothstep(0.0, 1.0, u) * 0.75 + u * 0.25) * pace
			var p := from + ahead * gone
			high = lerpf(high, TALL, 1.0 - exp(-dt * 3.0))
			p.y = _ground(p) + high - 0.12 * absf(cos(u * PI))
			speed = pace / seconds
			global_position = p
			_tilt_to = LEAN + 0.05 * sin(u * TAU)
	_step(0, _beside(from + ahead * pace * steps, level, 0), 0.5, 0.35)


## Down on her shanks, one wing laid out to the ground.
func _kneel(seconds: float) -> void:
	var side := _side_of_traveller()
	_grounded = true
	_hang_to = 0.0
	_amp_to = 0.0
	hold = "bow"
	_open_to = [0.0, 0.0]
	var from := global_position
	var level := Basis(Vector3.UP, global_basis.get_euler().y)
	var end := from + level.z * 0.70
	end.y = _ground(end) + LOW
	var t := 0.0
	while t < 1.0 and is_inside_tree():
		await get_tree().process_frame
		t = minf(1.0, t + get_process_delta_time() / seconds)
		var k := smoothstep(0.0, 1.0, t)
		global_position = from.lerp(end, k)
		_tilt_to = lerpf(LEAN, 0.07, k)
		speed = 0.0
		if t > 0.45:
			_lay(side)
	_ruffle = 0.5
	hold = "rest"
	lying = true
	_solid(true)
	woke.emit()


## Up from her knees or from standing, wings open, three steps and a leap. Returns the seconds it took.
func _take_off(seconds: float) -> float:
	var rise := seconds * (0.40 if global_position.y - _ground(global_position) < 4.0 else 0.18)
	var run := seconds - rise
	var level := Basis(Vector3.UP, global_basis.get_euler().y)
	var ahead := -level.z
	var from := global_position
	var high := from.y - _ground(from)
	_laid_to = [0.0, 0.0]
	_open_to = [0.55, 0.55]
	hold = "walk"
	var t := 0.0
	while t < rise and is_inside_tree():
		await get_tree().process_frame
		t += get_process_delta_time()
		var k := smoothstep(0.0, 1.0, t / rise)
		var p := from + ahead * 0.5 * k * k
		p.y = _ground(p) + lerpf(high, CROUCH + 0.3, k)
		_tilt_to = 0.16 * k
		global_position = p
	_open_to = [1.0, 1.0]
	hold = "fly"
	_phase = -0.2
	_rate = 0.95
	_amp_to = 0.9
	from = Vector3(global_position.x, 0, global_position.z)
	var long := 13.0
	var step := -1
	var u := 0.0
	t = 0.0
	while t < run and is_inside_tree():
		await get_tree().process_frame
		var dt := get_process_delta_time()
		t += dt
		u = minf(1.0, t / run)
		var gone := long * u * (0.35 + 0.65 * u)
		var p := from + ahead * gone
		var leap := smoothstep(0.72, 1.0, u)
		p.y = maxf(_ground(p) + CROUCH + 0.3 + 0.35 * absf(sin(u * PI * 3.0)) - 0.5 * smoothstep(0.55, 0.75, u) * (1.0 - leap), 0.0) + leap * leap * 3.2
		speed = p.distance_to(global_position) / maxf(dt, 0.001)
		global_position = p
		var next := int(u * 3.3)
		if next != step and next < 3:
			step = next
			var there := from + ahead * (long * minf(1.0, (step + 1.0) / 3.3) + 1.2)
			_step(step % 2, _beside(there, level, step % 2), run / 3.3 * 0.9, 1.5)
		_tilt_to = lerpf(0.10, 0.34, leap)
		if u > 0.80:
			_hang_to = 1.0
	_grounded = false
	_tilt_to = 0.0
	_amp_to = -1.0
	_beating = true
	_bout = 5.0
	effort = 1.0
	_wash(0.9)
	return seconds


## The wing on the traveller's side lies on the ground, the other stays shut; when they walk round her she changes over.
func _offer_wing(p: Player) -> void:
	var at := global_transform.affine_inverse() * p.global_position
	var side := 0 if _laid_to[0] > 0.5 else 1
	if absf(at.x) > 1.5 and (at.x > 0.0) != (side == 0):
		side = 1 - side
		_lay(side)
		_solid(true)
	var out := 1.0 if side == 0 else -1.0
	var foot := Vector3(out * clampf(absf(at.x), 1.9, 5.5), 0.0, clampf(at.z, -3.0, -0.4) - 0.5)
	foot.y = clampf(at.y + 0.6, -LOW + 0.6, 1.2)
	_spot.position = foot


func _lay(side: int) -> void:
	_laid_to[side] = 1.0
	_laid_to[1 - side] = 0.0
	_open_to[side] = 0.80
	_open_to[1 - side] = 0.0


func _side_of_traveller() -> int:
	if world == null or world.player == null:
		return 0
	return 0 if (global_transform.affine_inverse() * world.player.global_position).x >= 0.0 else 1


## In two light steps: onto the wing, and from there between the shoulders.
func _climb_on(p: Player) -> void:
	var from := p.global_transform
	var hop := Node3D.new()
	hop.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(hop)
	hop.global_transform = from
	p.ride(hop)
	var side := 0 if _laid_to[0] > 0.5 else 1
	var t := 0.0
	while t < 1.0 and is_inside_tree():
		await get_tree().process_frame
		t = minf(1.0, t + get_process_delta_time() / 1.15)
		var on := global_transform * _mesh.transform
		var foot := on * (_bones[21 + side * 3] * Vector3(2.7 if side == 0 else -2.7, 1.05, -1.0))
		var end := seat.global_transform.orthonormalized()
		var turn := from.basis.get_rotation_quaternion().slerp(end.basis.get_rotation_quaternion(), smoothstep(0.1, 0.95, t))
		var at: Vector3
		if t < 0.45:
			var k := t / 0.45
			at = from.origin.lerp(foot, k) + Vector3.UP * 3.2 * k * (1.0 - k)
		else:
			var k := (t - 0.45) / 0.55
			at = foot.lerp(end.origin, smoothstep(0.0, 1.0, k) * 0.5 + k * 0.5) + Vector3.UP * 3.0 * k * (1.0 - k)
		hop.global_transform = Transform3D(Basis(turn), at)
	p.ride(seat)
	hop.queue_free()
	_laid_to = [0.0, 0.0]
	_open_to = [0.0, 0.0]
	_ruffle = 0.6
	Sound.play("land", p.global_position, -10.0)


## ------------------------------------------------------------------ every frame

func _process(delta: float) -> void:
	if delta > 0.0 and visible:
		_pose(delta)


func _pose(delta: float) -> void:
	_clock += delta
	if _last != Vector3.INF and delta > 0.0:
		_velocity = (global_position - _last) / delta
	_last = global_position
	_tilt = lerpf(_tilt, _tilt_to, 1.0 - exp(-delta * 5.0))
	_small_things(delta)
	_beats(delta)
	var breath := sin(_clock * (1.1 if _grounded else 1.7))
	var rig := Transform3D(Basis(Vector3.RIGHT, _tilt), Vector3(0, _heave + (0.03 * breath if _grounded else 0.0), 0))
	_mesh.transform = rig
	for side in 2:
		_wing(side)
	_neck(delta)
	for leg in 2:
		_leg(leg, delta)
	var fan := 0.10 * _tilt + 0.05 * sin(_clock * 0.7)
	_bones[27] = _about(TAIL, Basis(Vector3.RIGHT, (0.12 if _grounded else -0.06 * effort) - 0.45 * clampf(_tilt - 0.4, 0.0, 1.0) + 0.02 * breath) * Basis(Vector3.BACK, -bank * 0.5) * Basis().scaled(Vector3(1.0 + fan, 1, 1)))
	seat.transform = rig * Transform3D(Basis(Vector3.RIGHT, -_tilt * 0.6), _seat_at + Vector3(0, 0.02 * breath, 0))
	_send(breath)
	_draw_air(delta)


## Blinking, shaking her feathers, what she does while nobody asks anything of her.
func _small_things(delta: float) -> void:
	_next_blink -= delta
	if _next_blink < 0.0:
		_next_blink = randf_range(1.6, 5.5)
	_blink = lerpf(_blink, 1.0 if _next_blink < 0.13 else 0.0, 1.0 - exp(-delta * 24.0))
	_ruffle = maxf(0.0, _ruffle - delta * 0.45)
	_call = maxf(0.0, _call - delta)
	_shiver = lerpf(_shiver, clampf(speed / 30.0, 0.0, 1.0) + _ruffle * 0.6 + (0.06 if _grounded else 0.0), 1.0 - exp(-delta * 3.0))
	_idle -= delta
	if _idle > 0.0:
		return
	if lying or (_grounded and hold in ["tall", "preen"]):
		match randi() % 5:
			0, 1:
				_look_at_traveller()
				_aside = -_aside
				_idle = randf_range(2.5, 5.0)
				hold = "rest" if lying else "tall"
			2:
				gaze = Vector3.INF
				hold = "preen"
				_idle = randf_range(3.0, 4.5)
			3:
				gaze = global_transform * Vector3(randf_range(-30, 30), randf_range(0, 12), -40)
				hold = "tall" if randf() < 0.5 or not lying else "rest"
				_idle = randf_range(2.0, 3.5)
			4:
				_ruffle = 0.8
				_idle = 1.6
				if not lying and _swing[0] < 0.0 and _swing[1] < 0.0:
					var leg := randi() % 2
					_step(leg, _beside(global_position, Basis(Vector3.UP, global_basis.get_euler().y), leg, randf_range(-0.2, 0.3)), 0.7, 0.4)
	elif not _grounded and _amp < 0.3:
		# now and then she looks round at whom she carries
		gaze = seat.global_position + Vector3.UP if gaze == Vector3.INF and _amp_to < 0.0 and speed > 5.0 and _carries() else Vector3.INF
		_idle = 1.7 if gaze != Vector3.INF else randf_range(7.0, 13.0)
	else:
		_idle = 1.0


## Does somebody sit on her?
func _carries() -> bool:
	return world != null and world.player != null and world.player.seat == seat


## The beat: a few strokes, then a long glide; without rest when the way climbs. Everything after the shoulder comes a little later.
func _beats(delta: float) -> void:
	var want := _amp_to
	if want < 0.0:
		_bout -= delta
		if _bout < 0.0:
			_beating = not _beating
			_bout = lerpf(2.6, 6.0, effort) if _beating else lerpf(6.5, 1.2, effort)
		if effort > 0.62:
			_beating = true
		want = lerpf(0.62, 1.0, effort) if _beating and effort > 0.05 else 0.0
		_rate = lerpf(_rate, lerpf(0.46, 0.66, effort), 1.0 - exp(-delta * 1.0))
	_amp = move_toward(lerpf(_amp, want, 1.0 - exp(-delta * 1.6)), want, delta * 0.05)
	var was := _phase
	# the stroke down takes longer than the flick up
	_phase += delta * TAU * _rate * (1.0 - 0.28 * sin(_phase)) * clampf(_amp * 3.0, 0.15, 1.0)
	if _amp > 0.3 and was < PI * 0.5 and _phase >= PI * 0.5:
		Sound.play("gale", global_position, lerpf(-24.0, -9.0, _amp), 0.62)
		var up := global_position.y - _ground(global_position)
		if up < 24.0:
			_wash(_amp * (1.0 - up / 26.0))
	if _phase > PI:
		_phase -= TAU
	var push := sin(_phase)
	_heave = lerpf(_heave, 0.0 if _grounded else _amp * 0.20 * sin(_phase - 0.7), 1.0 - exp(-delta * 8.0))
	_load = _load.lerp(Vector2(0.05 + 0.20 * _amp * push, 0.34 + 0.62 * _amp * push), 1.0 - exp(-delta * 9.0))
	_tuck = lerpf(_tuck, clampf(global_basis.z.y * 1.1 - 0.15, 0.0, 0.8) if not _grounded else 0.0, 1.0 - exp(-delta * 1.2))
	for i in 2:
		_open[i] = lerpf(_open[i], _open_to[i], 1.0 - exp(-delta * (2.6 if _open_to[i] > _open[i] else 2.1)))
		_laid[i] = lerpf(_laid[i], _laid_to[i], 1.0 - exp(-delta * 2.4))


## Upper arm, forearm and hand of one wing. The left one is the right one in a mirror.
func _wing(side: int) -> void:
	var out := 1.0 if side == 0 else -1.0
	var f := 1.0 - _open[side]
	var a := _amp * (1.0 - f)
	var late := maxf(0.0, -sin(_phase - 0.25))
	var arm := clampf(f + 0.10 * a * late + 0.16 * _tuck, 0.0, 1.0)
	var hand := clampf(f * 1.0 + 0.30 * a * late + 0.32 * _tuck - 0.04 * (1.0 - f), -0.05, 1.0)
	var glide := (1.0 - _amp) * _open[side]
	var drift := sin(_clock * 0.83 + out) * 0.015
	var up := a * (0.40 * cos(_phase) - 0.05) + glide * (0.12 + drift) + out * -bank * 0.10
	var bend := a * 0.20 * cos(_phase - 0.55) - glide * 0.07
	var flick := a * 0.42 * cos(_phase - 1.05) - glide * (0.06 + drift)
	var twist := -a * 0.16 * sin(_phase) + 0.05 * _open[side] + 0.25 * maxf(_tilt - 0.4, 0.0)
	var down := smoothstep(0.0, 1.0, f)
	up = lerpf(up, FOLDED, down)
	bend *= 1.0 - down
	flick *= 1.0 - down
	up = lerpf(up, -0.56, _laid[side])
	bend = lerpf(bend, 0.40, _laid[side])
	flick = lerpf(flick, 0.14, _laid[side])
	twist = lerpf(twist, 0.0, _laid[side])
	var plane := Basis(Vector3.BACK, up) * Basis(Vector3.RIGHT, twist)
	var b := plane * Basis(Vector3.UP, -TURNS.x * arm)
	var at := SHOULDER + Vector3(0.13, 0.02, 0.05) * down
	var upper := Transform3D(b, at) * Transform3D(Basis.IDENTITY, -SHOULDER)
	b = b * Basis(Vector3.UP, TURNS.x * arm) * Basis(Vector3.BACK, bend) * Basis(Vector3.UP, -TURNS.y * arm)
	var fore := Transform3D(b, upper * ELBOW) * Transform3D(Basis.IDENTITY, -ELBOW)
	at = fore * WRIST - plane.y * 0.16 * down
	b = b * Basis(Vector3.UP, TURNS.y * arm) * Basis(Vector3.BACK, flick) * Basis(Vector3.UP, -TURNS.z * hand)
	var palm := Transform3D(b, at) * Transform3D(Basis.IDENTITY, -WRIST)
	var first := 21 + side * 3
	if side == 0:
		_bones[first] = upper
		_bones[first + 1] = fore
		_bones[first + 2] = palm
	else:
		var m := Transform3D(MIRROR, Vector3.ZERO)
		_bones[first] = m * upper * m
		_bones[first + 1] = m * fore * m
		_bones[first + 2] = m * palm * m
	var lift := _load * (1.0 - down) * (1.0 - _laid[side]) - Vector2(0.24, 0.06) * down
	_mats[0].set_shader_parameter("u_right" if side == 0 else "u_left", Vector4(arm, hand, lift.x, lift.y))
	_mats[1].set_shader_parameter("u_right" if side == 0 else "u_left", Vector4(arm, hand, lift.x, lift.y))


## Neck and head. The neck is a line whose slope is known at four places; the head keeps its own counsel and lags a little behind.
func _neck(delta: float) -> void:
	var how: Vector4 = HOLD.call if _call > 0.3 and _grounded else HOLD[hold]
	var turn := Vector4.ZERO
	var tip := 0.0
	if not _grounded:
		turn = Vector4(-0.10, -0.22, -0.34, -0.42) * bank      # looks into the turn
		how.w += 0.08 * sin(_phase) * _amp
	if hold == "walk" and _grounded:
		how.y += 0.12 * sin(_clock * 5.2)
	if hold == "preen" and _call <= 0.3:
		var nibble := sin(_clock * 13.0) * 0.05 * (0.5 + 0.5 * sin(_clock * 1.9))
		turn = Vector4(0.55, 1.5, 2.45, 2.85 + nibble) * _aside
		how.w += nibble
	elif gaze != Vector3.INF:
		var to := (global_transform * _mesh.transform).affine_inverse() * gaze - _head.origin
		var y := atan2(-to.x, -to.z)
		var far := to.length()
		if _grounded and far < 40.0:
			y += _aside * 0.75                          # one eye sees better than two
			tip = -_aside * 0.16
		y = clampf(y, -2.3, 2.3)
		turn = Vector4(0.10, 0.30, 0.62, 1.0) * y
		how.w = clampf(atan2(to.y, Vector2(to.x, to.z).length()) + _tilt, -1.1, 0.9)
	how += Vector4(0.02, 0.035, 0.02, 0.01) * sin(_clock * 0.9)
	var level := _tilt + (asin(clampf(-global_basis.z.y, -1.0, 1.0)) * 0.35 if not _grounded else 0.0)
	how -= Vector4(0.8, 1, 1, 1) * level
	for i in 4:
		var quick: float = [3.4, 2.9, 2.5, 3.6][i]
		_pitch[i] = lerpf(_pitch[i], how[i], 1.0 - exp(-delta * quick))
		_yaw[i] = lerpf(_yaw[i], turn[i], 1.0 - exp(-delta * quick * 0.9))
	_roll = lerpf(_roll, tip, 1.0 - exp(-delta * 2.5))
	var at := NECK
	for k in 12:
		var s := k / 11.0
		var b := Basis(Vector3.UP, _slope(_yaw, s)) * Basis(Vector3.RIGHT, _slope(_pitch, s))
		_bones[1 + k] = Transform3D(b, at) * Transform3D(Basis.IDENTITY, -NECK + Vector3(0, 0, LINK * k))
		if k < 11:
			var m := (s + 0.5 / 11.0)
			at -= (Basis(Vector3.UP, _slope(_yaw, m)) * Basis(Vector3.RIGHT, _slope(_pitch, m))).z * LINK
	var rest := NECK - Vector3(0, 0, LINK * 11.0)
	_head = Transform3D(Basis(Vector3.UP, _yaw.w) * Basis(Vector3.RIGHT, _pitch.w) * Basis(Vector3.BACK, _roll), at)
	_bones[13] = _head * Transform3D(Basis.IDENTITY, -rest)
	mouth = lerpf(mouth, 0.26 * absf(sin(_clock * 9.0)) + 0.10 if _call > 0.3 else (0.05 * absf(sin(_clock * 13.0)) if hold == "preen" else 0.0), 1.0 - exp(-delta * 14.0))
	_bones[14] = _bones[13] * _about(JAW, Basis(Vector3.RIGHT, -mouth))


## A smooth line through 0 at the shoulders and the three slopes above.
static func _slope(v: Vector4, s: float) -> float:
	var u := s * 3.0
	if u < 1.0:
		return cubic_interpolate(0.0, v.x, 0.0, v.y, u)
	if u < 2.0:
		return cubic_interpolate(v.x, v.y, 0.0, v.z, u - 1.0)
	return cubic_interpolate(v.y, v.z, v.x, v.z, minf(u - 2.0, 1.0))


## One leg: the foot is where it is, the hock finds its place behind.
func _leg(leg: int, delta: float) -> void:
	var out := 1.0 if leg == 0 else -1.0
	var into := (global_transform * _mesh.transform).affine_inverse()
	var loose := 0.0
	if _swing[leg] >= 0.0:
		_swing[leg] = minf(1.0, _swing[leg] + delta / _swing_secs)
		var t := _swing[leg]
		var k := smoothstep(0.0, 1.0, t)
		_feet[leg] = _from[leg].lerp(_to[leg], k) + Vector3.UP * _swing_high * sin(pow(t, 0.8) * PI)
		loose = sin(t * PI) * clampf(_swing_high, 0.3, 1.0)
		if t >= 1.0:
			_swing[leg] = -1.0
			_step_down(leg, 0.4)
	if leg == 0:
		_hang = move_toward(_hang, _hang_to, delta * 0.9)
		_reach = lerpf(_reach, _reach_to, 1.0 - exp(-delta * 1.9))
	var hip := KNEE * Vector3(out, 1, 1)
	var sway := sin(_clock * 1.3 + out * 0.5) * 0.10 + _heave * 0.8
	var trailing := Vector3(out * (0.52 + 0.04 * sin(_clock * 0.9)), -0.80 + sway, 7.12)
	var fore := Vector3(out * 0.72, -6.3 + 0.3 * out * sin(_clock * 2.0), -1.7 + 0.35 * out)
	var hang := smoothstep(0.0, 1.0, _hang)
	var foot := (into * _feet[leg]).lerp(trailing.lerp(fore, _reach), hang)
	var d := foot - hip
	var far := clampf(d.length(), 0.8, THIGH + SHANK - 0.02)
	d = d.normalized()
	foot = hip + d * far
	var side := (Vector3.RIGHT - d * d.x).normalized()
	var aft := d.cross(side)
	var a := (THIGH * THIGH - SHANK * SHANK + far * far) / (2.0 * far)
	var hock := hip + d * a + aft * sqrt(maxf(THIGH * THIGH - a * a, 0.0))
	var first := 15 + leg * 3
	_bones[first] = _along_z(hip, hock, side) * Transform3D(Basis.IDENTITY, -KNEE * Vector3(out, 1, 1))
	var low := _along_z(hock, foot, side)
	_bones[first + 1] = low * Transform3D(Basis.IDENTITY, -Vector3(KNEE.x * out, KNEE.y, KNEE.z + THIGH))
	# flat on the ground, hanging in a step, in line with the leg in flight, spread to land
	var flat := into.basis * Basis(global_basis.x, -global_basis.y, -global_basis.z)
	var free := low.basis * Basis(Vector3.RIGHT, 0.12 + 0.75 * _reach)
	var b := Basis(flat.orthonormalized().get_rotation_quaternion().slerp(free.get_rotation_quaternion(), clampf(maxf(hang, loose * 0.8), 0.0, 1.0)))
	_bones[first + 2] = Transform3D(b, foot) * Transform3D(Basis.IDENTITY, -Vector3(KNEE.x * out, KNEE.y, KNEE.z + THIGH + SHANK))


## A frame at a whose z runs to b, with x as near as can be to side.
static func _along_z(a: Vector3, b: Vector3, side: Vector3) -> Transform3D:
	var z := (b - a).normalized()
	var x := (side - z * z.dot(side)).normalized()
	return Transform3D(Basis(x, z.cross(x), z), a)


static func _about(p: Vector3, b: Basis) -> Transform3D:
	return Transform3D(b, p - b * p)


func _send(breath: float) -> void:
	var i := 0
	for t in _bones:
		var b := t.basis
		_flat[i] = b.x.x
		_flat[i + 1] = b.x.y
		_flat[i + 2] = b.x.z
		_flat[i + 4] = b.y.x
		_flat[i + 5] = b.y.y
		_flat[i + 6] = b.y.z
		_flat[i + 8] = b.z.x
		_flat[i + 9] = b.z.y
		_flat[i + 10] = b.z.z
		_flat[i + 12] = t.origin.x
		_flat[i + 13] = t.origin.y
		_flat[i + 14] = t.origin.z
		_flat[i + 15] = 1.0
		i += 16
	var air := Vector4(_shiver, _ruffle * (0.7 + 0.3 * sin(_clock * 31.0)), breath, _seen)
	for m in _mats:
		m.set_shader_parameter("u_bones", _flat)
		m.set_shader_parameter("u_air", air)
		m.set_shader_parameter("u_face", Vector4(_blink, 1.0, 0, 0))


## ------------------------------------------------------------------ the place

## What she stands over: the land, or the bed of shallow water. In deep water she treads only so far down.
func _bed(p: Vector3) -> float:
	if world == null or world.land == null:
		return 0.0
	return maxf(world.land.y_at(p.x, p.z), world.sky.water_level - 2.6)


## The same, over the width of her feet, so that a stone does not make her stumble.
func _ground(p: Vector3) -> float:
	return (_bed(p) * 2.0 + _bed(p + Vector3(1.2, 0, 0)) + _bed(p - Vector3(1.2, 0, 0)) + _bed(p + Vector3(0, 0, 1.2)) + _bed(p - Vector3(0, 0, 1.2))) / 6.0


func _look_at_traveller() -> void:
	gaze = world.player.global_position + Vector3.UP * 1.2 if world and world.player else Vector3.INF


func _call_later(seconds: float) -> void:
	get_tree().create_timer(seconds, false).timeout.connect(call_out)


func _wait(seconds: float) -> void:
	var t := 0.0
	while t < seconds and is_inside_tree():
		await get_tree().process_frame
		t += get_process_delta_time()


## A foot comes down: rings on water, a rustle in grass.
func _step_down(leg: int, hard: float) -> void:
	var at := _feet[leg]
	var level := world.sky.water_level if world and world.sky else -500.0
	if at.y < level + 0.1:
		var on := Vector3(at.x, level, at.z)
		Fx.burst("splash", on, {size = 2.0 + hard, speed = 1.0 + hard})
		Sound.play("step_water", on, lerpf(-4.0, 6.0, hard), 0.6)
	else:
		Fx.burst("dust", at, {amount = 0.3 + 0.5 * hard, size = 1.2 + hard})
		Sound.play("step_grass", at, lerpf(-4.0, 5.0, hard), 0.55)


## The air she presses down runs out over the ground in a ring.
func _wash(strength: float) -> void:
	var at := global_position
	var land := world.land.y_at(at.x, at.z) if world and world.land else 0.0
	var level := world.sky.water_level if world and world.sky else -500.0
	at.y = maxf(land, level) + 0.1
	Fx.ring(at, 9.0 + 13.0 * strength, Color(0.62, 0.70, 0.70, 0.34 * strength), 1.5)
	var m: ParticleProcessMaterial = _puffs.process_material
	m.initial_velocity_min = 5.0 + 5.0 * strength
	m.initial_velocity_max = 9.0 + 11.0 * strength
	_puffs.amount_ratio = clampf(strength, 0.15, 1.0)
	_puffs.global_position = at + Vector3.UP * 0.4
	_puffs.restart()
	if land > level + 0.2 and strength > 0.4:
		Fx.burst("leaves", at + Vector3.UP * 0.5, {amount = strength, radius = 5.0, speed = 2.6})


## ------------------------------------------------------------------ making her

static func _material(kind: String) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/%s.gdshader" % kind)
	return m


## Her breast and back while she kneels, and the wing one can walk up.
func _make_solid() -> void:
	_body = StaticBody3D.new()
	_body.collision_layer = 2
	_body.collision_mask = 0
	var trunk := CollisionShape3D.new()
	var c := CapsuleShape3D.new()
	c.radius = 1.28
	c.height = 5.6
	trunk.shape = c
	trunk.transform = Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0, -0.15, 0.1))
	trunk.disabled = true
	_body.add_child(trunk)
	_ramp = CollisionShape3D.new()
	var b := BoxShape3D.new()
	b.size = Vector3(4.6, 0.3, 2.6)
	_ramp.shape = b
	_ramp.disabled = true
	_body.add_child(_ramp)
	add_child(_body)


func _solid(on: bool) -> void:
	var out := 1.0 if _laid_to[0] > 0.5 else -1.0
	_ramp.transform = Transform3D(Basis(Vector3.BACK, -0.56 * out), Vector3(out * 2.75, -0.50, -0.3))
	for c: CollisionShape3D in _body.get_children():
		c.set_deferred("disabled", not on)


## Threads of mist that curl behind the wing tips, and what the beats blow off the ground.
func _make_air() -> void:
	var strip := SurfaceTool.new()
	strip.begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for i in TRAIL:
		for x in 2:
			strip.set_uv(Vector2(x, float(i) / (TRAIL - 1)))
			strip.set_custom_format(0, SurfaceTool.CUSTOM_R_FLOAT)
			strip.set_custom(0, Color(i, 0, 0))
			strip.add_vertex(Vector3(x, i, 0))
	var mesh := strip.commit()
	for side in 2:
		var m := MeshInstance3D.new()
		m.mesh = mesh
		m.material_override = _material("crane_trail")
		m.material_override.render_priority = 2
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		m.top_level = true
		m.custom_aabb = AABB(Vector3.ONE * -2000.0, Vector3.ONE * 4000.0)
		m.visible = false
		add_child(m)
		_tips.append(m)
	_puffs = GPUParticles3D.new()
	_puffs.amount = 44
	_puffs.lifetime = 2.2
	_puffs.one_shot = true
	_puffs.emitting = false
	_puffs.explosiveness = 0.9
	_puffs.fixed_fps = 0
	_puffs.top_level = true
	_puffs.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_puffs.visibility_aabb = AABB(Vector3(-30, -4, -30), Vector3(60, 14, 60))
	_puffs.draw_pass_1 = Fx._quad()
	var look := _material("crane_puff")
	look.render_priority = 2
	_puffs.material_override = look
	var p := ParticleProcessMaterial.new()
	p.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_RING
	p.emission_ring_axis = Vector3.UP
	p.emission_ring_height = 0.4
	p.emission_ring_radius = 4.0
	p.emission_ring_inner_radius = 2.0
	p.direction = Vector3.RIGHT
	p.spread = 180.0
	p.flatness = 0.93
	p.damping_min = 2.0
	p.damping_max = 4.0
	p.gravity = Vector3(0, 0.25, 0)
	p.scale_min = 1.6
	p.scale_max = 4.2
	p.scale_curve = Fx._swell()
	p.color_ramp = Fx._ramp(5)
	p.lifetime_randomness = 0.4
	_puffs.process_material = p
	add_child(_puffs)


func _forget_way() -> void:
	for side in 2:
		_way[side] = PackedVector3Array()


func _draw_air(delta: float) -> void:
	_mark += delta
	var new := _mark > 0.055
	if new:
		_mark = 0.0
	for side in 2:
		var out := 1.0 if side == 0 else -1.0
		var tip := global_transform * _mesh.transform * (_bones[23 + side * 3] * (TIP * Vector3(out, 1, 1)))
		var way := _way[side]
		if way.is_empty():
			way.resize(TRAIL)
			way.fill(tip)
		if new:
			for i in range(TRAIL - 1, 0, -1):
				way[i] = way[i - 1]
		way[0] = tip
		_way[side] = way
		var k := smoothstep(7.0, 16.0, speed) * _open[side] * _seen * (0.55 + 0.45 * absf(bank) * 2.0) if not _grounded else 0.0
		var m := _tips[side]
		var mat: ShaderMaterial = m.material_override
		var was: float = m.get_meta("k", 0.0)
		k = lerpf(was, k, 1.0 - exp(-delta * 1.5))
		m.set_meta("k", k)
		m.visible = k > 0.01 and visible
		if m.visible:
			mat.set_shader_parameter("u_way", way)
			mat.set_shader_parameter("u_since", _mark / 0.055)
			mat.set_shader_parameter("u_much", k)
