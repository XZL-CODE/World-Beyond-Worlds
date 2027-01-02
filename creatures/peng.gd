class_name Peng
extends Warden
## Peng, the great bird that Kun becomes at the end of the last world. 62 m from tip to tip, the whale's island still on its back.
##   var p := Peng.from_whale(whale)          in the middle of a leap: takes its place, its speed and whoever rides on it
##   await p.unfold()                         the change, 6 s; it keeps flying the way the leap went
##   await p.carry(Warden.path([...]), 60.0)  vast glides, a few great beats when it climbs; begins with the speed it has
## Without a whale (later rounds), as any warden:
##   p.world = self;  add_child(p);  await p.come(at, yaw);  await p.wait_for_rider();  await p.carry(...);  await p.go()
## Bones and feathers move in shaders/peng.gdshaderinc. Its middle is the whale's middle: island and seat are where they were.

signal unfolded

const LYING := 0.7                   ## height of its middle over the water when it rests there
const BEAT := 4.6                    ## seconds for one beat of the wings
const PLACES := 40                   ## of the air behind each tip
const EVERY := 0.12                  ## seconds between two of them
const LEVEL := -9.6                  ## the neck begins here, as in the shader
## Where the wing's joints are when it is spread, from the shoulder; as in the shader.
const SHOULDER := Vector3(3.3, 1.5, -6.6)
const REACH := 26.5                  ## from the shoulder to the tip of the longest feather
## Half width, top, underside and widest height of what lies in the water, every two metres from z -23; tools/bake/peng.py prints it.
const HULL: Array[Vector4] = [
	Vector4(0.00, 0.02, -0.72, -0.42), Vector4(0.00, 0.39, -0.71, -0.23), Vector4(0.00, 1.40, -0.62, 0.18), Vector4(0.00, 2.29, -0.80, 0.18),
	Vector4(0.00, 2.44, -0.96, 0.11), Vector4(0.00, 2.26, -1.14, 0.40), Vector4(0.39, 2.55, -2.39, 0.09), Vector4(4.05, 3.13, -3.80, -0.65),
	Vector4(4.80, 3.50, -4.53, -0.92), Vector4(4.84, 3.75, -4.81, -0.70), Vector4(4.79, 3.87, -4.78, -0.55), Vector4(4.64, 3.94, -4.38, -0.42),
	Vector4(4.43, 3.93, -3.92, -0.27), Vector4(4.08, 3.82, -3.37, -0.07), Vector4(3.65, 3.65, -2.85, 0.13), Vector4(3.15, 3.39, -2.31, 0.30),
	Vector4(2.62, 3.02, -1.48, 0.42), Vector4(1.97, 2.35, -0.12, 0.67), Vector4(0.00, 1.45, 0.70, 1.00), Vector4(0.00, 1.45, 0.70, 1.00),
	Vector4(0.00, 1.45, 0.70, 1.00), Vector4(0.00, 1.45, 0.70, 1.00), Vector4(0.00, 1.45, 0.70, 1.00), Vector4(0.00, 1.45, 0.70, 1.00)]

var data: PropData
var lying := false                   ## at rest on the water
var change := 2.0                    ## 0 still the whale .. 1 the bird; by 1.5 the light has gone out of the feathers
var lantern: Prop.Glow

var _skin: ShaderMaterial
var _feathers: ShaderMaterial
var _isle: ShaderMaterial
var _mesh: MeshInstance3D
var _body: StaticBody3D
var _foam: MeshInstance3D
var _foam_mat: ShaderMaterial
var _air: MeshInstance3D
var _air_mat: ShaderMaterial
var _stars: GPUParticles3D
var _splash: GPUParticles3D
var _splash_drops: GPUParticles3D

var _wing := PackedVector4Array()    ## as in the shader
var _neck := Vector4.ZERO
var _tail := Vector4(0.5, 0, 0, 0)
var _stroke := Vector4.ZERO          ## what is left of the whale's own movement
var _pose := Vector4.ZERO
var _fins := Vector4.ZERO
var _wet := 0.0
var _hang := Transform3D.IDENTITY    ## how the body rides on its own wingbeats
var _seat_at: Vector3
var _lamp_at: Vector3

var _beat := 0.0                     ## where in the beat
var _work := 0.0                     ## how wide the beat is, 0 a still glide .. 1
var _urge := 0.0                     ## seconds of beating it still wants, for no reason but its own
var _rest := 7.0                     ## until the next such wish
var _fold := 0.0
var _flare := 0.0                    ## wings held against the air, landing
var _sweep := 0.0                    ## drawn in, diving
var _pitch := 0.0
var _lean := 0.0                     ## towards someone who wants to climb on
var _climb := 0.0
var _look := Vector2.ZERO
var _glance := Vector2.ZERO
var _until_glance := 3.0
var _blink := 3.0
var _breath := 0.0
var _call := 0.0
var _stir := 0.0
var _moved := false
var _path := PackedVector4Array()
var _since := 0.0


