class_name Whale
extends Warden
## Kun, the warden of the first world. 46 m from nose (z -23) to tail (z +23), with an island on its back that has forgotten it is one.
##   var w := Whale.new();  w.world = self;  add_child(w)
##   await w.surface(place("bay"), yaw)        rises out of the water and lies still, its back a landing place
##   await w.wait_for_rider()                  until the traveller has climbed on behind the head
##   await w.carry(Warden.path([...]), 60.0)   off along a curve that begins anywhere: it swims into it
##   await w.breach(place("bay"), yaw)         a leap clear of the water and the fall back into it
##   await w.sink()                            goes down out of sight
## blow() and call() can be used at any time. It bends in shaders/whale.gdshaderinc; spine() and bend() are the same sums.

signal surfaced
signal landed                        ## a breach has come down

const LONG := 46.0
const LYING := Vector3(0, -2.45, 0)  ## where its middle is when it lies at the surface, from the waterline
const LIFTED := 0.115                ## and how far its nose is raised, radians
const FIN := Vector3(4.0, -2.3, -8.6)
## Half width, top, underside and widest height every two metres from nose to tail; tools/bake/whale.py prints it.
const HULL: Array[Vector4] = [
	Vector4(0.00, -1.35, -1.35, -1.35), Vector4(2.78, -0.10, -3.21, -0.95), Vector4(3.38, 0.41, -4.26, -0.61), Vector4(3.69, 0.91, -4.86, -0.44),
	Vector4(3.93, 1.50, -5.26, -0.61), Vector4(4.20, 2.32, -5.39, -1.85), Vector4(4.50, 2.79, -5.44, -1.58), Vector4(4.67, 3.14, -5.42, -1.14),
	Vector4(4.80, 3.50, -5.24, -0.89), Vector4(4.85, 3.75, -5.00, -0.70), Vector4(4.79, 3.87, -4.76, -0.55), Vector4(4.64, 3.94, -4.46, -0.42),
	Vector4(4.43, 3.93, -4.12, -0.27), Vector4(4.08, 3.82, -3.68, -0.07), Vector4(3.65, 3.65, -3.20, 0.13), Vector4(3.15, 3.39, -2.66, 0.30),
	Vector4(2.60, 3.05, -2.10, 0.40), Vector4(2.05, 2.69, -1.56, 0.46), Vector4(1.55, 2.30, -1.05, 0.51), Vector4(1.13, 1.89, -0.59, 0.55),
	Vector4(0.78, 1.50, -0.20, 0.58), Vector4(0.52, 1.18, 0.08, 0.60), Vector4(0.23, 0.95, 0.25, 0.60), Vector4(0.00, 0.95, 0.25, 0.60)]
const PLACES: Array[float] = [-21.0, -14.0, -7.0, 0.0, 7.0, 14.0, 21.0]     ## where it is felt whether the body is in the water

var data: PropData
var lying := false                   ## at rest at the surface
var lantern: Prop.Glow
var wet := 1.0                       ## water on the skin
var pouring := 0.0                   ## water still running off
var mouth := 0.0                     ## how far open, radians

var _skin: ShaderMaterial
var _isle: ShaderMaterial
var _foam: MeshInstance3D
var _foam_mat: ShaderMaterial
var _body: StaticBody3D
var _shape: CollisionShape3D
var _seat_at: Vector3
var _lamp_at: Vector3
var _stroke := Vector4.ZERO          ## as in the shader
var _pose := Vector4.ZERO
var _fins := Vector4(-0.1, 0.1, 0, 0)
var _breath := 0.0
var _call := 0.0                     ## seconds of song left
var _next_blow := 6.0
var _stir := 0.0
var _moved := false                  ## follow() has moved it this frame
var _from := Basis.IDENTITY          ## where carry() began, to turn out of slowly
var _turned := 1.0
var _was_in := PackedByteArray([1, 1, 1, 1, 1, 1, 1])
var _last_y := PackedFloat32Array([0, 0, 0, 0, 0, 0, 0])
var _splashes: Array[GPUParticles3D] = []
var _drops: Array[GPUParticles3D] = []
var _turn := 0
var _falls: GPUParticles3D
var _breath_out: GPUParticles3D
var _breath_drops: GPUParticles3D


