class_name Manta
extends Warden
## The sand manta, warden of the third world: 24 m from wing tip to wing tip, nose at z -4.6, tail to z +19.
##   var m := Manta.new();  m.world = self;  add_child(m)
##   await m.come(place("manta_basin"), yaw)   a ridge circles under the sand, it leaps out, and lies there; its wings are a way up
##   await m.wait_for_rider()                  until the traveller sits behind the head
##   await m.carry(Warden.path([...]), 60.0)   off along a curve. Where the curve runs lower than SHALLOW above the land (or under it)
##                                             it swims on the dunes, whatever the curve's own height, and leaps where a crest falls
##                                             away; higher up it follows the curve exactly
##   await m.go()                              down into the sand and away
## The body bends in shaders/manta.gdshaderinc; bend() has the same sums. Sand: manta_sheet, manta_dune, manta_spray.

signal leapt                         ## it has broken out of the ground
signal landed                        ## and come down again; also after every leap from a crest

const SHALLOW := 3.0                 ## metres above the land below which a path means: swim
const FREE := 7.0                    ## and from which it flies quite free
const LYING := 0.58                  ## its middle above the ground, at rest
const SWIMMING := 0.22               ## and half in the sand
const FALL := 6.5                    ## m/s² with which it comes down from a leap: it is large, and in no hurry
const SPAN := 12.0
const ROOT := 1.2
const LOOK := {right = Vector3(0.90, 0.30, -0.42), left = Vector3(-0.90, 0.30, -0.42)}   ## where the eyes look at rest
const KEPT := 48                     ## places remembered, as in shaders/manta_track.gdshaderinc
const EVERY := 0.055                 ## seconds between them
## The underside below the middle, every metre from there to the tip of a wing; tools/bake/manta.py prints it.
const UNDER: Array[float] = [0.80, 0.76, 0.61, 0.40, 0.25, 0.18, 0.14, 0.11, 0.08, 0.07, 0.06, 0.05, 0.01]

var data: PropData
var lying := false                   ## at rest on the sand
var swimming := 0.0                  ## 0 in the air .. 1 in the sand
var glow := 0.0                      ## its constellations shining, 0..1

var _skin: ShaderMaterial
var _model: MeshInstance3D
var _body: StaticBody3D
var _shape: CollisionShape3D
var _seat_at: Vector3
var _light: OmniLight3D

var _beat := Vector4(0, 0, 0, 0)     ## as in the shader
var _pose := Vector4.ZERO
var _edge := Vector4.ZERO
var _tail := Vector4(0, 0, 0, 0.2)
var _horn := Vector4(2.5, 2.5, 0, 0)
var _gaze := Vector4.ZERO
var _spread := Vector4.ZERO          ## lift, curl, reach the wings are told to have, and how strictly
var _shiver := -1.0
var _shiver_big := 0.0
var _blink := -1.0
var _next_blink := 2.0
var _next_whim := 5.0
var _next_call := 9.0
var _greet := 0.0                    ## how far it has unrolled its horn fins to somebody
var _running := 0.0                  ## sand still running off
var _dip := 0.0                      ## it gives a little as somebody sits down
var _dip_v := 0.0

var _moved := false                  ## something has moved it this frame
var _aim := Vector3.FORWARD          ## the way it really points, which comes after the way it should
var _up := Vector3.UP
var _turning := Vector3.ZERO         ## radians a second, eased
var _off := Vector3.ZERO             ## how far it was from the beginning of its path
var _since := 0.0                    ## seconds on this path
var _y := 0.0                        ## height and climb while it swims
var _vy := 0.0
var _way_y := 0.0
var _bed_y := 0.0
var _airborne := 0.0                 ## seconds since it left the sand
var _free := 0.0

var _track: Array[Vector4] = []      ## see shaders/manta_track.gdshaderinc
var _turn: Array[Vector4] = []
var _did: Array[Vector4] = []
var _tick := 0.0
var _swum := 0.0
var _plough := 0.0
var _under := false                  ## only a ridge in the sand
var _ridge := Vector4(0, 3.4, 0, 0)
var _bedded := 0.0
var _sheet: MeshInstance3D
var _sheet_mat: ShaderMaterial
var _dune: MeshInstance3D
var _dune_mat: ShaderMaterial
var _fountain: Array[GPUParticles3D] = []
var _splash: Array[GPUParticles3D] = []
var _boil: GPUParticles3D
var _falls: GPUParticles3D


func _init() -> void:
	super()
	name = "Manta"
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	data = PropData.of("manta")
	_skin = _material("manta")
	_model = MeshInstance3D.new()
	_model.mesh = data.levels[0]
	_model.material_override = _skin
	_model.custom_aabb = AABB(Vector3(-14, -9, -8), Vector3(28, 18, 30))
	add_child(_model)
	_seat_at = data.marks.seat.origin
	seat.position = _seat_at
	_light = OmniLight3D.new()
	_light.light_color = Color(1.0, 0.72, 0.36)
	_light.omni_range = 38.0
	_light.light_energy = 0.0
	_light.shadow_enabled = false
	_light.top_level = true
	_light.visible = false
	add_child(_light)
	_body = StaticBody3D.new()
	_body.collision_layer = 2
	_body.collision_mask = 0
	_shape = CollisionShape3D.new()
	_shape.disabled = true
	_body.add_child(_shape)
	add_child(_body)
	_make_sand()


func _ready() -> void:
	_forget()


func _exit_tree() -> void:
	Sound.loop("sandfall", 0.0, self)
	Sound.loop("wind_high", 0.0, self)


