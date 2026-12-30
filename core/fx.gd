class_name Fx
extends RefCounted
## Short effects, fired and forgotten: Fx.burst("sparks", at). Unknown kinds do nothing.
## Kinds: sparks light dust splash ripple petals leaves snow ink mist sand feathers stars
## burst's opts, all optional: amount 0..1 (how many), size, speed (times the usual), color (linear), dir (which way, Vector3), radius (metres they
## start from). Everything is made once per world (Glimmers calls Fx.prepare) and used again and again.

## shape: see shaders/fx_mote.gdshader. n how many, life seconds, speed and size from-to, spread degrees, fall m/s², drag, from the
## radius they start in, turb how much the air stirs them, also: another kind that goes with it.
const KINDS := {
	sparks = {shape = 1, glow = 1.0, n = 30, life = 1.0, speed = Vector2(1.2, 3.6), size = Vector2(0.018, 0.045), spread = 55.0, fall = 1.2, drag = 1.6, from = 0.08, turb = 0.7, color = Color(1.0, 0.27, 0.045)},
	light = {shape = 0, glow = 1.0, n = 14, life = 0.75, speed = Vector2(0.4, 1.5), size = Vector2(0.05, 0.13), spread = 180.0, fall = -0.6, drag = 2.2, from = 0.05, turb = 0.3, color = Color(1.0, 0.60, 0.22)},
	dust = {shape = 5, glow = 0.0, n = 10, life = 0.95, speed = Vector2(0.4, 1.2), size = Vector2(0.35, 0.75), spread = 80.0, fall = -0.15, drag = 2.0, from = 0.18, turb = 0.0, color = Color(0.36, 0.31, 0.24, 0.45)},
	splash = {shape = 10, glow = 0.0, n = 30, life = 0.8, speed = Vector2(1.6, 4.2), size = Vector2(0.03, 0.08), spread = 32.0, fall = 9.0, drag = 0.2, from = 0.2, turb = 0.0, color = Color(0.80, 0.88, 0.90, 0.85), also = "ripple"},
	ripple = {shape = 9, glow = 0.0, n = 2, life = 1.5, speed = Vector2.ZERO, size = Vector2(1.1, 2.4), spread = 0.0, fall = 0.0, drag = 0.0, from = 0.05, turb = 0.0, color = Color(0.82, 0.90, 0.92, 0.6)},
	petals = {shape = 2, glow = 0.0, n = 22, life = 3.4, speed = Vector2(0.6, 2.0), size = Vector2(0.06, 0.11), spread = 70.0, fall = 0.55, drag = 1.0, from = 0.5, turb = 1.0, tumble = 0.45, color = Color(0.80, 0.72, 0.74)},
	leaves = {shape = 3, glow = 0.0, n = 18, life = 3.0, speed = Vector2(0.8, 2.4), size = Vector2(0.09, 0.17), spread = 70.0, fall = 0.9, drag = 1.0, from = 0.5, turb = 1.0, tumble = 0.55, color = Color(0.11, 0.16, 0.045)},
	snow = {shape = 4, glow = 0.0, n = 34, life = 1.6, speed = Vector2(0.6, 2.4), size = Vector2(0.03, 0.09), spread = 75.0, fall = 1.6, drag = 1.6, from = 0.25, turb = 0.5, color = Color(0.80, 0.84, 0.90, 0.95), also = "mist"},
	ink = {shape = 6, glow = 0.0, n = 22, life = 1.2, speed = Vector2(0.6, 3.0), size = Vector2(0.10, 0.42), spread = 180.0, fall = 0.8, drag = 2.6, from = 0.2, turb = 0.5, color = Color(0.020, 0.022, 0.032)},
	mist = {shape = 5, glow = 0.0, n = 9, life = 2.4, speed = Vector2(0.2, 0.7), size = Vector2(0.9, 1.9), spread = 90.0, fall = -0.08, drag = 0.8, from = 0.5, turb = 0.0, color = Color(0.66, 0.72, 0.76, 0.24)},
	sand = {shape = 5, glow = 0.0, n = 14, life = 1.1, speed = Vector2(0.8, 2.6), size = Vector2(0.25, 0.65), spread = 50.0, fall = 1.6, drag = 1.8, from = 0.2, turb = 0.0, color = Color(0.50, 0.39, 0.26, 0.55)},
	feathers = {shape = 7, glow = 0.0, n = 12, life = 4.0, speed = Vector2(0.5, 1.8), size = Vector2(0.14, 0.27), spread = 80.0, fall = 0.4, drag = 1.2, from = 0.4, turb = 0.9, tumble = 0.22, color = Color(0.78, 0.78, 0.76)},
	stars = {shape = 8, glow = 1.0, n = 18, life = 1.7, speed = Vector2(0.4, 1.9), size = Vector2(0.07, 0.24), spread = 180.0, fall = 0.15, drag = 1.4, from = 0.15, turb = 0.3, color = Color(0.55, 0.68, 1.0)},
}
const COPIES := {light = 7, dust = 5, ripple = 5, ink = 4}   ## how many of a kind can play at once; the rest have three
const RINGS := 6