func _init() -> void:
	super()
	name = "Whale"
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	data = PropData.of("whale")
	_skin = _material("whale")
	_isle = _material("whale_isle")
	var m := MeshInstance3D.new()
	m.mesh = data.levels[0]
	for i in data.kinds[0].size():
		m.set_surface_override_material(i, _skin if data.kinds[0][i] == "whale" else _isle)
	m.custom_aabb = AABB(Vector3(-17, -14, -26), Vector3(34, 28, 52))
	add_child(m)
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
	_body.collision_layer = 2
	_body.collision_mask = 0
	_shape = CollisionShape3D.new()
	_shape.disabled = true
	_body.add_child(_shape)
	add_child(_body)
	_make_water()


func _ready() -> void:
	lantern.evening(World.evening)
	_follow_back()


## ------------------------------------------------------------------ what the story asks for

## Rises slowly out of the water at this place, looking along yaw, until its back is a shore. Solid when this returns.
func surface(at: Vector3, yaw := 0.0, seconds := 13.0) -> void:
	lying = false
	_turned = 1.0
	at.y = _water()
	var end := Transform3D(Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, LIFTED), at + LYING)
	var below := Transform3D(Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, 0.02), at + LYING + Vector3(0, -16.0, 0) + end.basis.z * 14.0)
	global_transform = below
	_forget_water()
	call_out()
	var t := 0.0
	var blown := false
	while t < 1.0 and is_inside_tree():
		await get_tree().process_frame
		var dt := get_process_delta_time()
		t = minf(1.0, t + dt / seconds)
		var k := smoothstep(0.0, 1.0, t)
		var rise := 1.0 - pow(1.0 - k, 1.7)
		var was := global_position
		var p := below.origin.lerp(end.origin, k)
		p.y = lerpf(below.origin.y, end.origin.y, rise) + _heave() * k
		global_transform = Transform3D(below.basis.slerp(end.basis, smoothstep(0.35, 1.0, t)), p)
		speed = was.distance_to(p) / maxf(dt, 0.001)
		effort = 0.35 * (1.0 - smoothstep(0.4, 0.9, t))
		_pose.z = 1.1 * smoothstep(0.45, 1.0, t)
		_moved = true
		_stir = maxf(_stir, smoothstep(0.25, 0.5, t) * (1.0 - 0.6 * smoothstep(0.7, 1.0, t)))
		if t > 0.72 and not blown:
			blown = true
			blow()
	lying = true
	_solid(true)
	surfaced.emit()


## Waits until the traveller has come over its back and sat down behind the head.
func wait_for_rider() -> void:
	var p := world.player
	var spot := Spot.new("ui.use.ride", 3.2)
	spot.rank = 2
	spot.position = Vector3(0, 0.6, 0)
	seat.add_child(spot)
	spot.on_use = func() -> void: await _climb_on(p)
	while p.mode != Player.Mode.RIDE and is_inside_tree():
		await get_tree().process_frame
	spot.queue_free()
	mounted.emit()


## Swims, or flies, along a curve with whoever sits on it. If the curve begins elsewhere it first makes its way there.
func carry(curve: Curve3D, seconds: float, ease_in := true, ease_out := true) -> void:
	_solid(false)
	lying = false
	_from = global_basis
	_turned = 0.0
	var way := curve
	if curve.sample_baked(0.0).distance_to(global_position) > 0.5:
		way = curve.duplicate()
		way.add_point(global_position, Vector3.ZERO, -global_basis.z * 8.0, 0)
	await follow(way, seconds, ease_in, ease_out)