## ------------------------------------------------------------------ what the story asks for

## The ground lifts and something runs round this place under the sand; stillness; then it leaps out and settles here, looking along yaw.
func come(at: Vector3, yaw := 0.0) -> void:
	var ahead := Vector3(-sin(yaw), 0, -cos(yaw))
	at.y = _land(at)
	lying = false
	_solid(false)
	_under = true
	_model.visible = false
	_plough = 0.0
	_ridge = Vector4(2.7, 4.2, 0.85, 4.6)
	var from := atan2(-ahead.x, -ahead.z)
	var circle := func(k: float) -> Vector3:
		var a := from - 1.12 * TAU * (1.0 - k)
		var r := lerpf(25.0, 14.0, k)
		var p := at + Vector3(sin(a), 0, cos(a)) * r
		p.y = _land(p) - 4.0
		return p
	global_position = circle.call(0.0)
	_forget()
	Sound.play("manta", at, -5.0, 0.72)
	await _for(7.2, func(t: float, dt: float) -> void:
		var k := t * (1.0 + 0.16 * (1.0 - t))
		var was := global_position
		global_position = circle.call(k)
		_head(global_position - was, Vector3.UP)
		speed = was.distance_to(global_position) / maxf(dt, 0.001)
		_plough = smoothstep(0.0, 0.16, t) * smoothstep(1.0, 0.88, t))
	# nothing at all, for a breath
	speed = 0.0
	await _for(0.9, func(_t: float, _dt: float) -> void: pass)
	await _leap_out(at, yaw, ahead)
	await _settle(at, yaw)
	lying = true
	_solid(true)


## Up out of the ground in a fountain, over, and softly down.
func _leap_out(at: Vector3, yaw: float, ahead: Vector3) -> void:
	const UP := 1.9
	const DOWN := 3.7
	const HIGH := 13.5
	const DEEP := -5.0
	var out := at - ahead * 15.5
	out.y = _land(out)
	global_position = out + Vector3.DOWN * 5.0
	_head(ahead + Vector3.UP * 3.0, -ahead)
	_model.visible = true
	_under = false
	_running = 1.0
	_ridge = Vector4(0.0, 6.0, 0.0, 9.0)
	_forget()
	_erupt(out)
	var ground := out.y
	var rest := at.y + LYING
	await _for(UP + DOWN, func(k: float, dt: float) -> void:
		var t := k * (UP + DOWN)
		var was := global_position
		var p := at - ahead * 17.0 * pow(1.0 - k, 1.8)
		var tilt: float
		if t < UP:
			var u := 1.0 - t / UP
			p.y = lerpf(ground + HIGH, ground + DEEP, u * u)
			tilt = 1.25 * smoothstep(0.0, 0.62, u)
			_spread = Vector4(-0.34 + 0.55 * smoothstep(0.55, 0.0, u), -0.25, 0.10, 1.0)
		else:
			var u := (t - UP) / DOWN
			p.y = lerpf(ground + HIGH, rest, u * u * (3.0 - 2.0 * u) if u < 0.5 else 1.0 - pow(2.0 * (1.0 - u), 2.4) * 0.5)
			tilt = -0.20 * sin(PI * minf(u * 1.35, 1.0)) + 0.17 * smoothstep(0.62, 0.86, u) * smoothstep(1.0, 0.9, u)
			_spread = Vector4(lerpf(0.21, 0.30, smoothstep(0.0, 0.5, u)) * smoothstep(1.0, 0.86, u), 0.10, 0.10, 1.0)
		var turned := yaw + 0.75 * (1.0 - smoothstep(0.1, 0.8, k))
		var roll := 0.62 * smoothstep(0.12, 0.42, k) * smoothstep(0.86, 0.5, k)
		global_position = p
		var b := Basis(Vector3.UP, turned) * Basis(Vector3.RIGHT, tilt) * Basis(Vector3.BACK, roll)
		_head(-b.z, b.y)
		speed = was.distance_to(p) / maxf(dt, 0.001)
		effort = 0.9 * smoothstep(0.5, 0.2, k)
		_pose.y = lerpf(_pose.y, -1.6 * smoothstep(0.1, 0.35, k) * smoothstep(0.7, 0.4, k), minf(1.0, dt * 4.0))
		_shed(dt, 1.0 - 0.7 * k))


## The wing tips come down last, sand closes round them, and it shakes itself.
func _settle(at: Vector3, yaw: float) -> void:
	for i in 4:
		var a := yaw + TAU * (i + 0.5) / 4.0
		_burst(_splash, i, at + Vector3(sin(a) * 7.5, 0.1, cos(a) * 4.0), 0.36)
	Sound.play("land", at, 2.0, 0.55)
	Sound.play("step_sand", at, 6.0, 0.6)
	_shake(at, 0.22, 0.6)
	landed.emit()
	await _for(1.5, func(t: float, dt: float) -> void:
		speed = 0.0
		effort = 0.0
		_spread = Vector4(0, 0, 0, 1.0 - t)
		_pose.w = maxf(_pose.w, smoothstep(0.0, 0.85, t))
		_bedded = smoothstep(0.2, 1.0, t)
		_shed(dt, 0.3 * (1.0 - t))
		if t > 0.55 and _shiver < 0.0:
			shiver(0.16))


