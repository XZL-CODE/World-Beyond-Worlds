class_name Dragon
extends Warden
## The ink dragon 墨龙, warden of the fifth world: seventy metres of brush and ink that begin as a painting without eyes.
##   var d := Dragon.new();  d.world = self;  add_child(d)
##   d.lie_on(Transform3D(...))                flat on a rock face; a second number makes it another width than 44 m
##   await d.dot(0);  await d.dot(1)           its eyes; ink runs through it, it is awake
##   await d.come(place("dragon_gate"), yaw)   pours itself out of the rock, once round the place, and lays its neck down there
##   await d.wait_for_rider();  await d.carry(Warden.path([...]), 60.0);  await d.go()
## Faces -z. The origin is where the head joins the neck, just before the rider: the body behind it follows the way the head has gone,
## like a train. The line it hangs on is laid here every frame and bent in shaders/dragon.gdshaderinc; spine() is the same sum.

const KNOTS := 48                    ## places of the line, STEP metres apart, the first at the nose
const STEP := 1.5
const FIRST := -7.5
const NECK := 5                      ## the knot in the origin
const LONG := 62.5                   ## from the neck to the tail
const WIDE := 31.0                   ## how wide the painting is where the dragon is as large as life
const LYING := 1.45                  ## how high the neck joint is over the ground when the chin rests on it
const TRAIL := 32                    ## places of a ribbon of ink, as in shaders/dragon_ink.gdshader
const INKY := 0.16                   ## seconds from one place of a ribbon to the next
## The painting: the way of the body from the neck to the tail, seen from in front, metres to the right and up.
const DRAWN: Array[Vector2] = [Vector2(2.4, 3.2), Vector2(7.6, 4.4), Vector2(12.6, 7.6), Vector2(17.6, 6.8), Vector2(20.4, 1.6), Vector2(18.2, -4.6), Vector2(12.0, -7.4),
	Vector2(4.6, -6.8), Vector2(-2.6, -6.4), Vector2(-9.6, -8.4), Vector2(-15.8, -6.4), Vector2(-17.6, -0.4), Vector2(-14.0, 4.6), Vector2(-8.2, 6.4), Vector2(-5.2, 10.4)]

var data: PropData
var lying := false                   ## neck on the ground, ready for a rider
var painted := false                 ## still on the rock
var mouth := 0.13                    ## how far open, radians
var wet := 0.0                       ## 0 dry brush .. 1 wet ink

var _mats: Array[ShaderMaterial] = []
var _mesh: MeshInstance3D
var _ghost: MeshInstance3D
var _ink: MeshInstance3D
var _ink_mat: ShaderMaterial
var _body: StaticBody3D
var _way := PackedVector3Array()     ## where the neck has been, oldest first
var _pressed := PackedFloat32Array() ## how flat the body is there
var _line := PackedVector4Array()    ## in its own space
var _up := PackedVector4Array()
var _slack := PackedFloat32Array()   ## how much of the way each piece takes, less where it swings
var _aside := PackedVector3Array()   ## how far each piece swings out of its way
var _back := PackedVector3Array()    ## which way its back looks
var _free := PackedVector3Array()    ## the line in the world
var _small := 1.0                    ## size of the painting
var _out := Vector3.BACK             ## out of the rock
var _plane := Vector3.ZERO           ## a place on it
var _peel := 0.0                     ## how far the near coil has come off the rock
var _breathe := 0.0                  ## the painting's first breath
var _leave := 0.0                    ## how far the head has come off
var _wave := 0.0
var _swing := 0.0                    ## how widely the body swings
var _airborne := 0.0                 ## 0 waiting .. 1 under way
var _drawn_pose := Basis.IDENTITY    ## of the head in the painting
var _turned := 1.0                   ## out of the pose where the last movement began
var _from := Basis.IDENTITY
var _head := Vector2.ZERO            ## the head turned aside and up, radians
var _heading := Vector3.FORWARD
var _lead := Vector2.ZERO
var _lids := 0.0
var _blink := 3.0
var _call := 0.0
var _breath := 4.0
var _ring := Vector2(-20.0, 0.0)
var _eyes := Vector2.ZERO
var _gone := 0.0
var _legs: Array[Vector4] = []
var _ground := false                 ## the ground is near: stay above it
var _moved := false
var _drops := PackedVector4Array()
var _since := 0.0