func _init() -> void:
	super()
	name = "Peng"
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	data = PropData.of("peng")
	_skin = _material("peng")
	_feathers = _material("peng_feather")
	_isle = _material("whale_isle")
	_mesh = MeshInstance3D.new()
	_mesh.mesh = data.levels[0]
	for i in data.kinds[0].size():
		_mesh.set_surface_override_material(i, {peng = _skin, peng_feather = _feathers}.get(data.kinds[0][i], _isle))
	_mesh.custom_aabb = AABB(Vector3(-33, -24, -26), Vector3(66, 52, 54))
	add_child(_mesh)
	_seat_at = data.marks.seat.origin
	_lamp_at = data.marks.lantern.origin
	lantern = Prop.Glow.new()
	lantern.light_color = Color(1.0, 0.62, 0.28)
	lantern.omni_range = 9.0
	lantern.full = 1.6
	lantern.omni_attenuation = 1.4
	lantern.shadow_enabled = false
	lantern.add_to_group("evening")
	add_child(lantern)
	_body = StaticBody3D.new()
	_body.collision_layer = 0
	_body.collision_mask = 0
	for s in data.shapes:
		var c := CollisionShape3D.new()
		c.shape = s
		_body.add_child(c)
	add_child(_body)
	_wing.resize(6)
	_path.resize(PLACES * 2)
	_make_air()


func _ready() -> void:
	lantern.evening(World.evening)
	_process(0.0)


## ------------------------------------------------------------------ out of the whale

## The bird in the place of a leaping whale, still looking like it. Hides the whale and takes over its rider. Then: unfold().
static func from_whale(w: Whale) -> Peng:
	var p := Peng.new()
	p.world = w.world
	p.change = 0.0
	p.speed = maxf(w.speed, 9.0)
	p.effort = w.effort
	p._stroke = w._stroke
	p._pose = w._pose
	p._fins = w._fins
	p._wet = w.wet
	w.get_parent().add_child(p)
	p.global_transform = w.global_transform.orthonormalized()
	p._process(0.0)
	var rider: Player = w.world.player if w.world else null
	if rider and rider.mode == Player.Mode.RIDE and rider.seat == w.seat:
		rider.ride(p.seat)
		rider.cam.ride_distance = 26.0
	w.visible = false
	w.process_mode = Node.PROCESS_MODE_DISABLED
	return p


## Fins lengthen and break into feathers of light, the flukes open into a fan, the water on it falls away as stars.
## It flies on by itself: over the top of the leap, a breath without weight, then the wings take the air.
func unfold(seconds := 6.0) -> void:
	change = 0.0
	_stars.emitting = true
	_stars.amount_ratio = 1.0
	_call = 5.0
	Sound.play("whale", global_position, -2.0)
	var flat := -global_basis.z
	var head := atan2(-flat.x, -flat.z)
	var rise := asin(clampf(flat.y, -0.99, 0.99))
	var from := global_basis
	var v := speed
	var t := 0.0
	var cried := false
	while t < 1.0 and is_inside_tree():
		await frame()
		var dt := get_process_delta_time()
		t = minf(1.0, t + dt / seconds)
		change = t
		# the leap tires, the wings catch it, and it climbs on the first beat
		var up := lerpf(rise, -0.10, smoothstep(0.0, 0.52, t))
		up = lerpf(up, 0.26, smoothstep(0.55, 1.0, t))
		v = lerpf(v, lerpf(11.0, 19.0, smoothstep(0.45, 1.0, t)), 1.0 - exp(-dt * 0.9))
		var aim := Vector3(-sin(head) * cos(up), sin(up), -cos(head) * cos(up))
		global_position += aim * v * dt
		if world and world.sky:
			global_position.y = maxf(global_position.y, world.sky.water_level + 9.0)
		global_basis = from.slerp(Basis.looking_at(aim), smoothstep(0.0, 0.5, t)).orthonormalized()
		speed = v
		bank = 0.0
		effort = smoothstep(0.42, 0.62, t)
		if effort > 0.02 and _work < 0.05:
			_beat = PI * 0.12                    # wings high: the first thing they do is press down
		_climb = up
		_moved = true
		if t > 0.60 and not cried:
			cried = true
			call_out()
			Sound.play("gale", global_position, 0.0, 0.7)
			if world and world.player:
				world.player.cam.shake(0.16, 0.9)
	unfolded.emit()


## ------------------------------------------------------------------ what the story asks for