## Out of the water head first, a turn onto its side, and down. Awaits until the water has closed again.
func breach(at := global_position, yaw := rotation.y) -> void:
	_solid(false)
	lying = false
	_turned = 1.0
	at.y = _water()
	var ahead := Vector3(-sin(yaw), 0, -cos(yaw))
	global_transform = Transform3D(Basis(Vector3.UP, yaw), at - ahead * 20.0 + Vector3.DOWN * 34.0)
	_forget_water()
	var t := 0.0
	var down := false
	const SECS := 7.6
	while t < SECS and is_inside_tree():
		await get_tree().process_frame
		var dt := get_process_delta_time()
		t += dt
		var was := global_position
		# up on one stroke, then a stone's throw
		var y: float
		if t < 1.9:
			y = lerpf(-34.0, -9.0, t * t / 3.61 * 0.55 + t / 1.9 * 0.45)
		else:
			var u := t - 1.9
			y = -9.0 + 18.6 * u - 0.5 * 9.4 * u * u
		if y < -7.5 and t > 3.0:
			down = true
		if down:
			y = maxf(y, -9.0 - 3.0 * smoothstep(5.6, SECS, t))
		var over := smoothstep(2.6, 5.2, t)
		var lean := lerpf(1.18, -0.06, over)
		var roll := 1.75 * smoothstep(2.2, 5.0, t)
		var p := at + ahead * lerpf(-20.0, 17.0, t / SECS) + Vector3.UP * y
		var aim := ahead * cos(lean) + Vector3.UP * sin(lean)
		global_transform = Transform3D(Basis.looking_at(aim, Vector3.UP if lean < 1.4 else -ahead).rotated(aim, roll), p)
		speed = was.distance_to(p) / maxf(dt, 0.001)
		effort = 1.0 - smoothstep(1.6, 2.4, t)
		_pose.y = lerpf(_pose.y, 1.3 * smoothstep(1.9, 3.0, t) * (1.0 - smoothstep(4.4, 5.4, t)), minf(1.0, dt * 4.0))
		_moved = true
	landed.emit()


## Goes down until nothing of it is seen, and stays there.
func sink(seconds := 9.0) -> void:
	_solid(false)
	lying = false
	var a := global_transform
	var yaw := a.basis.get_euler().y
	var b := Transform3D(Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, -0.32), a.origin + Vector3.DOWN * 22.0 - a.basis.z * 24.0)
	var t := 0.0
	while t < 1.0 and is_inside_tree():
		await get_tree().process_frame
		var dt := get_process_delta_time()
		t = minf(1.0, t + dt / seconds)
		var k := t * t * (2.0 - t)
		global_transform = Transform3D(a.basis.slerp(b.basis, smoothstep(0.0, 0.6, t)), a.origin.lerp(b.origin, k))
		speed = 6.0 * k
		effort = 0.5
		_pose.z *= 1.0 - minf(1.0, dt)
		_moved = true


## A breath: a pillar of mist over its head.
func blow() -> void:
	_breath_out.restart()
	_breath_drops.restart()
	_next_blow = randf_range(14.0, 24.0)
	Sound.play("splash", _breath_out.global_position, -4.0)


## It sings, and its mouth moves a little.
func call_out() -> void:
	_call = 4.5
	Sound.play("whale", global_position)


## Where a point of the resting body is now, in the whale's own space. Not for the fins.
func bend(p: Vector3) -> Vector3:
	return spine(p.z) * Vector3(p.x, p.y, 0.0)


## The place and lie of the body z metres behind its middle.
func spine(z: float) -> Transform3D:
	var a := _line(z)
	var d := (_line(z + 0.4) - _line(z - 0.4)) / 0.8
	var back := Vector3(d.x, d.y, 1.0).normalized()
	var right := Vector3(back.z, 0.0, -back.x).normalized()
	return Transform3D(Basis(right, back.cross(right), back), Vector3(a.x, a.y, z))


## ------------------------------------------------------------------ every frame

func _move(_delta: float) -> void:
	_moved = true
	if _turned < 1.0:
		_turned = minf(1.0, _turned + _delta / 5.0)
		global_basis = _from.slerp(global_basis.orthonormalized(), smoothstep(0.0, 1.0, _turned))