func _init() -> void:
	super()
	name = "Dragon"
	process_priority = -10           # before the rider, who would trail behind it otherwise
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	data = PropData.of("dragon")
	_mats = [_material("dragon"), _material("dragon_hair")]
	_mesh = _dress(_mats)
	add_child(_mesh)
	_line.resize(KNOTS)
	_up.resize(KNOTS)
	_free.resize(KNOTS)
	_slack.resize(KNOTS)
	_slack.fill(1.0)
	_aside.resize(KNOTS)
	_back.resize(KNOTS)
	for i in 4:
		_legs.append(Vector4.ZERO)
	_make_body()
	_make_ink()


func _ready() -> void:
	if _way.is_empty():
		_start_from_behind()
	_lay(0.0)


## ------------------------------------------------------------------ what the story asks for

## Paints it on a rock face: at's xy plane, middle in the middle, seen from its -z side.
func lie_on(at: Transform3D, wide := 44.0) -> void:
	painted = true
	lying = false
	_small = wide / WIDE
	_out = -at.basis.z.normalized()
	_plane = at.origin + _out * 0.12
	var right := -at.basis.x.normalized()
	var up := at.basis.y.normalized()
	var c := Curve3D.new()
	c.bake_interval = 0.25
	for i in DRAWN.size():
		var a := DRAWN[maxi(i - 1, 0)]
		var b := DRAWN[mini(i + 1, DRAWN.size() - 1)]
		var d := (b - a) * 0.18
		c.add_point(Vector3(DRAWN[i].x, DRAWN[i].y, 0), Vector3(-d.x, -d.y, 0), Vector3(d.x, d.y, 0))
	var full := c.get_baked_length() / LONG
	_way.clear()
	_pressed.clear()
	for i in 141:
		var p := c.sample_baked((1.0 - i / 140.0) * full * LONG, true) / full * _small
		_way.append(_plane + right * p.x + up * p.y)
		_pressed.append(1.0)
	var back := (_way[_way.size() - 4] - _way[_way.size() - 1]).normalized()
	var over := _out.cross(back).normalized()
	_drawn_pose = Basis(over.cross(back), over, back)
	global_transform = Transform3D(_drawn_pose, _way[_way.size() - 1])
	_leave = 0.0
	_peel = 0.0
	wet = 0.0
	_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if is_inside_tree():
		_lay(0.0)


## Gives it an eye: 0 its right, 1 its left. The ink runs out from it through the whole body.
func dot(eye: int) -> void:
	var at := eye_at(eye)
	Sound.note("n_drum", 0 if eye == 0 else 3, at, 2.0)
	Fx.burst("ink", at, {size = 1.4, dir = _out})
	var was := wet
	var t := 0.0
	while t < 1.0 and is_inside_tree():
		await frame()
		t = minf(1.0, t + get_process_delta_time() / 2.6)
		_eyes[eye] = smoothstep(0.0, 0.16, t)
		_ring = Vector2(lerpf(2.0, 78.0, t * t * (2.0 - t)), smoothstep(0.02, 0.12, t) * smoothstep(1.0, 0.8, t))
		wet = lerpf(was, 0.45 if _eyes[1 - eye] < 0.5 else 1.0, smoothstep(0.1, 1.0, t))
		_breathe = maxf(_breathe, 0.35 * sin(PI * t))


## Where an eye is: 0 its right, 1 its left.
func eye_at(eye: int) -> Vector3:
	return global_position + _head_basis() * (data.marks["eye_l" if eye else "eye_r"].origin as Vector3) * (_small if painted else 1.0)