## Waits until the traveller has come over a wing and sat down behind the head. The spot goes along the wing a little way to meet them.
func wait_for_rider() -> void:
	var p := world.player
	var spot := Spot.new("ui.use.ride", 3.5)
	spot.rank = 2
	add_child(spot)
	spot.on_use = func() -> void: await _climb_on(p)
	while p.mode != Player.Mode.RIDE and is_inside_tree():
		var q := to_local(p.global_position)
		var at := Vector3(clampf(q.x, -2.6, 2.6), 0, clampf(q.z, _seat_at.z - 0.6, _seat_at.z + 1.8))
		spot.position = Vector3(at.x, seat.position.y + 0.3 - absf(at.x) * 0.1, at.z)
		await get_tree().process_frame
	spot.queue_free()
	mounted.emit()


## Swims, leaps and flies along a curve, with whoever sits on it, beginning from wherever it is.
func carry(curve: Curve3D, seconds: float, ease_in := true, ease_out := true) -> void:
	_solid(false)
	if lying:
		Sound.play("manta", global_position, 2.0)
		shiver(0.22)
	lying = false
	_begin_from_here()
	var way: Curve3D = curve.duplicate()
	var start := way.sample_baked(0.0)
	var ahead := -global_basis.z
	var gap := start.distance_to(global_position)
	_off = Vector3.ZERO
	if gap > 9.0:
		way.add_point(global_position, Vector3.ZERO, ahead * minf(gap * 0.35, 14.0), 0)
	else:
		_off = global_position - start
		if way.get_baked_length() > 12.0 and speed < 2.0:
			way.set_point_out(0, ahead * minf(way.get_point_position(0).distance_to(way.get_point_position(1)) * 0.33, 12.0))
	_since = 0.0
	await follow(way, seconds, ease_in, ease_out)


## Down into the sand, nose first, and away under it. Nothing is seen of it when this returns.
func go() -> void:
	_solid(false)
	lying = false
	_begin_from_here()
	var ahead := _aim
	ahead.y = 0.0
	ahead = ahead.normalized()
	var from := global_position
	var below := from.y - _land(from)
	Sound.play("manta", from, -2.0, 0.9)
	shiver(0.2)
	_ridge = Vector4(1.5, 5.0, 0.5, 8.0)
	await _for(6.0, func(t: float, dt: float) -> void:
		var was := global_position
		var p := from + ahead * 46.0 * t * t * (1.6 - 0.6 * t)
		p.y = _land(p) + lerpf(below, -5.5, smoothstep(0.25, 0.75, t)) + 0.5 * sin(PI * smoothstep(0.0, 0.35, t))
		global_position = p
		var tilt := 0.10 * smoothstep(0.0, 0.2, t) - 0.45 * smoothstep(0.2, 0.5, t) * smoothstep(0.95, 0.7, t)
		_head(ahead + Vector3.UP * tilt, Vector3.UP)
		speed = was.distance_to(p) / maxf(dt, 0.001)
		effort = 0.6
		swimming = 1.0
		_plough = smoothstep(0.05, 0.3, t) * smoothstep(1.0, 0.8, t)
		_pose.w = lerpf(_pose.w, 0.85 * smoothstep(0.6, 0.35, t), minf(1.0, dt * 3.0)))
	_model.visible = false
	_under = true
	speed = 0.0


## A shiver from the nose out to the wing tips: it shakes off sand.
func shiver(big := 0.2) -> void:
	_shiver = 0.0
	_shiver_big = big


## Its voice: something between a bow on a low string and wind over a jar.
func call_out() -> void:
	_next_call = randf_range(14.0, 26.0)
	Sound.play("manta", global_position)


## Where a point of the resting body is now, in the manta's own space. For the back and the wings.
func bend(p: Vector3) -> Vector3:
	var side := -1.0 if p.x < 0.0 else 1.0
	var x := absf(p.x)
	if x > ROOT:
		var h := (x - ROOT) / 6.0
		var at := Vector2(ROOT, 0)
		for i in 6:
			var a := _slope((i + 0.5) * h / (SPAN - ROOT), side, p.z)
			at += h * Vector2(cos(a), sin(a))
		var a := _slope((x - ROOT) / (SPAN - ROOT), side, p.z) * smoothstep(ROOT, ROOT + 1.5, x)
		p = Vector3(side * (at.x - sin(a) * p.y), at.y + cos(a) * p.y, p.z)
	var b := p.z * absf(p.z) * 0.01
	return p + Vector3(_pose.x * b * signf(p.z), _pose.y * absf(b), 0)


func _slope(s: float, side: float, z: float) -> float:
	var wave := sin(_beat.x - 1.55 * s - 0.27 * z)
	return _beat.z + _beat.w * s * s + side * _pose.z * (0.3 + 0.7 * s) + _beat.y * (0.28 + 0.72 * s) * (wave - 0.22)


## ------------------------------------------------------------------ moving

## Calls this every frame with how far it has come, 0..1, and the seconds of the frame.
func _for(seconds: float, each: Callable) -> void:
	var t := 0.0
	while t < 1.0 and is_inside_tree():
		await get_tree().process_frame
		var dt := get_process_delta_time()
		t = minf(1.0, t + dt / seconds)
		each.call(t, dt)
		_moved = true


## Points it somewhere at once.
func _head(ahead: Vector3, up: Vector3) -> void:
	if ahead.length() < 0.0001:
		return
	_aim = ahead.normalized()
	if absf(_aim.dot(up.normalized())) > 0.999:
		up = global_basis.y
	global_basis = Basis.looking_at(_aim, up)
	_up = global_basis.y


func _begin_from_here() -> void:
	_aim = -global_basis.z
	_up = global_basis.y
	_y = global_position.y
	_way_y = _y
	_bed_y = _y
	_vy = 0.0
	_free = 0.0 if _y - _land(global_position) < SHALLOW else 1.0
	_turning = Vector3.ZERO