static var _stage: Stage
static var _card: ArrayMesh
static var _mats: Dictionary = {}


## Holds everything that is waiting to be used, and lets the rings run.
class Stage extends Node3D:
	var pools: Dictionary = {}            ## kind -> Array[GPUParticles3D]
	var next: Dictionary = {}
	var rings: Array[MeshInstance3D] = []
	var ages: Array[Vector3] = []         ## radius, age, seconds
	var turn := 0

	func _init() -> void:
		name = "Fx"
		physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		set_process(false)

	func _process(delta: float) -> void:
		var busy := false
		for i in rings.size():
			if not rings[i].visible:
				continue
			var a := ages[i]
			a.y += delta
			ages[i] = a
			if a.y >= a.z:
				rings[i].visible = false
			else:
				busy = true
				rings[i].set_instance_shader_parameter("i_ring", Vector4(a.x, a.y / a.z, i * 0.37, 0))
		set_process(busy)


## Makes all effects ready under this node, so that nothing is made while playing.
static func prepare(home: Node3D) -> void:
	if is_instance_valid(_stage):
		_stage.queue_free()
	_stage = Stage.new()
	_stage.top_level = true
	home.add_child(_stage)
	for kind: String in KINDS:
		var pool: Array[GPUParticles3D] = []
		for i in COPIES.get(kind, 3):
			var p := _emitter(KINDS[kind])
			_stage.add_child(p)
			pool.append(p)
		_stage.pools[kind] = pool
		_stage.next[kind] = 0
	var ring_mat := ShaderMaterial.new()
	ring_mat.shader = load("res://shaders/fx_ring.gdshader")
	ring_mat.render_priority = 1
	for i in RINGS:
		var m := MeshInstance3D.new()
		m.mesh = BoxMesh.new()
		m.material_override = ring_mat
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		m.visible = false
		_stage.add_child(m)
		_stage.rings.append(m)
		_stage.ages.append(Vector3.ZERO)


static func burst(kind: String, at: Vector3, opts := {}) -> void:
	if not KINDS.has(kind) or not _ready():
		return
	if not at.is_finite():
		push_error("a burst of %s nowhere: %s" % [kind, at])
		return
	var k: Dictionary = KINDS[kind]
	var pool: Array = _stage.pools[kind]
	var i: int = _stage.next[kind]
	_stage.next[kind] = (i + 1) % pool.size()
	var p: GPUParticles3D = pool[i]
	var m: ParticleProcessMaterial = p.process_material
	var size: float = opts.get("size", 1.0)
	var speed: float = opts.get("speed", 1.0)
	m.scale_min = k.size.x * size
	m.scale_max = k.size.y * size
	m.initial_velocity_min = k.speed.x * speed
	m.initial_velocity_max = k.speed.y * speed
	m.emission_sphere_radius = opts.get("radius", k.from * size)
	m.direction = opts.get("dir", Vector3.UP)
	m.color = Color(opts.get("color", k.color)).linear_to_srgb()
	p.amount_ratio = clampf(opts.get("amount", 1.0), 0.05, 1.0)
	p.global_position = at
	p.restart()
	if k.has("also"):
		burst(k.also, at, opts)