## Out of the rock, through the air, once round this place, and down with the neck where one can climb on.
func come(at: Vector3, yaw := 0.0) -> void:
	lying = false
	at.y = _floor(at) if world and absf(_floor(at) - at.y) < 3.0 else at.y
	_eyes = Vector2.ONE
	wet = 1.0
	if painted:
		await _wake()
	elif _way.is_empty():
		_start_from_behind()
	call_out()
	var facing := Basis(Vector3.UP, yaw)
	var end := at + Vector3.UP * LYING
	var way := _way_round(end, facing)
	_from = global_basis
	_turned = 0.0
	_ground = true
	_ink.visible = true
	await follow(way, 10.5)
	painted = false
	_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	_from = global_basis
	var t := 0.0
	while t < 1.0 and is_inside_tree():
		await frame()
		t = minf(1.0, t + get_process_delta_time() / 1.2)
		global_basis = _from.slerp(facing, smoothstep(0.0, 1.0, t)).orthonormalized()
		global_position = global_position.lerp(end, t)
	_turned = 1.0
	lying = true
	_solid(true)
	Sound.play("land", at, 2.0, 0.6)
	Fx.burst("dust", at + facing * Vector3(0, 0.2, -4), {size = 3.0})


## Waits until the traveller has climbed up behind its horns.
func wait_for_rider() -> void:
	var p := world.player
	var spot := Spot.new("ui.use.ride", 3.5)
	spot.rank = 2
	add_child(spot)
	spot.on_use = func() -> void:
		if await world.set_off():
			await _climb_on(p)
	while not carries(p) and is_inside_tree():
		spot.position = Vector3(0, 0.6 - LYING, data.marks.seat.origin.z)
		await frame()
	while spot.busy and is_inside_tree():
		await frame()
	spot.queue_free()
	mounted.emit()


## Swims through the air along a curve with whoever sits on it. If the curve begins elsewhere it first makes its way there.
func carry(curve: Curve3D, seconds: float, ease_in := true, ease_out := true) -> void:
	_solid(false)
	if lying:
		call_out()
	lying = false
	_from = global_basis
	_turned = 0.0
	_ink.visible = true
	var way: Curve3D = curve.duplicate()
	way.bake_interval = 0.2          # a rider feels every corner of a coarser one
	if curve.sample_baked(0.0).distance_to(global_position) > 0.5:
		way.add_point(global_position, Vector3.ZERO, -global_basis.z * 9.0, 0)
	await follow(way, seconds, ease_in, ease_out)


## Swims up and away until the air has washed it out.
func go() -> void:
	var ahead := -global_basis.z
	ahead.y = 0.0
	ahead = ahead.normalized()
	var side := ahead.cross(Vector3.UP)
	var p := global_position
	var fading := create_tween()
	fading.tween_interval(6.0)
	fading.tween_property(self, "_gone", 1.0, 6.0)
	await carry(Warden.path([p, p + ahead * 22.0 + Vector3.UP * 9.0, p + ahead * 40.0 + side * 34.0 + Vector3.UP * 34.0, p + side * 78.0 + Vector3.UP * 78.0, p - ahead * 40.0 + side * 60.0 + Vector3.UP * 130.0]), 12.0, true, false)
	visible = false


## Thunder in a cave, and its jaws open.
func call_out() -> void:
	_call = 3.4
	Sound.play("dragon", global_position)


## The place and lie of the body z metres behind the neck, in its own space.
func spine(z: float) -> Transform3D:
	var f := (z - FIRST) / STEP
	var i := clampi(floori(f), 0, KNOTS - 2)
	var w := clampf(f - i, 0.0, 1.0)
	var a := _spot(maxi(i - 1, 0))
	var b := _spot(i)
	var c := _spot(i + 1)
	var d := _spot(mini(i + 2, KNOTS - 1))
	var along := b.cubic_interpolate(c, a, d, minf(w + 0.02, 1.0)) - b.cubic_interpolate(c, a, d, maxf(w - 0.02, 0.0))
	var back := along.normalized()
	var over := _up[i].lerp(_up[i + 1], w)
	var right := Vector3(over.x, over.y, over.z).cross(back).normalized()
	return Transform3D(Basis(right, back.cross(right), back), b.cubic_interpolate(c, a, d, w))