## follow() has just put it on its path. From there: onto the dunes if the path runs low, and turned as a heavy thing turns.
func _move(dt: float) -> void:
	_moved = true
	dt = maxf(dt, 0.0001)
	_since += dt
	var way := -global_basis.z
	var p := global_position + _off * (1.0 - smoothstep(0.0, 4.0, _since))
	var was := _y
	var level := Vector3(way.x, 0, way.z)
	level = level.normalized() if level.length() > 0.05 else Vector3(_aim.x, 0, _aim.z).normalized()
	var side := level.cross(Vector3.UP)
	# the ground under all of it, not under a point
	var fore := _land(p + level * 5.0)
	var aft := _land(p - level * 4.5)
	var right := _land(p + side * 5.5)
	var left := _land(p - side * 5.5)
	var mid := _land(p)
	var bed := maxf((fore + aft + right + left + mid * 2.0) / 6.0, mid - 0.4) + SWIMMING
	var bed_v := clampf((bed - _bed_y) / dt, -25.0, 25.0)
	_bed_y = bed
	var way_v := clampf((p.y - _way_y) / dt, -40.0, 40.0)
	_way_y = p.y
	var free := smoothstep(SHALLOW, FREE, p.y - mid)
	_free = lerpf(_free, free, 1.0 - exp(-dt * 2.2))
	if free > 0.98 and _free > 0.9:
		_y = lerpf(_y, p.y, 1.0 - exp(-dt * 6.0))
		_vy = way_v
	else:
		# held by the sand as long as it can follow the ground; where the ground falls away faster, it flies
		var pull := (bed - _y) * 26.0 + (bed_v - _vy) * 8.0
		_vy += clampf(pull, -FALL, 60.0) * dt
		_y += _vy * dt
		_y = maxf(_y, bed - 0.8)
	var here := p
	here.y = lerpf(_y, p.y, smoothstep(0.0, 1.0, _free))
	var clear := here.y - bed
	var wet := (1.0 - _free) * smoothstep(1.5, 0.35, clear)
	if wet > 0.5:
		if _airborne > 0.45:
			_come_down(here, clampf((bed_v - _vy) / 9.0, 0.25, 1.0))
		_airborne = 0.0
	elif swimming < 0.3:
		_airborne += dt
	swimming = lerpf(swimming, wet, 1.0 - exp(-dt * 9.0))
	global_position = here
	# where it points: along what it really does
	var climb := (here.y - was) / dt if _free < 0.9 else way_v
	var want := way
	if _free < 0.98:
		var slope := clampf(climb / maxf(speed, 4.0), -0.75, 0.75)
		var low := (level + Vector3.UP * slope).normalized()
		want = low.slerp(way, _free) if low.dot(way) > -0.9 else way
	var before := _aim
	_aim = _toward(_aim, want, 1.0 - exp(-dt * lerpf(3.6, 2.6, _free)))
	var spun := before.cross(_aim) / dt
	_turning = _turning.lerp(spun, 1.0 - exp(-dt * 2.0))
	# up is where the weight says: it leans into a turn, and on the sand it lies as the dune lies
	var push := _turning.cross(_aim) * maxf(speed, 3.0) * 2.0
	push = push.limit_length(12.0)
	var lie := Vector3((left - right) / 11.0 * side.x, 1.0, (left - right) / 11.0 * side.z)
	var up := Vector3.UP * 9.8 + push * lerpf(1.0, 0.55, swimming) + (lie - Vector3.UP) * 9.8 * swimming
	up = (up - _aim * up.dot(_aim)).normalized()
	_up = (_up - _aim * _up.dot(_aim)).normalized()
	_up = _toward(_up, up, 1.0 - exp(-dt * 1.7))
	global_basis = Basis.looking_at(_aim, _up)
	bank = asin(clampf(-global_basis.x.y, -1.0, 1.0))
	_shed(dt, 0.0)


## Turns one direction towards another, also when they point apart.
func _toward(a: Vector3, b: Vector3, k: float) -> Vector3:
	if a.dot(b) < -0.98:
		b = global_basis.x
	return a.slerp(b, k).normalized()


## A leap from a crest has ended.
func _come_down(at: Vector3, big: float) -> void:
	at.y = _land(at)
	var side := _aim.cross(Vector3.UP).normalized()
	_burst(_splash, 0, at + side * 6.0 + _aim * 3.0, 0.35 + 0.5 * big)
	_burst(_splash, 1, at - side * 6.0 + _aim * 3.0, 0.35 + 0.5 * big)
	_burst(_splash, 2, at - _aim * 2.0, 0.25 + 0.4 * big)
	Sound.play("land", at, 1.0, 0.6)
	Sound.play("gale", at, -6.0, 1.2)
	_shake(at, 0.16 * big, 0.5)
	_dip_v -= 0.8 * big
	landed.emit()


## ------------------------------------------------------------------ every frame