func _process(delta: float) -> void:
	var soon := 1.0 - exp(-delta * 1.4)
	if lying:
		global_position.y = _water() + LYING.y + _heave()
	if not _moved:
		speed = lerpf(speed, 0.0, soon)
		bank = lerpf(bank, 0.0, soon)
		effort = lerpf(effort, 0.0, soon)
	_moved = false
	var dry := _above(global_position.y)
	var work := effort * smoothstep(0.2, 5.0, speed)
	_stroke.x = fmod(_stroke.x + delta * (0.55 + 1.35 * work), TAU)
	_stroke.y = lerpf(_stroke.y, (0.35 + 2.5 * work) * (0.0 if lying else 1.0), soon)
	_stroke.z = fmod(_stroke.z + delta * (0.6 + 0.8 * work), TAU)
	_stroke.w = lerpf(_stroke.w, 0.03 if lying else lerpf(0.10, 0.26, work) * lerpf(0.7, 1.2, dry), soon)
	_pose.x = lerpf(_pose.x, bank * 3.2, soon)
	if not lying and _turned >= 1.0 or dry > 0.5:
		_pose.z = lerpf(_pose.z, 0.0, soon * 0.6)
	if dry > 0.5 or lying:
		_pose.y = lerpf(_pose.y, 0.0, soon)
	_call = maxf(0.0, _call - delta)
	mouth = lerpf(mouth, 0.16 * smoothstep(0.0, 1.5, _call) if _call > 0.0 else 0.015, soon)
	_pose.w = mouth
	_breath = fmod(_breath + delta * 0.7, TAU)
	var spread := Vector3(lerpf(-0.12, 0.30, dry), lerpf(0.10, 0.34, smoothstep(4.0, 22.0, speed)), 0.10 * effort)
	_fins = _fins.lerp(Vector4(spread.x, spread.y, spread.z, sin(_breath)), soon)
	_next_blow -= delta
	if _next_blow < 0.0 and (lying or dry > 0.9):
		blow()
	_water_work(delta, dry)
	for m: ShaderMaterial in [_skin, _isle]:
		m.set_shader_parameter("u_stroke", _stroke)
		m.set_shader_parameter("u_pose", _pose)
		m.set_shader_parameter("u_fins", _fins)
		m.set_shader_parameter("u_wet", wet)
	_skin.set_shader_parameter("u_run", pouring)
	_follow_back()


## Seat, lamp and the mist of its breath go with the skin.
func _follow_back() -> void:
	var s := spine(_seat_at.z)
	seat.transform = Transform3D(s.basis, s * Vector3(_seat_at.x, _seat_at.y, 0.0))
	lantern.position = bend(_lamp_at)
	_breath_out.position = bend(data.marks.blow.origin)
	_breath_drops.position = _breath_out.position


## The same line as spine() in the shader: how far aside and up the middle of the body runs at z.
func _line(z: float) -> Vector2:
	var k := clampf((z + 10.0) / 33.0, 0.0, 1.0)
	var s := _stroke.y * ((0.06 + 0.94 * k * k) * sin(_stroke.x - z * 0.105) - 0.05 * sin(_stroke.x + 1.6))
	var h := minf(z + 4.0, 0.0)
	var b := z * z * 0.01
	return Vector2(_pose.x * b * (1.0 if z > 0.0 else 0.45), s + _pose.y * b + _pose.z * h * h * 0.01)


func _heave() -> float:
	return 0.05 * sin(Sky3D.clock * 0.55) + 0.03 * sin(Sky3D.clock * 0.31 + 1.0)


## ------------------------------------------------------------------ the traveller

func _climb_on(p: Player) -> void:
	var from := p.global_transform
	var hop := Node3D.new()
	hop.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(hop)
	hop.global_transform = from
	p.ride(hop)
	var t := 0.0
	while t < 1.0:
		await get_tree().process_frame
		t = minf(1.0, t + get_process_delta_time() / 0.7)
		var at := from.interpolate_with(seat.global_transform.orthonormalized(), smoothstep(0.0, 1.0, t))
		at.origin.y += 0.5 * 4.0 * t * (1.0 - t)
		hop.global_transform = at
	p.ride(seat)
	hop.queue_free()
	Sound.play("land", p.global_position, -8.0)