## ------------------------------------------------------------------ every frame

func _move(delta: float) -> void:
	_moved = true
	if painted:
		_leave = minf(1.0, _leave + delta * 0.4)
	if _turned < 1.0:
		_turned = minf(1.0, _turned + delta / 3.0)
		global_basis = _from.slerp(global_basis.orthonormalized(), smoothstep(0.0, 1.0, _turned)).orthonormalized()


func _process(delta: float) -> void:
	if delta <= 0.0 or not visible:
		return
	var soon := 1.0 - exp(-delta * 1.4)
	if not _moved:
		speed = lerpf(speed, 0.0, soon)
		bank = lerpf(bank, 0.0, soon)
		effort = lerpf(effort, 0.0, soon)
	_moved = false
	if painted and _leave == 0.0:
		_breathe = lerpf(_breathe, 0.0, soon * 0.5)
	_airborne = lerpf(_airborne, 0.0 if lying else smoothstep(1.0, 9.0, speed), soon)
	_swing = lerpf(_swing, 0.30 if lying else lerpf(0.5, 1.0, effort), soon * 0.7)
	_wave = fmod(_wave + delta * (0.55 + minf(speed, 40.0) * 0.055 + 0.5 * effort), TAU * 100.0)
	_remember()
	_look_about(delta)
	_lay(delta)
	_reach(soon)
	_live(delta)
	_leave_ink(delta)


## Keeps the way the neck has gone, a place every half metre.
func _remember() -> void:
	var p := global_position
	if p.distance_to(_way[_way.size() - 1]) < 0.5:
		return
	_way.append(p)
	var off := (p - _plane).dot(_out) if painted else 9.0
	_pressed.append(1.0 - smoothstep(0.6 * _small, 6.0 * _small, off))
	if _way.size() > 420:
		_way = _way.slice(120)
		_pressed = _pressed.slice(120)