## Glides in from behind the place, low over the water, breaks with raised wings, slides to a halt and folds them like a swan. Looks along yaw.
func come(at: Vector3, yaw := 0.0) -> void:
	lying = false
	change = 2.0
	_firm(false)
	at.y = _water() + LYING
	const SECS := 10.4
	const LONG := 235.0
	const DOWN := 44.0               ## metres it slides
	var turn := Basis(Vector3.UP, yaw)
	var hand := 1.0 if _open_side(at, turn) else -1.0
	var place := func(d: float) -> Vector3:
		var k := maxf(d, 0.0) / LONG
		var up := 58.0 * pow(maxf(0.0, (d - DOWN) / (LONG - DOWN)), 1.45)
		return at + turn * Vector3(hand * 88.0 * pow(k, 2.3), up, d)
	var last: Vector3 = place.call(LONG)
	global_position = last
	_forget_air()
	_fold = 0.0
	call_out()
	var t := 0.0
	var touched := false
	var aim: Vector3 = (place.call(LONG - 4.0) - last).normalized()
	while t < 1.0 and is_inside_tree():
		await frame()
		var dt := get_process_delta_time()
		t = minf(1.0, t + dt / SECS)
		var d := LONG * pow(1.0 - t, 1.72)
		var p: Vector3 = place.call(d)
		var ahead: Vector3 = place.call(maxf(d - 5.0, -5.0)) - p
		if d < 3.0:
			ahead = turn * Vector3.FORWARD
		var was := aim
		aim = aim.slerp(ahead.normalized(), 1.0 - exp(-dt * 3.0)).normalized()
		_steer(aim, was, p.distance_to(last) / maxf(dt, 0.001), dt)
		last = p
		_flare = lerpf(_flare, smoothstep(96.0, 58.0, d) * smoothstep(DOWN * 0.35, DOWN * 0.95, d), 1.0 - exp(-dt * 3.0))
		effort = 0.75 * smoothstep(78.0, 66.0, d) * smoothstep(38.0, 52.0, d)
		global_position = p + Vector3.UP * _heave() * smoothstep(DOWN, 0.0, d)
		if d < DOWN and not touched:
			touched = true
			_strike(1.0)
		if touched:
			_stir = maxf(_stir, clampf(speed / 12.0, 0.0, 1.0))
		_moved = true
	lying = true
	speed = 0.0
	await _pause(3.0)                    # the wings are folded away
	_firm(true)
	woke.emit()


## Waits until the traveller has come to its shoulder and climbed on. It lowers itself a little, and looks at them first.
func wait_for_rider() -> void:
	var p := world.player
	var spot := Spot.new("ui.use.ride", 3.6)
	spot.rank = 2
	add_child(spot)
	spot.on_use = func() -> void:
		if await world.set_off():
			await _climb_on(p)
	while not carries(p) and is_inside_tree():
		# the way up is at either shoulder, wherever one stands
		var q := to_local(p.global_position)
		var side := 1.0 if q.x >= 0.0 else -1.0
		spot.position = Vector3(side * 6.4, 0.6 - LYING, clampf(q.z, -10.5, -4.5))
		_lean = lerpf(_lean, side * smoothstep(16.0, 6.0, Vector2(q.x, q.z + 8.0).length()), 1.0 - exp(-get_process_delta_time() * 1.2))
		await frame()
	spot.queue_free()
	mounted.emit()


## Flies along a curve with whoever sits on it. If the curve begins elsewhere it first makes its way there.
func carry(curve: Curve3D, seconds: float, ease_in := true, ease_out := true) -> void:
	_firm(false)
	var way := curve
	if curve.sample_baked(0.0).distance_to(global_position) > 0.5:
		way = curve.duplicate()
		way.add_point(global_position, Vector3.ZERO, -global_basis.z * clampf(speed * 1.5, 8.0, 40.0), 0)
	if lying:
		lying = false
		_work = maxf(_work, 0.4)
		_beat = PI * 1.1                        # unfolding, the wings come up first
	await follow(way, seconds, ease_in, ease_out)


## As every warden does it, but it keeps the speed it has, and leans as hard as the turn asks.
func follow(curve: Curve3D, seconds: float, ease_in := true, ease_out := true) -> void:
	var long := curve.get_baked_length()
	var from := 0.0 if ease_in and speed < 3.0 else 1.0
	if speed >= 3.0:
		from = minf(speed * seconds / long, 2.4)
	elif ease_in:
		from = 0.0
	elif ease_out:
		from = 1.6
	var to := 0.0 if ease_out else lerpf(1.6, 1.0, minf(from, 1.0))
	var t := 0.0
	var last := global_position
	var aim := -global_basis.z.normalized()
	while t < 1.0 and is_inside_tree():
		await frame()
		var dt := get_process_delta_time()
		t = minf(1.0, t + dt / seconds)
		# from 0 to 1 with these slopes at the ends
		var k := t * (from + t * (3.0 - 2.0 * from - to + t * (from + to - 2.0)))
		var p := curve.sample_baked(k * long, true)
		var ahead := curve.sample_baked(minf(k * long + 9.0, long), true) - p
		if ahead.length() < 2.0:
			ahead = aim
		var was := aim
		aim = aim.slerp(ahead.normalized(), 1.0 - exp(-dt * 1.8)).normalized()
		global_position = p
		_steer(aim, was, p.distance_to(last) / maxf(dt, 0.001), dt)
		effort = lerpf(effort, clampf(0.12 + aim.y * 1.5 + 0.5 * smoothstep(9.0, 3.0, speed), 0.0, 1.0), 1.0 - exp(-dt * 1.1))
		last = p
		_moved = true