## Something to stand on, in the shape its back has now.
func _solid(on: bool) -> void:
	_shape.set_deferred("disabled", not on)
	if not on or data.shapes.is_empty():
		return
	var f: PackedVector3Array = (data.shapes[0] as ConcavePolygonShape3D).get_faces()
	for i in f.size():
		f[i] = bend(f[i])
	if (f[1] - f[0]).cross(f[2] - f[0]).y > 0.0:
		f.reverse()                  # physics wants the side one stands on to run clockwise
	var s := ConcavePolygonShape3D.new()
	s.set_faces(f)
	_shape.shape = s


## ------------------------------------------------------------------ water

func _water() -> float:
	return world.sky.water_level if world and world.sky else -500.0


## 0 in the water .. 1 clear of it.
func _above(y: float) -> float:
	return smoothstep(1.0, 9.0, y - _water())


func _forget_water() -> void:
	for i in PLACES.size():
		_last_y[i] = (global_transform * bend(Vector3(0, 0, PLACES[i]))).y
		_was_in[i] = 1 if _last_y[i] < _water() else 0


func _water_work(delta: float, dry: float) -> void:
	var level := _water()
	var under := 0
	for i in PLACES.size():
		var p := global_transform * bend(Vector3(0, 0, PLACES[i]))
		var v := (p.y - _last_y[i]) / maxf(delta, 0.001)
		_last_y[i] = p.y
		var is_in := p.y < level
		under += int(is_in)
		if is_in != bool(_was_in[i]):
			_was_in[i] = int(is_in)
			if absf(v) > 1.5:
				_splash(Vector3(p.x, level, p.z), clampf(absf(v) / 16.0, 0.12, 1.0) * lerpf(0.5, 1.0, HULL[i * 3 + 2].x / 4.8), not is_in)
	var out := 1.0 - under / 7.0
	if under == PLACES.size() and not lying and global_position.y < level - 5.0:
		wet = 1.0
		pouring = 1.0
	else:
		wet = maxf(0.0 if level < -100.0 else 0.25, wet - delta / 70.0)
		pouring = maxf(0.0, pouring - delta / (16.0 if lying else 30.0))
	_falls.emitting = pouring > 0.05 and out > 0.2 and level > -100.0
	_falls.amount_ratio = clampf(pouring * pouring * out, 0.02, 1.0)
	var near := absf(global_position.y - level) < 17.0
	_foam.visible = near
	if near:
		_stir = lerpf(_stir, clampf(speed / 9.0, 0.08 if lying else 0.0, 1.0), 1.0 - exp(-delta * 0.5))
		_foam.global_transform = Transform3D(Basis(Vector3.UP, global_rotation.y), Vector3(global_position.x, level, global_position.z))
		_foam_mat.set_shader_parameter("u_into", global_transform.affine_inverse())
		_foam_mat.set_shader_parameter("u_stroke", _stroke)
		_foam_mat.set_shader_parameter("u_pose", _pose)
		_foam_mat.set_shader_parameter("u_stir", _stir)
	if dry > 0.0:
		_stir = maxf(_stir - delta * 0.1, 0.0)


## White water where a part of the body goes through the surface.
func _splash(at: Vector3, big: float, going_up: bool) -> void:
	var i := _turn
	_turn = (_turn + 1) % _splashes.size()
	for p: GPUParticles3D in [_splashes[i], _drops[i]]:
		var m: ParticleProcessMaterial = p.process_material
		var wide := 3.0 + 4.0 * big
		m.emission_ring_radius = wide * 0.8
		m.emission_ring_inner_radius = wide * 0.35
		m.initial_velocity_max = (6.0 + 13.0 * big) * (0.75 if going_up else 1.0)
		m.initial_velocity_min = m.initial_velocity_max * 0.35
		p.amount_ratio = clampf(0.25 + big, 0.2, 1.0)
		p.global_position = at
		p.restart()
	_stir = maxf(_stir, 0.4 + big * 0.6)
	Sound.play("splash", at, lerpf(-6.0, 10.0, big))
	if big > 0.6 and world and world.player and world.player.global_position.distance_to(at) < 160.0:
		world.player.cam.shake(0.22 * big, 0.8)