## The whole body from the nose to the tail, for this moment.
func _lay(delta: float) -> void:
	var into := global_transform.affine_inverse()
	var head := _head_basis()
	var here := global_position
	var flat := _pressed[_pressed.size() - 1] * (1.0 - _leave)
	var big := lerpf(1.0, _small, flat)
	for i in NECK + 1:
		var p := here + head.z * (FIRST + i * STEP) * big + _out * _breathe * 0.5 * flat
		_free[i] = p
		_put(i, into * p, into.basis * head.y * big, flat)
	# backwards along the way it has come
	var at := _way.size() - 1
	var last := here
	var base := here
	var over := head.y
	var along := head.z
	var z := 0.0
	var ease := 1.0 - exp(-delta * 4.0) if delta > 0.0 else 1.0
	var soft := 1.0 - exp(-delta * 9.0) if delta > 0.0 else 1.0
	for i in range(NECK + 1, KNOTS):
		var want := STEP * big * _slack[i]
		var before := base
		while at >= 0:
			var gap := base.distance_to(_way[at])
			if gap > want:
				base = base.lerp(_way[at], want / gap)
				want = 0.0
				break
			want -= gap
			base = _way[at]
			at -= 1
		if want > 0.0:
			base += along * want
		z += STEP
		flat = _pressed[clampi(at, 0, _pressed.size() - 1)]
		if at >= 0 and at < _way.size() - 1:
			flat = lerpf(flat, _pressed[at + 1], clampf(base.distance_to(_way[at]) / maxf(_way[at].distance_to(_way[at + 1]), 0.01), 0.0, 1.0))
		var loose := 1.0 - flat
		big = lerpf(1.0, _small, flat)
		along = along.lerp((base - before).normalized(), 0.6).normalized()
		# the back turns with the body, and slowly up again
		over = (over - along * over.dot(along)).normalized()
		var rock := smoothstep(0.1, 0.9, flat)
		var goal := Vector3.UP.lerp(_out.cross(along), rock)
		goal -= along * goal.dot(along)
		var sure := goal.length()
		if sure > 0.05:
			var turn := over.signed_angle_to(goal / sure, along)
			over = over.rotated(along, turn * lerpf(0.12 * sure, 0.55, rock))
		_back[i] = _back[i].lerp(over, soft)
		var side := over.cross(along)
		var free := smoothstep(4.0, 24.0, z) * _swing * loose
		var p := base
		p += side * free * (3.3 * sin(_wave - z * 0.205) + 0.9 * sin(_wave * 0.61 - z * 0.33 + 2.0))
		p += over * free * (1.7 * sin(_wave * 0.83 - z * 0.150 + 1.3))
		p -= Vector3.UP * _airborne * 2.4 * smoothstep(3.0, 14.0, z) * smoothstep(62.0, 24.0, z) * loose
		if painted:
			var coil := exp(-pow((z - 14.0) / 6.5, 2.0))
			p += _out * _small * (coil * (_breathe * 0.9 + _peel * 5.0) + _peel * 1.2 * smoothstep(30.0, 4.0, z) + flat * 0.05 * sin(z * 0.4 + _wave)) * flat
			flat *= 1.0 - minf(1.0, coil * _peel * 1.15)
		# what swings follows a little late: no corner of the way is felt in the flesh
		_aside[i] = _aside[i].lerp(p - base, soft)
		p = base + _aside[i]
		if _ground and world:
			var least := _floor(p) + 2.1
			if p.y < least + 2.0:
				p.y = least + 2.0 * exp((p.y - least - 2.0) * 0.5)
		# what carries the rider is one piece with the neck
		p = (here + global_basis.z * z * big).lerp(p, smoothstep(1.5, 10.0, z))
		var step := p.distance_to(last)
		_slack[i] = lerpf(_slack[i], clampf(_slack[i] * STEP * big / maxf(step, 0.01), 0.55, 1.15), ease)
		last = p
		_free[i] = p
		_put(i, into * p, into.basis * _back[i].normalized().rotated(along, 0.16 * free * sin(_wave * 0.7 - z * 0.12)) * big, flat)
	var box := AABB(_spot(0), Vector3.ZERO)
	for i in range(1, KNOTS):
		box = box.expand(_spot(i))
	_mesh.custom_aabb = box.grow(9.0)
	for m in _mats:
		m.set_shader_parameter("u_line", _line)
		m.set_shader_parameter("u_up", _up)
		m.set_shader_parameter("u_rock", into.basis * _out)
	var s := spine(data.marks.seat.origin.z)
	seat.transform = Transform3D(s.basis, s * Vector3(0, data.marks.seat.origin.y, 0))


func _put(i: int, p: Vector3, over: Vector3, flat: float) -> void:
	_line[i] = Vector4(p.x, p.y, p.z, flat)
	_up[i] = Vector4(over.x, over.y, over.z, 0.0)


func _spot(i: int) -> Vector3:
	var v := _line[i]
	return Vector3(v.x, v.y, v.z)


## The head on its neck: as painted, or looking about.
func _head_basis() -> Basis:
	var free := global_basis * Basis.from_euler(Vector3(_head.y, _head.x, _head.x * 0.25))
	if not painted:
		return free
	# in the painting the face turns out of the rock, so that both eyes are seen
	var drawn := _drawn_pose * Basis(Vector3.UP, 1.12) * Basis(Vector3.RIGHT, -0.16) * Basis(Vector3.BACK, -0.10)
	return drawn.slerp(free, _leave).orthonormalized()