## Lifts off and is gone into the haze.
func go() -> void:
	if world and world.player:
		world.player.cam.ride_distance = 10.0
	var a := -global_basis.z
	a.y = 0.0
	a = a.normalized()
	var side := a.cross(Vector3.UP)
	var p := global_position
	await carry(Warden.path([p, p + a * 50.0 + Vector3.UP * 5.0, p + a * 130.0 + side * 24.0 + Vector3.UP * 34.0, p + a * 230.0 + side * 110.0 + Vector3.UP * 90.0,
		p + a * 300.0 + side * 280.0 + Vector3.UP * 170.0, p + a * 330.0 + side * 560.0 + Vector3.UP * 260.0]), 34.0, true, false)
	visible = false


## Its voice.
func call_out() -> void:
	_call = 3.2
	Sound.play("peng", global_position, 2.0)


## Where the tip of a wing is now, in its own space. side: 1 right, -1 left.
func tip(side: float) -> Vector3:
	var i := 0 if side > 0.0 else 3
	var up := _wing[i + 1]
	var turn := (_wing[i].x + _wing[i].y + _wing[i].z) / 3.0
	var out := REACH * cos(turn * 0.8) * (1.0 - 0.8 * _fold)
	var a := _arc(out, up.x, up.y, 11.0, up.z)
	return _hang * (SHOULDER + Vector3(a.x, a.y + up.w * 7.0, 4.0 + REACH * sin(turn * 0.8))) * Vector3(side, 1, 1)


## ------------------------------------------------------------------ every frame

func _process(delta: float) -> void:
	var soon := 1.0 - exp(-delta * 1.4)
	if change >= 1.0 and change < 2.0:
		change = minf(2.0, change + delta / 4.0)
	if lying:
		global_position.y = _water() + LYING + _heave()
		_climb = 0.0
	if not _moved:
		speed = lerpf(speed, 0.0, soon)
		bank = lerpf(bank, 0.0, soon)
		effort = lerpf(effort, 0.0, soon)
	_moved = false
	_beat_wings(delta)
	_hold_head(delta)
	_ride_the_beat(delta)
	_show()
	_shed(delta)
	_on_water(delta)