## ------------------------------------------------------------------ making it

static func _material(kind: String) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/%s.gdshader" % kind)
	return m


func _make_water() -> void:
	_foam = MeshInstance3D.new()
	var sheet := PlaneMesh.new()
	sheet.size = Vector2(56, 84)
	sheet.subdivide_width = 27
	sheet.subdivide_depth = 41
	_foam.mesh = sheet
	_foam_mat = _material("whale_foam")
	_foam_mat.render_priority = 1
	_foam_mat.set_shader_parameter("u_hull", HULL)
	_foam.material_override = _foam_mat
	_foam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_foam.custom_aabb = AABB(Vector3(-28, -3, -42), Vector3(56, 6, 84))
	_foam.top_level = true
	_foam.visible = false
	add_child(_foam)
	for i in 7:
		_splashes.append(_spray(70, 2.6, Vector2(2.2, 5.4), 0.0, 22.0, 9.4))
		_drops.append(_spray(60, 2.2, Vector2(0.16, 0.42), 1.0, 26.0, 9.8))
		for p: GPUParticles3D in [_splashes[i], _drops[i]]:
			var m: ParticleProcessMaterial = p.process_material
			m.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_RING
			m.emission_ring_axis = Vector3.UP
			m.emission_ring_height = 0.6
			p.top_level = true
	_breath_out = _spray(46, 4.2, Vector2(1.3, 4.6), 0.0, 7.0, 1.4)
	_breath_drops = _spray(60, 1.9, Vector2(0.06, 0.16), 1.0, 9.0, 9.0)
	for p: GPUParticles3D in [_breath_out, _breath_drops]:
		var m: ParticleProcessMaterial = p.process_material
		m.initial_velocity_min = 5.0
		m.initial_velocity_max = 15.0
		m.damping_min = 3.0
		m.damping_max = 5.0
		m.emission_sphere_radius = 0.3
		p.explosiveness = 0.72
	(_breath_out.material_override as ShaderMaterial).set_shader_parameter("u_thick", 0.34)
	_falls = _spray(340, 1.7, Vector2(0.14, 0.5), 1.0, 25.0, 9.8)
	_falls.one_shot = false
	_falls.explosiveness = 0.0
	_falls.randomness = 1.0
	_falls.position = Vector3(0, -2.2, -1.0)
	_falls.visibility_aabb = AABB(Vector3(-20, -30, -34), Vector3(40, 45, 80))
	var f: ParticleProcessMaterial = _falls.process_material
	f.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	f.emission_box_extents = Vector3(3.7, 0.6, 18.0)
	f.direction = Vector3.DOWN
	f.initial_velocity_min = 0.2
	f.initial_velocity_max = 1.6


## Particles of white water. size: from, to, metres; drop: 1 for heavy drops, 0 for puffs.
func _spray(amount: int, life: float, size: Vector2, drop: float, spread: float, fall: float) -> GPUParticles3D:
	var p := GPUParticles3D.new()
	p.amount = amount
	p.lifetime = life
	p.one_shot = true
	p.emitting = false
	p.explosiveness = 0.86
	p.local_coords = false
	p.fixed_fps = 0
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	p.visibility_aabb = AABB(Vector3(-22, -10, -22), Vector3(44, 50, 44))
	p.draw_pass_1 = Fx._quad()
	var look := _material("whale_spray")
	look.render_priority = 2
	look.set_shader_parameter("u_drop", drop)
	p.material_override = look
	if drop > 0.5:
		p.transform_align = GPUParticles3D.TRANSFORM_ALIGN_Y_TO_VELOCITY
	var m := ParticleProcessMaterial.new()
	m.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	m.direction = Vector3.UP
	m.spread = spread
	m.gravity = Vector3(0, -fall, 0)
	m.scale_min = size.x
	m.scale_max = size.y
	m.lifetime_randomness = 0.4
	m.color_ramp = Fx._ramp(0 if drop > 0.5 else 5)
	if drop < 0.5:
		m.scale_curve = Fx._swell()
	p.process_material = m
	add_child(p)
	return p