func _process(delta: float) -> void:
	delta = minf(delta, 0.1)
	var soon := 1.0 - exp(-delta * 1.4)
	var quick := 1.0 - exp(-delta * 4.0)
	if not _moved:
		speed = lerpf(speed, 0.0, soon)
		bank = lerpf(bank, 0.0, soon)
		effort = lerpf(effort, 0.0, soon)
		_turning = _turning.lerp(Vector3.ZERO, soon)
	if lying:
		swimming = lerpf(swimming, 0.0, soon)
	_moved = false
	var work := clampf(effort, 0.0, 1.0) * smoothstep(0.5, 6.0, speed)
	var fly := 0.0 if lying else 1.0 - swimming
	# wings: long strokes when it climbs, hardly any when it glides, waves along the rim when it swims
	var reach := 0.0 if lying else lerpf(lerpf(0.055, 0.46, smoothstep(0.12, 0.85, work)), lerpf(0.10, 0.24, work), swimming)
	var lift := 0.0 if lying else lerpf(lerpf(0.11, 0.03, work), 0.02, swimming)
	var curl := 0.0 if lying else lerpf(lerpf(0.15, 0.02, work), 0.05, swimming)
	if _airborne > 0.15 and swimming < 0.5:
		lift += 0.10 * smoothstep(0.15, 0.6, _airborne) * (1.0 - _free)
	lift = lerpf(lift, _spread.x, _spread.w)
	curl = lerpf(curl, _spread.y, _spread.w)
	reach = lerpf(reach, _spread.z, _spread.w)
	_spread.w = maxf(0.0, _spread.w - delta * 1.2)
	_beat.x = fmod(_beat.x + delta * lerpf(lerpf(0.95, 1.75, work), 1.9, swimming), TAU)
	_beat.y = lerpf(_beat.y, reach, soon)
	_beat.z = lerpf(_beat.z, lift, quick)
	_beat.w = lerpf(_beat.w, curl, soon)
	# the body bows along the way it takes, the tail lags behind
	var bow := global_basis.inverse() * _turning / maxf(speed, 5.0)
	_pose.x = lerpf(_pose.x, clampf(-bow.y * 34.0, -0.9, 0.9), soon)
	if _model.visible and not (lying or _spread.w > 0.9):
		_pose.y = lerpf(_pose.y, clampf(bow.x * 26.0, -0.8, 0.8), soon)
	elif lying:
		_pose.y = lerpf(_pose.y, 0.0, soon)
	_pose.z = lerpf(_pose.z, clampf(bow.y * 4.5, -0.16, 0.16) * (1.0 - swimming), soon)
	_pose.w = lerpf(_pose.w, 1.0 if lying else 0.88 * swimming, 1.0 - exp(-delta * (5.0 if swimming > _pose.w else 2.2)))
	_edge.x = fmod(_edge.x + delta * lerpf(1.6, 4.2, clampf(speed / 16.0, 0.0, 1.0)), TAU * 20.0)
	_edge.y = lerpf(_edge.y, 0.0 if lying else lerpf(0.05, 0.16, swimming), soon)
	_edge.z = 0.5 + 0.5 * sin(Sky3D.clock * 0.95)
	_edge.w = lerpf(_edge.w, 0.0 if lying else 0.42 * swimming, soon * 1.5)
	_tail.x = lerpf(_tail.x, clampf(-bow.y * 14.0, -0.9, 0.9), soon * 0.7)
	_tail.y = lerpf(_tail.y, clampf(bow.x * 14.0, -0.8, 0.8) - 0.10 * fly * (1.0 - work), soon * 0.7)
	_tail.z = fmod(_tail.z + delta * lerpf(0.5, 1.7, clampf(speed / 14.0, 0.0, 1.0)), TAU * 100.0)
	_tail.w = lerpf(_tail.w, 0.10 if lying else lerpf(0.35, 0.7, work), soon)
	_bedded = maxf(_bedded - delta * 0.9, 0.0) if not lying and _pose.w < 0.8 else _bedded
	glow = maxf(0.0, glow - delta * 0.10)
	_running = maxf(0.10 if not lying else 0.22, _running - delta / 14.0)
	_dip_v += (-_dip * 34.0 - _dip_v * 6.5) * delta
	_dip += _dip_v * delta
	if lying:
		var g := global_position
		global_position = Vector3(g.x, lerpf(g.y, _land(g) + LYING + 0.035 * _edge.z + _dip, quick), g.z)
	_look_about(delta)
	_small_things(delta)
	_sand_work(delta)
	for k: Array in [["u_beat", _beat], ["u_pose", _pose], ["u_edge", _edge], ["u_tail", _tail], ["u_horn", _horn], ["u_gaze", _gaze]]:
		_skin.set_shader_parameter(k[0], k[1])
	_skin.set_shader_parameter("u_shiver", Vector4(_shiver * 13.0, _shiver_big * smoothstep(1.0, 0.7, _shiver) if _shiver >= 0.0 else 0.0,
			sin(PI * _blink) if _blink >= 0.0 else 0.0, 1.0))
	_skin.set_shader_parameter("u_sand", Vector2(1.0 if lying else 0.75, _running))
	_skin.set_shader_parameter("u_glow", glow)
	var steep := 0.0 if lying else 0.30 * smoothstep(0.45, 1.0, _aim.y)
	var on_back := bend(_seat_at)
	seat.transform = Transform3D(Basis(Vector3.RIGHT, -steep), on_back + Vector3(0, 0.05 * steep / 0.3 + (0.0 if lying else _dip * 0.3), 0))