## The beat itself: down slowly with all its weight, up quicker with the wrists drawn in. When nothing asks for it, it glides.
func _beat_wings(delta: float) -> void:
	var soon := 1.0 - exp(-delta * 1.4)
	_rest -= delta
	if _rest < 0.0 and not lying:
		_rest = randf_range(11.0, 19.0)
		_urge = BEAT * (1.0 if randf() < 0.6 else 2.0)
	_urge = maxf(0.0, _urge - delta)
	var want := smoothstep(0.22, 0.62, effort)
	if _urge > 0.0:
		want = maxf(want, 0.55)
	if lying or change < 0.35:
		want = 0.0
	_work = lerpf(_work, want, 1.0 - exp(-delta * (1.1 if want > _work else 0.6)))
	var before := _beat
	_beat += delta * TAU / BEAT * lerpf(0.86, 1.12, _work)
	if before < PI * 0.5 and _beat >= PI * 0.5 and _work > 0.25:
		Sound.play("gale", global_position, lerpf(-16.0, -5.0, _work), 0.62)
	_beat = fmod(_beat, TAU)
	_fold = move_toward(_fold, 1.0 if lying else 0.0, delta / 2.6)
	_sweep = lerpf(_sweep, smoothstep(-0.18, -0.65, _climb), soon * 0.6)
	var ph := _beat + 0.22 * sin(_beat)          # down takes longer than up
	var a := _work
	var up_now := maxf(cos(ph), 0.0) * a
	var press := maxf(-cos(ph - 0.35), 0.0) * a
	var still := sin(Sky3D.clock * 0.43) * 0.5 + sin(Sky3D.clock * 0.27 + 2.0) * 0.5
	var fold := smoothstep(0.0, 1.0, _fold)
	for i in 2:
		var side := 1.0 if i == 0 else -1.0
		var steer := bank * side                 # the inner wing gives way, the outer one holds
		var turn := Vector3(0.05 * up_now + 0.30 * _sweep, -0.10 * up_now - 0.34 * _sweep, 0.34 * up_now + 0.62 * _sweep)
		turn = turn.lerp(Vector3(1.35, -0.95, 1.15), fold)
		_wing[i * 3] = Vector4(turn.x, turn.y, turn.z, fold)
		var raised := 0.15 + 0.03 * still + a * 0.43 * sin(ph) + 0.30 * _flare - 0.06 * steer
		var inner := -0.004 + a * 0.017 * sin(ph - 0.6) + 0.004 * _flare
		var outer := -0.026 + 0.004 * still + a * 0.036 * sin(ph - 1.25) + 0.012 * _flare
		var bent := 0.05 + 0.13 * press + 0.05 * _flare + 0.02 * absf(steer) - 0.05 * up_now
		var rest := Vector3(-0.95 - absf(_lean) * 0.05, -0.12, -0.10)
		_wing[i * 3 + 1] = Vector4(lerpf(raised, rest.x, fold), lerpf(inner, rest.y, fold), lerpf(outer, rest.z, fold), bent * (1.0 - fold))
		var twist := a * 0.10 * cos(ph) + 0.20 * _flare - 0.10 * steer
		_wing[i * 3 + 2] = Vector4(twist, twist * 1.3 - 0.03, (0.25 + 0.9 * smoothstep(6.0, 26.0, speed) + 1.2 * _flare) * (1.0 - fold), 0.35 + 0.4 * _flare - 0.5 * up_now - 0.6 * _sweep)
	var spread := 0.42 + 0.40 * _flare + 0.22 * absf(bank) + 0.20 * press - 0.22 * _sweep
	if change < 2.0:
		spread = lerpf(0.95, spread, smoothstep(1.0, 2.0, change))
	_tail = _tail.lerp(Vector4(lerpf(spread, 0.22, fold), lerpf(0.05 * a * sin(ph - 1.6) - 0.16 * _flare + 0.10 * _climb, 0.10, fold), -bank * 0.55, 0), 1.0 - exp(-delta * 2.5))


## Head level whatever the body does; it looks into its turns, now and then aside, and at whoever comes near.
func _hold_head(delta: float) -> void:
	_until_glance -= delta
	if _until_glance < 0.0:
		_until_glance = randf_range(2.5, 7.0)
		_glance = Vector2(randf_range(-0.5, 0.5), randf_range(-0.08, 0.12)) * (1.0 if lying else 0.45)
	var to := _glance
	if not lying:
		to.x += clampf(-bank * 0.7, -0.5, 0.5)
	if lying and world and world.player and world.player.mode != Player.Mode.RIDE:
		var q := to_local(world.player.global_position) - Vector3(0, 3.0, -14.0)
		if q.length() < 45.0:
			to = Vector2(clampf(atan2(q.x, -q.z), -1.35, 1.35), -0.14) + _glance * 0.12
	_look = _look.lerp(to, 1.0 - exp(-delta * 1.1))
	var sit := smoothstep(0.35, 1.0, _fold)
	var up := lerpf(0.10 - _pitch * 0.8 + _look.y + 0.10 * _flare, 1.05 + _look.y - 0.18 * absf(_lean), sit)
	_neck = Vector4(up, _look.x, lerpf(0.9, 0.90, sit), 0.10 + 0.25 * _flare)
	_call = maxf(0.0, _call - delta)
	_pose.w = lerpf(_pose.w, 0.20 * smoothstep(0.0, 1.0, _call) if _call > 0.0 else 0.012, 1.0 - exp(-delta * 3.0))
	_blink -= delta
	if _blink < 0.0:
		_blink = randf_range(3.0, 9.0)
	_breath = fmod(_breath + delta * (0.7 + 0.5 * _work), TAU)


## The body hangs between its wings: it rises as they press down. The rider feels it, and no more.
func _ride_the_beat(delta: float) -> void:
	var ph := _beat + 0.22 * sin(_beat)
	var soon := 1.0 - exp(-delta * 1.6)
	_pitch = lerpf(_pitch, 0.24 * _flare + 0.02 * _work * sin(ph), soon)
	_hang.origin = Vector3(0, 0.55 * _work * cos(ph + 0.3), 0)
	_hang.basis = Basis(Vector3.RIGHT, _pitch + (0.012 * sin(Sky3D.clock * 0.5) if lying else 0.0)) * Basis(Vector3.BACK, -_lean * 0.05 if lying else 0.0)
	# what the whale was still doing runs out
	var left := exp(-delta * 1.1)
	if change < 2.0:
		_stroke.x = fmod(_stroke.x + delta * 1.2, TAU)
		_stroke.y *= left
		_stroke.w *= left
		_pose = Vector4(_pose.x * left, _pose.y * left, _pose.z * left, _pose.w)
		_fins = _fins.lerp(Vector4(0.42 * smoothstep(0.1, 0.4, change), 0.0, 0.0, 0.0), 1.0 - exp(-delta * 1.2))
	else:
		_stroke = Vector4.ZERO
		_pose = Vector4(0, 0, 0, _pose.w)
	_fins.w = sin(_breath)
	_wet = maxf(0.15 if lying else 0.0, _wet - delta / 14.0)
	var s := _hang * _spine(_seat_at.z)
	seat.transform = Transform3D(s.basis, s * Vector3(_seat_at.x, _seat_at.y, 0.0))
	lantern.position = _hang * _spine(_lamp_at.z) * Vector3(_lamp_at.x, _lamp_at.y, 0.0)
	_mesh.transform = _hang
	_body.transform = _hang