## Looks where it goes, ahead of its own turning; lying down it looks at the traveller.
func _look_about(delta: float) -> void:
	var goal := Vector2.ZERO
	var ahead := -global_basis.z
	if lying:
		if world and world.player and world.player.mode != Player.Mode.RIDE:
			var to := global_transform.affine_inverse() * (world.player.global_position + Vector3.UP)
			goal = Vector2(clampf(atan2(-to.x, -to.z), -0.42, 0.42), 0.02)
			_lead = _lead.lerp(Vector2(atan2(-to.x, -to.z), 0.1), minf(1.0, delta * 3.0))
		goal += Vector2(0.05 * sin(_wave * 0.6), 0.025 * sin(_wave * 0.9))
	else:
		var turn := global_basis.inverse() * (ahead - _heading) / maxf(delta, 0.001)
		_lead = _lead.lerp(Vector2(-turn.x, turn.y) * 1.1, minf(1.0, delta * 1.5))
		goal = Vector2(clampf(_lead.x, -0.5, 0.5) + 0.05 * sin(_wave * 0.5), clampf(_lead.y, -0.4, 0.4) + 0.04 * sin(_wave + 1.0))
	_heading = ahead
	_head = _head.lerp(goal, 1.0 - exp(-delta * 1.8))
	var gaze := Vector3(-sin(_lead.x - _head.x), 0.10, -cos(_lead.x - _head.x)).normalized()
	_mats[0].set_shader_parameter("u_gaze", gaze)


## Legs: folded back while it swims, paddling a little; hanging with open hands while it waits.
func _reach(soon: float) -> void:
	for i in 4:
		var beat := sin(_wave * 0.9 + [0.0, PI, PI * 0.75, PI * 1.75][i])
		var late := sin(_wave * 0.9 + [0.0, PI, PI * 0.75, PI * 1.75][i] - 0.9)
		var swim := Vector4(-0.62 + 0.42 * beat, 0.16, 0.50 + 0.42 * late, 0.62 - 0.45 * late)
		var hang := Vector4(0.10 + 0.12 * beat, 0.20, -0.12 + 0.10 * late, 0.25 + 0.18 * late)
		if painted and _leave < 1.0:
			hang = [Vector4(0.55, 0.0, -0.35, -0.1), Vector4(-0.35, 0.0, 0.25, 0.2), Vector4(0.45, 0.0, -0.2, 0.0), Vector4(-0.5, 0.0, 0.3, 0.3)][i]
			_legs[i] = hang.lerp(swim, _leave)
		else:
			_legs[i] = _legs[i].lerp(hang.lerp(swim, _airborne), soon)
	_mats[0].set_shader_parameter("u_legs", PackedVector4Array(_legs))


## Eyes, jaws, breath, hair.
func _live(delta: float) -> void:
	_blink -= delta
	if _blink < 0.0:
		_blink = randf_range(2.4, 7.5)
	_lids = lerpf(_lids, 1.0 if _blink < 0.13 else 0.16 if lying else 0.08, 1.0 - exp(-delta * 22.0))
	_call = maxf(0.0, _call - delta)
	mouth = lerpf(mouth, 0.13 + 0.03 * sin(_wave * 0.7) + 0.42 * smoothstep(0.0, 0.5, _call) * smoothstep(3.4, 2.7, _call), 1.0 - exp(-delta * 5.0))
	if not painted:
		_breath -= delta
		if _breath < 0.0:
			_breath = randf_range(5.0, 8.0)
			for s in [-1.0, 1.0]:
				Fx.burst("mist", global_transform * (Basis(global_basis.inverse() * _head_basis()) * (data.marks.breath.origin + Vector3(s * 0.55, 0, 0))), {size = 1.3, dir = -global_basis.z, speed = 3.0})
	var drag := Vector3(-_lead.x * 0.9, -0.25 * (1.0 - _airborne) - _lead.y * 0.5, 0.35 * _airborne)
	for m in _mats:
		m.set_shader_parameter("u_head", Vector4(mouth, _lids if not painted or _leave > 0.0 else 0.0, _eyes.x, _eyes.y))
		m.set_shader_parameter("u_ink", Vector4(_ring.x, _ring.y, wet, _gone))
		m.set_shader_parameter("u_flow", Vector4(_wave * 1.7, drag.x, drag.y, drag.z))


## ------------------------------------------------------------------ out of the rock