## A ring that opens over the ground.
static func ring(at: Vector3, radius: float, color := Color(1.0, 0.72, 0.36), seconds := 0.6) -> void:
	if not _ready():
		return
	var i := _stage.turn
	_stage.turn = (i + 1) % RINGS
	var m := _stage.rings[i]
	m.global_position = at
	m.scale = Vector3(radius * 2.3, radius * 1.3 + 2.0, radius * 2.3)
	m.set_instance_shader_parameter("i_color", Color(color.r, color.g, color.b, color.a))
	m.set_instance_shader_parameter("i_ring", Vector4(radius, 0, i * 0.37, 0))
	m.visible = true
	_stage.ages[i] = Vector3(radius, 0, seconds)
	_stage.set_process(true)


## A thread or pillar of rising light, or a line of smoke (thick 1). It stands on the parent; Fx.fade() moves how much of it is seen.
static func column(color: Color, width: float, height: float, waver := 0.0, thick := 0.0) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = _ribbon()
	m.material_override = _mat("res://shaders/fx_column.gdshader")
	m.custom_aabb = AABB(Vector3(-width - waver * 2, 0, -width - waver * 2), Vector3((width + waver * 2) * 2, height, (width + waver * 2) * 2)).grow(thick * 24.0)
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	m.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	m.set_instance_shader_parameter("i_color", Color(color.r, color.g, color.b, thick))
	m.set_instance_shader_parameter("i_shape", Vector4(width, height, waver, 0.35))
	return m


## A soft point of light that breathes, so that something can be found. flat: a ring lying on the ground.
static func gleam(color: Color, width := 0.5, pace := 0.35, flat := false) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = _quad()
	m.material_override = _mat("res://shaders/fx_gleam.gdshader")
	m.custom_aabb = AABB(Vector3.ONE * -width * 2.0, Vector3.ONE * width * 4.0)
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	m.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	m.set_instance_shader_parameter("i_color", color)
	m.set_instance_shader_parameter("i_gleam", Vector4(width, pace, randf() * TAU, 1.0 if flat else 0.0))
	return m


## Brings a column to this strength; at 0 it is hidden.
static func fade(m: MeshInstance3D, to: float, seconds: float) -> Tween:
	var from: Variant = m.get_instance_shader_parameter("i_on")
	m.visible = true
	var t := m.create_tween()
	t.tween_method(func(k: float) -> void: m.set_instance_shader_parameter("i_on", k), 1.0 if from == null else float(from), to, seconds)
	if to <= 0.0:
		t.tween_callback(m.hide)
	return t


## The endless sparks over a fire of this height.
static func sparks_over(height: float) -> GPUParticles3D:
	var k: Dictionary = KINDS.sparks
	var p := _emitter(k)
	p.one_shot = false
	p.explosiveness = 0.0
	p.randomness = 0.8
	p.amount = clampi(int(8 + height * 14), 8, 60)
	p.lifetime = 1.0 + height * 0.8
	var m: ParticleProcessMaterial = p.process_material
	m.emission_sphere_radius = height * 0.16
	m.spread = 16.0
	m.initial_velocity_min = 0.35 + height * 0.8
	m.initial_velocity_max = 0.7 + height * 2.0
	m.gravity = Vector3(0, 0.5 * height, 0)
	m.damping_min = 0.2
	m.damping_max = 0.6
	m.scale_min = 0.010 + 0.008 * height
	m.scale_max = 0.018 + 0.016 * height
	p.position.y = height * 0.4
	p.visibility_aabb = AABB(Vector3(-2, -1, -2) * (1.0 + height), Vector3(4, 5, 4) * (1.0 + height))
	p.visibility_range_end = 40.0 + 70.0 * height
	return p


static func _ready() -> bool:
	if is_instance_valid(_stage) and _stage.is_inside_tree():
		return true
	if not is_instance_valid(World.current) or not World.current.is_inside_tree():
		return false
	prepare(World.current)
	return true