## Eyes and horn fins: at whoever comes near, or along the way.
func _look_about(delta: float) -> void:
	var soon := 1.0 - exp(-delta * 3.0)
	var to := Vector4.ZERO
	var guest := 0.0
	var side := 0.0
	var p := world.player if world else null
	if p and (lying or speed < 2.0) and p.mode != Player.Mode.RIDE:
		var q := to_local(p.global_position + Vector3.UP * 1.1)
		var far := q.length()
		guest = smoothstep(26.0, 9.0, far)
		side = clampf(q.x / 5.0, -1.0, 1.0)
		for i in 2:
			var s := 1.0 if i == 0 else -1.0
			var from: Vector3 = data.marks["eye_r" if i == 0 else "eye_l"].origin
			var d := (q - from).normalized()
			var rest: Vector3 = LOOK.right if i == 0 else LOOK.left
			var ahead := clampf(angle_difference(atan2(rest.x * s, -rest.z), atan2(d.x * s, -d.z)) * -1.0, -0.75, 0.55)
			var up := clampf(asin(clampf(d.y, -1.0, 1.0)) - asin(rest.y), -0.5, 0.45)
			if d.x * s < -0.35:
				ahead = 0.0
				up = 0.0
			if i == 0:
				to.x = ahead * guest
				to.y = up * guest
			else:
				to.z = ahead * guest
				to.w = up * guest
	elif not lying:
		var turn := (global_basis.inverse() * _turning).y
		to = Vector4(0.35 - turn, clampf(_aim.y * 0.3, -0.2, 0.3), 0.35 + turn, clampf(_aim.y * 0.3, -0.2, 0.3))
	_gaze = _gaze.lerp(to, soon)
	_greet = lerpf(_greet, guest, 1.0 - exp(-delta * 1.1))
	# rolled up while it swims, half open in the air, unrolled towards a guest
	var t := Sky3D.clock
	var rolled := 2.7 - 0.55 * (1.0 - swimming) * (0.0 if lying else 1.0) + 0.16 * sin(t * 0.8)
	var right := lerpf(rolled, 1.15 + 0.22 * sin(t * 1.1), _greet * clampf(0.62 + 0.38 * side, 0.0, 1.0))
	var left := lerpf(rolled, 1.15 + 0.22 * sin(t * 1.1 + 1.4), _greet * clampf(0.62 - 0.38 * side, 0.0, 1.0))
	var raised := 0.32 if lying else 0.10
	_horn = _horn.lerp(Vector4(right, left, raised * (0.3 + _greet * clampf(0.7 + side, 0.0, 1.3)), raised * (0.3 + _greet * clampf(0.7 - side, 0.0, 1.3))), soon * 0.8)


## Blinks, a shiver now and then, a call from far up.
func _small_things(delta: float) -> void:
	if _shiver >= 0.0:
		_shiver += delta / 1.15
		if _shiver > 1.15:
			_shiver = -1.0
	if _blink >= 0.0:
		_blink += delta / 0.42
		if _blink > 1.0:
			_blink = -1.0
	_next_blink -= delta
	if _next_blink < 0.0:
		_next_blink = randf_range(2.6, 7.5)
		_blink = 0.0
	_next_whim -= delta
	if _next_whim < 0.0:
		_next_whim = randf_range(7.0, 15.0)
		if lying:
			shiver(randf_range(0.05, 0.12))
			_running = maxf(_running, 0.45)
	if not lying and _model.visible and speed > 6.0:
		_next_call -= delta
		if _next_call < 0.0:
			call_out()


func _climb_on(p: Player) -> void:
	var from := p.global_transform
	var hop := Node3D.new()
	hop.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(hop)
	hop.global_transform = from
	p.ride(hop)
	p.cam.ride_distance = 17.0
	p.figure.state = "air"
	var far := from.origin.distance_to(seat.global_position)
	var secs := clampf(0.45 + far * 0.14, 0.7, 1.25)
	var high := clampf(0.35 + far * 0.16, 0.5, 1.3)
	Sound.play("jump", from.origin, -4.0)
	var t := 0.0
	while t < 1.0 and is_inside_tree():
		await get_tree().process_frame
		t = minf(1.0, t + get_process_delta_time() / secs)
		var to := seat.global_transform.orthonormalized()
		var at := Transform3D(from.basis.orthonormalized().slerp(to.basis, smoothstep(0.1, 0.9, t)), from.origin.lerp(to.origin, t))
		at.origin.y += high * 4.0 * t * (1.0 - t)
		p.figure.rise = high * 4.0 * (1.0 - 2.0 * t) / secs
		p.figure.climb = p.figure.rise
		hop.global_transform = at
	p.ride(seat)
	hop.queue_free()
	_dip_v = -0.9
	Sound.play("land", p.global_position, -6.0)
	Fx.burst("sand", p.global_position, {size = 0.8})
	_blink = 0.0


## Something to stand on: the back, and the wings as they lie on the land.
func _solid(on: bool) -> void:
	_shape.set_deferred("disabled", not on)
	if not on:
		return
	var f: PackedVector3Array = (data.shapes[0] as ConcavePolygonShape3D).get_faces()
	var known := {}
	for i in f.size():
		var p := f[i]
		if not known.has(p):
			var w := global_transform * bend(p)
			var x := absf(p.x)
			var under := lerpf(UNDER[int(x)], UNDER[mini(int(x) + 1, 12)], x - int(x))
			w.y = lerpf(w.y, _land(w) + p.y + under - 0.03, smoothstep(1.7, 5.5, x))
			known[p] = to_local(w)
		f[i] = known[p]
	var s := ConcavePolygonShape3D.new()
	s.backface_collision = true
	s.set_faces(f)
	_shape.shape = s


func _land(p: Vector3) -> float:
	return world.land.y_at(p.x, p.z) if world and world.land else 0.0


func _shake(at: Vector3, amount: float, seconds: float) -> void:
	if world and world.player and world.player.global_position.distance_to(at) < 120.0:
		world.player.cam.shake(amount, seconds)


## ------------------------------------------------------------------ sand