func _show() -> void:
	var rider := Vector4.ZERO
	if world and world.player and world.player.mode == Player.Mode.RIDE and world.player.seat == seat:
		var at := seat.global_position + seat.global_basis.y * 0.8
		var cam := get_viewport().get_camera_3d()
		# only for the free eye: in a picture from further off it would be a hole
		rider = Vector4(at.x, at.y, at.z, smoothstep(36.0, 30.0, cam.global_position.distance_to(at)) if cam else 1.0)
	for m: ShaderMaterial in [_skin, _feathers]:
		m.set_shader_parameter("u_wing", _wing)
		m.set_shader_parameter("u_neck", _neck)
		m.set_shader_parameter("u_tail", _tail)
		m.set_shader_parameter("u_change", change)
		m.set_shader_parameter("u_rider", rider)
	for m: ShaderMaterial in [_skin, _feathers, _isle]:
		m.set_shader_parameter("u_stroke", _stroke)
		m.set_shader_parameter("u_pose", _pose)
		m.set_shader_parameter("u_fins", _fins)
		m.set_shader_parameter("u_wet", _wet)
	_skin.set_shader_parameter("u_calm", 1.0 - 0.85 * smoothstep(0.24, 0.10, _blink))


## ------------------------------------------------------------------ air, stars, water

## Air rolls off the tips, more of it the harder they press; stars come loose.
func _shed(delta: float) -> void:
	var press := maxf(-cos(_beat + 0.22 * sin(_beat) - 0.35), 0.0) * _work
	var much := clampf((0.16 + 0.9 * press + 0.5 * absf(bank) + 0.7 * _flare) * smoothstep(5.0, 13.0, speed), 0.0, 1.0) * smoothstep(0.7, 1.0, change) * (1.0 - _fold)
	_since += delta
	var step := _since >= EVERY
	if step:
		_since = fmod(_since, EVERY)
	for w in 2:
		var at := global_transform * tip(1.0 if w == 0 else -1.0)
		var first := w * PLACES
		if step:
			for i in range(first + PLACES - 1, first + 1, -1):
				_path[i] = _path[i - 1]
			_path[first + 1] = Vector4(at.x, at.y, at.z, much)
		_path[first] = Vector4(at.x, at.y, at.z, much)
	_air.visible = change > 0.7 and _fold < 0.95
	if _air.visible:
		_air_mat.set_shader_parameter("u_path", _path)
		_air_mat.set_shader_parameter("u_since", _since / EVERY)
	var falling := smoothstep(0.0, 0.06, change) * smoothstep(1.5, 0.8, change) if change < 1.5 else 0.035 + 0.12 * press
	_stars.emitting = not lying and falling > 0.0
	_stars.amount_ratio = clampf(falling, 0.02, 1.0)
	var shape: ParticleProcessMaterial = _stars.process_material
	shape.emission_box_extents = Vector3(lerpf(5.0, 24.0, smoothstep(0.2, 0.8, change)), 0.8, 9.0)


func _forget_air() -> void:
	for w in 2:
		var at := global_transform * tip(1.0 if w == 0 else -1.0)
		for i in PLACES:
			_path[w * PLACES + i] = Vector4(at.x, at.y, at.z, 0.0)


func _on_water(delta: float) -> void:
	var level := _water()
	var near := absf(global_position.y - level) < 6.0
	_foam.visible = near and change >= 1.0
	if not _foam.visible:
		return
	_stir = lerpf(_stir, clampf(speed / 9.0, 0.10 if lying else 0.0, 1.0), 1.0 - exp(-delta * 0.5))
	_foam.global_transform = Transform3D(Basis(Vector3.UP, global_rotation.y), Vector3(global_position.x, level, global_position.z))
	_foam_mat.set_shader_parameter("u_into", (global_transform * _hang).affine_inverse())
	_foam_mat.set_shader_parameter("u_stir", _stir)