static func _emitter(k: Dictionary) -> GPUParticles3D:
	var p := GPUParticles3D.new()
	p.emitting = false
	p.one_shot = true
	p.explosiveness = 0.92
	p.amount = k.n
	p.lifetime = k.life
	p.local_coords = false
	p.fixed_fps = 0
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.draw_pass_1 = _quad()
	p.material_override = _mote(k)
	p.visibility_aabb = AABB(Vector3(-5, -4, -5), Vector3(10, 10, 10))
	if k.shape == 1 or k.shape == 10:
		p.transform_align = GPUParticles3D.TRANSFORM_ALIGN_Y_TO_VELOCITY
	var m := ParticleProcessMaterial.new()
	m.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	m.emission_sphere_radius = k.from
	m.direction = Vector3.UP
	m.spread = k.spread
	m.gravity = Vector3(0, -k.fall, 0)
	m.damping_min = k.drag * 0.7
	m.damping_max = k.drag * 1.3
	m.initial_velocity_min = k.speed.x
	m.initial_velocity_max = k.speed.y
	m.scale_min = k.size.x
	m.scale_max = k.size.y
	m.color = Color(k.color).linear_to_srgb()
	m.color_ramp = _ramp(k.shape)
	m.lifetime_randomness = 0.35
	if k.shape == 5:
		m.scale_curve = _swell()
	if k.turb > 0.0:
		m.turbulence_enabled = true
		m.turbulence_noise_strength = 0.6 * k.turb
		m.turbulence_noise_scale = 3.0
		m.turbulence_influence_min = 0.03 * k.turb
		m.turbulence_influence_max = 0.12 * k.turb
	p.process_material = m
	return p


static var _ramps: Dictionary = {}
static var _curve: CurveTexture


## In quickly, out slowly.
static func _ramp(shape: int) -> GradientTexture1D:
	var soft := shape == 5
	if not _ramps.has(soft):
		var g := Gradient.new()
		g.offsets = PackedFloat32Array([0.0, 0.12 if soft else 0.04, 0.4 if soft else 0.65, 1.0])
		g.colors = PackedColorArray([Color(1, 1, 1, 0), Color.WHITE, Color(1, 1, 1, 0.75 if soft else 1.0), Color(1, 1, 1, 0)])
		var t := GradientTexture1D.new()
		t.gradient = g
		t.width = 64
		_ramps[soft] = t
	return _ramps[soft]


static func _swell() -> CurveTexture:
	if _curve == null:
		var c := Curve.new()
		c.add_point(Vector2(0, 0.35))
		c.add_point(Vector2(0.4, 0.85))
		c.add_point(Vector2(1, 1))
		_curve = CurveTexture.new()
		_curve.curve = c
	return _curve


static func _mote(k: Dictionary) -> ShaderMaterial:
	var key := "mote%d" % k.shape
	if not _mats.has(key):
		var m := ShaderMaterial.new()
		m.shader = load("res://shaders/fx_mote.gdshader")
		m.set_shader_parameter("u_shape", k.shape)
		m.set_shader_parameter("u_glow", k.glow)
		m.set_shader_parameter("u_tumble", k.get("tumble", 0.0))
		m.render_priority = 2
		_mats[key] = m
	return _mats[key]


static func _mat(path: String) -> ShaderMaterial:
	if not _mats.has(path):
		var m := ShaderMaterial.new()
		m.shader = load(path)
		m.render_priority = 1
		_mats[path] = m
	return _mats[path]


## A one metre card, uv y upward.
static func _quad() -> ArrayMesh:
	if _card == null:
		_card = _strip(1)
	return _card


static var _tall: ArrayMesh


static func _ribbon() -> ArrayMesh:
	if _tall == null:
		_tall = _strip(24)
	return _tall


static func _strip(rows: int) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in rows:
		for q: Vector2 in [Vector2(0, 0), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0), Vector2(0, 1), Vector2(1, 1)]:
			var v := Vector2(q.x, (q.y + i) / rows)
			st.set_uv(v)
			st.add_vertex(Vector3(v.x - 0.5, v.y - 0.5, 0))
	return st.commit()