## Out of the ground: a fountain, a light from below, a ring over the sand.
func _erupt(at: Vector3) -> void:
	for p in _fountain:
		p.global_position = at
		p.restart()
	glow = 1.0
	_light.global_position = at + Vector3.UP * 4.0
	_light.visible = true
	var t := create_tween()
	t.tween_property(_light, "light_energy", 7.0, 0.25)
	t.tween_property(_light, "light_energy", 0.0, 3.2).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	t.tween_callback(func() -> void: _light.visible = false)
	Fx.ring(at, 26.0, Color(1.0, 0.76, 0.42), 1.6)
	Sound.play("manta", at, 6.0)
	Sound.play("gale", at, 3.0, 0.8)
	Sound.play("thunder", at, -9.0, 0.7)
	_shake(at, 0.4, 1.1)
	leapt.emit()


## How much sand its hind edge leaves in the air: a lot after it has come out of a dune, a few threads for ever after.
func _shed(dt: float, least: float) -> void:
	_running = maxf(_running, maxf(least, 0.75 * swimming))
	_running = maxf(_running - dt * 0.02, 0.16)


func _forget() -> void:
	_track.clear()
	_turn.clear()
	_did.clear()
	var g := global_position if is_inside_tree() else Vector3.ZERO
	for i in KEPT:
		_track.append(Vector4(g.x, g.y, g.z, i * EVERY))
		_turn.append(Vector4(0, 0, 0, 1))
		_did.append(Vector4.ZERO)
	_tick = 0.0


func _sand_work(delta: float) -> void:
	var g := global_position
	var land := _land(g)
	if not _under:
		var sandy := 1.0
		if world and world.land and swimming > 0.02:
			sandy = smoothstep(0.1, 0.5, world.land.mask_at(g.x, g.z).b)
		_plough = maxf(_plough if speed > 1.0 and swimming >= 1.0 else 0.0, swimming * smoothstep(1.5, 13.0, speed) * sandy)
		if swimming > 0.05 and speed > 2.0 and _ridge.x < 1.0:
			_ridge = Vector4(0.35, 7.0, 0.55, 10.5)
	_swum += speed * delta
	for i in range(1, KEPT):
		_track[i].w += delta
	_tick += delta
	if _tick >= EVERY:
		_tick = fmod(_tick, EVERY)
		_track.insert(0, _track[0])
		_turn.insert(0, _turn[0])
		_did.insert(0, _did[0])
		_track.resize(KEPT)
		_turn.resize(KEPT)
		_did.resize(KEPT)
	var q := global_basis.get_rotation_quaternion()
	var shed := 0.0 if lying else _running * (1.0 - swimming) * smoothstep(1.0, 6.0, speed) * smoothstep(1.0, 4.0, g.y - land)
	_track[0] = Vector4(g.x, g.y, g.z, 0.0)
	_turn[0] = Vector4(q.x, q.y, q.z, q.w)
	_did[0] = Vector4(_beat.x, _beat.y, _plough, shed)
	var busy := false
	for d in _did:
		busy = busy or d.z > 0.01 or d.w > 0.01
	_sheet.visible = busy and _model.visible
	if _sheet.visible:
		_sheet.global_position = g
		_sheet_mat.set_shader_parameter("u_clock", fmod(_swum * 0.06, 512.0))
		_tell(_sheet_mat)
	var low := g.y - land < 12.0
	_dune.visible = _bedded > 0.01 or busy and low
	if _dune.visible:
		var c := g - Vector3(_aim.x, 0, _aim.z) * (12.0 if speed > 1.0 else 0.0)
		_dune.global_position = Vector3(snappedf(c.x, 0.75), land, snappedf(c.z, 0.75))
		_dune_mat.set_shader_parameter("u_ridge", _ridge)
		_dune_mat.set_shader_parameter("u_bed", Vector4(g.x, g.z, global_rotation.y, _bedded))
		_tell(_dune_mat)
	var boiling := _under and _plough > 0.05 or swimming > 0.4 and speed > 5.0
	_boil.emitting = boiling
	if boiling:
		_boil.amount_ratio = clampf(_plough, 0.05, 1.0)
		_boil.global_position = Vector3(g.x, land + (_ridge.x * _plough * 0.8 if _under else 0.2), g.z) + _aim * (1.0 if _under else 5.5)
		_boil.global_basis = Basis(Vector3.UP, atan2(-_aim.x, -_aim.z))
	_falls.emitting = _model.visible and not lying and _running > 0.3 and swimming < 0.5
	_falls.amount_ratio = clampf(_running * _running, 0.05, 1.0)
	Sound.loop("sandfall", clampf(_plough * 0.9 + 0.25 * shed, 0.0, 1.0) if _under or _model.visible else 0.0, self)
	Sound.loop("wind_high", 0.0 if lying else 0.5 * (1.0 - swimming) * smoothstep(5.0, 22.0, speed), self)


func _tell(m: ShaderMaterial) -> void:
	m.set_shader_parameter("u_track", _track)
	m.set_shader_parameter("u_turn", _turn)
	m.set_shader_parameter("u_did", _did)


func _burst(pool: Array[GPUParticles3D], i: int, at: Vector3, big: float) -> void:
	for k in 2:
		var p := pool[i * 2 + k]
		var m: ParticleProcessMaterial = p.process_material
		m.initial_velocity_max = (5.0 + 9.0 * big) * (1.0 + 0.25 * k)
		m.initial_velocity_min = m.initial_velocity_max * 0.3
		p.amount_ratio = clampf(0.2 + big, 0.1, 1.0)
		p.global_position = at
		p.restart()