## The painting draws breath, its near coil comes off the rock like paper, and the head follows.
func _wake() -> void:
	_make_ghost()
	Sound.play("paper", global_position, 2.0, 0.6)
	var t := 0.0
	var called := false
	while t < 3.2 and is_inside_tree():
		await frame()
		t += get_process_delta_time()
		_breathe = sin(PI * clampf(t / 1.7, 0.0, 1.0)) * 0.9
		_peel = smoothstep(1.1, 3.6, t)
		_leave = 0.6 * smoothstep(1.8, 3.2, t)
		if t > 1.2 and not called:
			called = true
			Sound.play("thunder", global_position, -6.0, 0.7)


## The first movement out of the picture, a turn round the place, and in from behind.
func _way_round(end: Vector3, facing: Basis) -> Curve3D:
	var p := global_position
	var points: Array[Vector3] = [p]
	var ahead := -global_basis.z
	if painted:
		points.append(p + ahead * 5.0 * _small + _out * 3.0)
		points.append(p + ahead * 7.0 * _small + _out * 11.0 + Vector3.UP * 3.0)
	else:
		points.append(p + ahead * 14.0)
	var q := points[-1] - end
	var a := atan2(q.x, q.z)
	var back := facing.z
	var leave := atan2(back.x, back.z)
	var dir := 1.0 if ahead.cross(Vector3.UP).dot(q) > 0.0 else -1.0
	var sweep := fposmod((leave - dir * 0.75 - a) * dir, TAU)
	if sweep < 3.4:
		sweep += TAU
	var steps := ceili(sweep / 0.6)
	var far := Vector2(q.x, q.z).length()
	for i in range(1, steps + 1):
		var k := float(i) / steps
		var b := a + dir * sweep * k
		var r := lerpf(far, 15.5, smoothstep(0.0, 0.45, k))
		var y := lerpf(q.y, 10.5, smoothstep(0.0, 0.5, k)) + 3.0 * sin(PI * k)
		var at := end + Vector3(sin(b) * r, y, cos(b) * r)
		at.y = maxf(at.y, _floor(at) + 7.0)
		points.append(at)
	points.append(end + facing * Vector3(-dir * 3.2, 5.6, 9.6))
	points.append(end + facing * Vector3(-dir * 0.2, 1.3, 4.0))
	points.append(end)
	var c := Warden.path(points)
	c.bake_interval = 0.2
	return c


## No painting: it comes down out of the haze.
func _start_from_behind() -> void:
	_way.clear()
	_pressed.clear()
	var back := global_basis.z
	for i in 141:
		_way.append(global_position + back * (140 - i) * 0.5)
		_pressed.append(0.0)


## ------------------------------------------------------------------ the traveller

func _climb_on(p: Player) -> void:
	var from := p.global_transform
	var hop := Node3D.new()
	hop.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(hop)
	hop.global_transform = from
	p.ride(hop)
	p.figure.state = "air"
	Sound.play("jump", from.origin, -4.0)
	var t := 0.0
	while t < 1.0 and is_inside_tree():
		await frame()
		t = minf(1.0, t + get_process_delta_time() / 0.95)
		var k := smoothstep(0.0, 1.0, t)
		var at := from.interpolate_with(seat.global_transform.orthonormalized(), k)
		at.origin.y = lerpf(from.origin.y, seat.global_position.y, sin(k * PI * 0.5)) + 3.4 * t * (1.0 - t)
		hop.global_transform = at
		if t > 0.72:
			p.figure.state = "ride"
	p.ride(seat)
	p.cam.ride_distance = 17.0
	hop.queue_free()
	Sound.play("land", p.global_position, -8.0)


func _solid(on: bool) -> void:
	for c: CollisionShape3D in _body.get_children():
		c.set_deferred("disabled", not on)


func _floor(p: Vector3) -> float:
	return world.land.y_at(p.x, p.z) if world and world.land else -INF


## ------------------------------------------------------------------ wet ink in the air