## The breast meets the water.
func _strike(big: float) -> void:
	var at := global_transform * Vector3(0, 0, -8.0)
	at.y = _water()
	for p: GPUParticles3D in [_splash, _splash_drops]:
		p.global_position = at
		p.restart()
	Sound.play("splash", at, 4.0 * big)
	if world and world.player and world.player.global_position.distance_to(at) < 120.0:
		world.player.cam.shake(0.10 * big, 0.7)


func _water() -> float:
	return world.sky.water_level if world and world.sky else 0.0


func _heave() -> float:
	return 0.06 * sin(Sky3D.clock * 0.62) + 0.03 * sin(Sky3D.clock * 0.35 + 1.0)


## ------------------------------------------------------------------ the traveller

## From the water onto the shoulder of the folded wing, and from there to the nape: a second.
func _climb_on(p: Player) -> void:
	var from := p.global_transform
	var side := 1.0 if to_local(from.origin).x >= 0.0 else -1.0
	var hop := Node3D.new()
	hop.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(hop)
	hop.global_transform = from
	p.ride(hop)
	p.cam.ride_distance = 26.0
	Sound.play("jump", from.origin, -6.0)
	var step := _hang * Vector3(side * 3.9, 2.75, -8.2)
	var turned := seat.global_basis.orthonormalized()
	var t := 0.0
	var stepped := false
	while t < 1.0 and is_inside_tree():
		await frame()
		t = minf(1.0, t + get_process_delta_time() / 1.15)
		var way := global_transform * step
		if t < 0.52:
			var k := t / 0.52
			var at := from.origin.lerp(way, k)
			at.y += 4.4 * k * (1.0 - k)
			hop.global_transform = Transform3D(from.basis.orthonormalized().slerp(turned, k * 0.6), at)
		else:
			if not stepped:
				stepped = true
				Sound.play("land", way, -9.0)
			var k := (t - 0.52) / 0.48
			var at := way.lerp(seat.global_position, smoothstep(0.0, 1.0, k))
			at.y += 2.4 * k * (1.0 - k)
			hop.global_transform = Transform3D(from.basis.orthonormalized().slerp(turned, 0.6 + 0.4 * k), at)
	p.ride(seat)
	hop.queue_free()
	_lean = 0.0
	Sound.play("land", p.global_position, -8.0)


func _firm(on: bool) -> void:
	_body.collision_layer = 2 if on else 0


## ------------------------------------------------------------------ small sums

## Faces the way it goes and leans into the turn as much as its speed asks.
func _steer(aim: Vector3, was: Vector3, fast: float, dt: float) -> void:
	var turn := Vector2(was.x, was.z).angle_to(Vector2(aim.x, aim.z)) / maxf(dt, 0.001) if absf(aim.y) < 0.96 else 0.0
	bank = lerpf(bank, clampf(atan(turn * maxf(fast, 6.0) / 9.8) * 0.9, -0.85, 0.85), 1.0 - exp(-dt * 1.3))
	speed = lerpf(speed, fast, 1.0 - exp(-dt * 4.0))
	_climb = aim.y
	var up := Vector3.UP if absf(aim.y) < 0.96 else global_basis.y
	var to := Basis.looking_at(aim, up).rotated(aim, bank)
	global_basis = global_basis.orthonormalized().slerp(to, 1.0 - exp(-dt * 3.5)).orthonormalized()


## The middle of the whale's body z metres behind its middle, as long as something of it is left; the shader has the same sums.
func _line(z: float) -> Vector2:
	var k := clampf((z + 10.0) / 33.0, 0.0, 1.0)
	var s := _stroke.y * ((0.06 + 0.94 * k * k) * sin(_stroke.x - z * 0.105) - 0.05 * sin(_stroke.x + 1.6))
	var h := minf(z + 4.0, 0.0)
	var b := z * z * 0.01
	return Vector2(_pose.x * b * (1.0 if z > 0.0 else 0.45), s + _pose.y * b + _pose.z * h * h * 0.01)


func _spine(z: float) -> Transform3D:
	var a := _line(z)
	var d := (_line(z + 0.4) - _line(z - 0.4)) / 0.8
	var back := Vector3(d.x, d.y, 1.0).normalized()
	var right := Vector3(back.z, 0.0, -back.x).normalized()
	return Transform3D(Basis(right, back.cross(right), back), Vector3(a.x, a.y, z))


static func _leg(l: float, a: float, k: float) -> Vector3:
	k = 1e-3 if absf(k) < 1e-3 else k
	return Vector3((sin(a + k * l) - sin(a)) / k, (cos(a) - cos(a + k * l)) / k, a + k * l)


static func _arc(x: float, a: float, k1: float, x1: float, k2: float) -> Vector2:
	var p := _leg(clampf(x, 0.0, x1), a, k1)
	var q := _leg(maxf(x - x1, 0.0), p.z, k2)
	return Vector2(p.x + q.x, p.y + q.y)