## ------------------------------------------------------------------ making it

static func _material(kind: String) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/%s.gdshader" % kind)
	return m


func _make_sand() -> void:
	_sheet_mat = _material("manta_sheet")
	_sheet_mat.render_priority = 1
	_sheet = _thing(_sheets(), _sheet_mat, AABB(Vector3(-70, -40, -70), Vector3(140, 80, 140)))
	_sheet.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var flat := PlaneMesh.new()
	flat.size = Vector2(66, 66)
	flat.subdivide_width = 87
	flat.subdivide_depth = 87
	_dune_mat = _material("manta_dune")
	_dune = _thing(flat, _dune_mat, AABB(Vector3(-33, -40, -33), Vector3(66, 80, 66)))
	_dune.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for i in 2:
		_fountain.append(_spray([150, 420][i], [3.8, 3.0][i], [Vector2(2.6, 7.0), Vector2(0.10, 0.34)][i], i, [17.0, 24.0][i], [7.0, 9.8][i]))
		var m: ParticleProcessMaterial = _fountain[i].process_material
		m.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_RING
		m.emission_ring_axis = Vector3.UP
		m.emission_ring_height = 0.5
		m.emission_ring_radius = 6.0
		m.emission_ring_inner_radius = 1.0
		m.initial_velocity_min = 4.0
		m.initial_velocity_max = [19.0, 23.0][i]
		_fountain[i].explosiveness = 0.55
		(_fountain[i].material_override as ShaderMaterial).set_shader_parameter("u_warm", 0.9)
	for i in 4:
		for k in 2:
			var p := _spray([42, 70][k], [2.4, 1.8][k], [Vector2(1.8, 4.6), Vector2(0.07, 0.22)][k], k, [48.0, 52.0][k], [4.0, 9.0][k])
			(p.process_material as ParticleProcessMaterial).emission_sphere_radius = 3.0
			_splash.append(p)
	_boil = _spray(110, 1.5, Vector2(0.9, 2.6), 0, 40.0, 2.5)
	_falls = _spray(260, 2.2, Vector2(0.06, 0.20), 1, 20.0, 7.0)
	for p: GPUParticles3D in [_boil, _falls]:
		p.one_shot = false
		p.explosiveness = 0.0
		p.randomness = 1.0
	var b: ParticleProcessMaterial = _boil.process_material
	b.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	b.emission_box_extents = Vector3(3.6, 0.3, 1.6)
	b.initial_velocity_min = 0.8
	b.initial_velocity_max = 3.2
	(_boil.material_override as ShaderMaterial).set_shader_parameter("u_thick", 0.55)
	_falls.top_level = false
	var f: ParticleProcessMaterial = _falls.process_material
	f.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	f.emission_box_extents = Vector3(7.5, 0.2, 2.4)
	f.direction = Vector3.DOWN
	f.initial_velocity_min = 0.2
	f.initial_velocity_max = 1.4


func _thing(mesh: Mesh, look: ShaderMaterial, box: AABB) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = mesh
	m.material_override = look
	m.custom_aabb = box
	m.top_level = true
	m.visible = false
	m.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(m)
	return m


## Two sheets thrown from the wing tips and one of threads from the hind edge, in one mesh; see shaders/manta_sheet.gdshader.
static func _sheets() -> ArrayMesh:
	var at := PackedVector3Array()
	var uv := PackedVector2Array()
	var kind := PackedVector2Array()
	var idx := PackedInt32Array()
	for k in 3:
		var across: int = [14, 14, 56][k]
		var rows := 94 if k < 2 else 47
		var first := at.size()
		for j in rows + 1:
			for i in across + 1:
				at.append(Vector3.ZERO)
				uv.append(Vector2(float(j) / rows, float(i) / across))
				kind.append(Vector2(k, 0))
		for j in rows:
			for i in across:
				var a := first + j * (across + 1) + i
				idx.append_array([a, a + 1, a + across + 2, a, a + across + 2, a + across + 1])
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = at
	arr[Mesh.ARRAY_TEX_UV] = uv
	arr[Mesh.ARRAY_TEX_UV2] = kind
	arr[Mesh.ARRAY_INDEX] = idx
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return m


## Particles of sand. size: from, to, metres; grain: 1 for grains, 0 for puffs.
func _spray(amount: int, life: float, size: Vector2, grain: float, spread: float, fall: float) -> GPUParticles3D:
	var p := GPUParticles3D.new()
	p.amount = amount
	p.lifetime = life
	p.one_shot = true
	p.emitting = false
	p.explosiveness = 0.88
	p.local_coords = false
	p.fixed_fps = 0
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	p.visibility_aabb = AABB(Vector3(-30, -30, -30), Vector3(60, 60, 60))
	p.draw_pass_1 = Fx._quad()
	p.top_level = true
	var look := _material("manta_spray")
	look.render_priority = 2
	look.set_shader_parameter("u_drop", grain)
	p.material_override = look
	if grain > 0.5:
		p.transform_align = GPUParticles3D.TRANSFORM_ALIGN_Y_TO_VELOCITY
	var m := ParticleProcessMaterial.new()
	m.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	m.direction = Vector3.UP
	m.spread = spread
	m.gravity = Vector3(0, -fall, 0)
	m.scale_min = size.x
	m.scale_max = size.y
	m.lifetime_randomness = 0.4
	m.color_ramp = Fx._ramp(0 if grain > 0.5 else 5)
	if grain < 0.5:
		m.scale_curve = Fx._swell()
	p.process_material = m
	add_child(p)
	return p