## Four ribbons: from both sides of the mane, from the back and from the tail.
func _leave_ink(delta: float) -> void:
	if not _ink.visible:
		return
	_since += delta
	var fresh := _since >= INKY
	if fresh:
		_since = fmod(_since, INKY)
	for r in 4:
		var from := r * TRAIL
		if fresh:
			for i in range(TRAIL - 1, 0, -1):
				_drops[from + i] = _drops[from + i - 1]
		var p: Vector3
		match r:
			0: p = global_transform * (spine(5.5) * Vector3(1.7, 0.3, 0))
			1: p = global_transform * (spine(5.5) * Vector3(-1.7, 0.3, 0))
			2: p = global_transform * (spine(38.0) * Vector3(0, 1.4, 0))
			3: p = _free[KNOTS - 1]
		_drops[from] = Vector4(p.x, p.y, p.z, 0.0)
	var show := _drops.duplicate()
	var box := AABB(_free[NECK], Vector3.ZERO)
	for i in show.size():
		show[i].w = maxf(0.0, (i % TRAIL - 1 + _since / INKY) / (TRAIL - 2.0))
		box = box.expand(Vector3(show[i].x, show[i].y, show[i].z))
	_ink.custom_aabb = box.grow(4.0)
	_ink_mat.set_shader_parameter("u_trail", show)
	_ink_mat.set_shader_parameter("u_much", _airborne * (1.0 - _gone))


## ------------------------------------------------------------------ making it

static func _material(kind: String) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/%s.gdshader" % kind)
	return m


func _dress(mats: Array[ShaderMaterial]) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = data.levels[0]
	for i in data.kinds[0].size():
		m.set_surface_override_material(i, mats[0] if data.kinds[0][i] == "dragon" else mats[1])
	return m


## What stays on the rock: its pale empty shape.
func _make_ghost() -> void:
	if _ghost:
		_ghost.queue_free()
	var mats: Array[ShaderMaterial] = [_mats[0].duplicate(), _mats[1].duplicate()]
	_ghost = _dress(mats)
	_ghost.top_level = true
	_ghost.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_ghost)
	_ghost.global_transform = Transform3D(global_basis, global_position - _out * 0.35)
	_ghost.custom_aabb = _mesh.custom_aabb
	for m in mats:
		m.set_shader_parameter("u_ghost", 1.0)


func _make_body() -> void:
	_body = StaticBody3D.new()
	_body.collision_layer = 2
	_body.collision_mask = 0
	add_child(_body)
	for v: Array in [[Vector3(0, -0.2, 3.2), 0.95, 8.0], [Vector3(0, -0.2, -3.9), 1.05, 6.6]]:
		var c := CollisionShape3D.new()
		var s := CapsuleShape3D.new()
		s.radius = v[1]
		s.height = v[2]
		c.shape = s
		c.transform = Transform3D(Basis(Vector3.RIGHT, PI / 2), v[0])
		c.disabled = true
		_body.add_child(c)


func _make_ink() -> void:
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	var at := PackedVector3Array()
	var uv := PackedVector2Array()
	var which := PackedVector2Array()
	var index := PackedInt32Array()
	for r in 4:
		for i in TRAIL * 2 - 1:
			for s in 2:
				if i > 0 and s == 0:
					var n := at.size()
					index.append_array([n - 2, n - 1, n, n, n - 1, n + 1])
				at.append(Vector3(s * 2 - 1, i * 0.5, r))
				uv.append(Vector2(s, i * 0.5))
				which.append(Vector2(r, 0))
	a[Mesh.ARRAY_VERTEX] = at
	a[Mesh.ARRAY_TEX_UV] = uv
	a[Mesh.ARRAY_TEX_UV2] = which
	a[Mesh.ARRAY_INDEX] = index
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	_ink = MeshInstance3D.new()
	_ink.mesh = m
	_ink_mat = _material("dragon_ink")
	_ink.material_override = _ink_mat
	_ink.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_ink.top_level = true
	_ink.visible = false
	add_child(_ink)
	_drops.resize(TRAIL * 4)