## Which side has more room to come in from: the one further from the middle of the world.
func _open_side(at: Vector3, turn: Basis) -> bool:
	return (at + turn * Vector3(90, 0, 200)).length() > (at + turn * Vector3(-90, 0, 200)).length()


func _pause(seconds: float) -> void:
	var t := 0.0
	while t < seconds and is_inside_tree():
		await frame()
		t += get_process_delta_time()


## ------------------------------------------------------------------ making it

static func _material(kind: String) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/%s.gdshader" % kind)
	return m


func _make_air() -> void:
	const ACROSS := 6
	var v := PackedVector3Array()
	var uv := PackedVector2Array()
	var idx := PackedInt32Array()
	for i in PLACES * 2:
		for j in ACROSS + 1:
			v.append(Vector3.ZERO)
			uv.append(Vector2(j * 2.0 / ACROSS - 1.0, i))
			if (i + 1) % PLACES != 0 and j < ACROSS:
				var k := i * (ACROSS + 1) + j
				idx.append_array([k, k + 1, k + ACROSS + 2, k, k + ACROSS + 2, k + ACROSS + 1])
	_air_mat = _material("peng_air")
	_air_mat.render_priority = 1
	_air = _sheet(Quads.from_arrays(v, idx, {Mesh.ARRAY_TEX_UV: uv}), _air_mat, AABB(Vector3(-2000, -500, -2000), Vector3(4000, 2500, 4000)))
	var sheet := PlaneMesh.new()
	sheet.size = Vector2(46, 72)
	sheet.subdivide_width = 22
	sheet.subdivide_depth = 35
	_foam_mat = _material("whale_foam")
	_foam_mat.render_priority = 1
	_foam_mat.set_shader_parameter("u_hull", HULL)
	_foam = _sheet(sheet, _foam_mat, AABB(Vector3(-23, -3, -36), Vector3(46, 6, 72)))
	_stars = _drops(420, 3.6, Vector2(0.10, 0.34), "peng_star")
	_stars.one_shot = false
	_stars.explosiveness = 0.0
	_stars.randomness = 1.0
	_stars.visibility_aabb = AABB(Vector3(-60, -60, -60), Vector3(120, 100, 160))
	var m: ParticleProcessMaterial = _stars.process_material
	m.direction = Vector3.DOWN
	m.spread = 60.0
	m.initial_velocity_min = 0.3
	m.initial_velocity_max = 2.4
	m.gravity = Vector3(0, -3.2, 0)
	m.damping_min = 0.4
	m.damping_max = 1.2
	_splash = _drops(60, 2.6, Vector2(2.0, 5.0), "whale_spray")
	_splash_drops = _drops(110, 2.0, Vector2(0.14, 0.40), "whale_spray")
	(_splash_drops.material_override as ShaderMaterial).set_shader_parameter("u_drop", 1.0)
	_splash_drops.transform_align = GPUParticles3D.TRANSFORM_ALIGN_Y_TO_VELOCITY
	for p: GPUParticles3D in [_splash, _splash_drops]:
		p.top_level = true
		var s: ParticleProcessMaterial = p.process_material
		s.emission_ring_axis = Vector3.UP
		s.emission_ring_height = 0.6
		s.emission_ring_radius = 5.0
		s.emission_ring_inner_radius = 3.0
		s.direction = Vector3.UP
		s.spread = 34.0
		s.initial_velocity_min = 3.0
		s.initial_velocity_max = 11.0
		s.gravity = Vector3(0, -9.4, 0)


func _sheet(mesh: Mesh, look: Material, box: AABB) -> MeshInstance3D:
	var s := MeshInstance3D.new()
	s.mesh = mesh
	s.material_override = look
	s.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	s.custom_aabb = box
	s.top_level = true
	s.visible = false
	add_child(s)
	return s


func _drops(amount: int, life: float, size: Vector2, look: String) -> GPUParticles3D:
	var p := GPUParticles3D.new()
	p.amount = amount
	p.lifetime = life
	p.one_shot = true
	p.emitting = false
	p.explosiveness = 0.86
	p.local_coords = false
	p.fixed_fps = 0
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.visibility_aabb = AABB(Vector3(-22, -10, -22), Vector3(44, 50, 44))
	p.draw_pass_1 = Fx._quad()
	var mat := _material(look)
	mat.render_priority = 2
	p.material_override = mat
	var m := ParticleProcessMaterial.new()
	m.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX if look == "peng_star" else ParticleProcessMaterial.EMISSION_SHAPE_RING
	m.scale_min = size.x
	m.scale_max = size.y
	m.lifetime_randomness = 0.4
	m.color_ramp = Fx._ramp(0)
	p.process_material = m
	add_child(p)
	return p
