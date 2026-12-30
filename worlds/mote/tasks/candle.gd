extends Node3D
## The candle that measures the time: as tall as three people, seen from everywhere.

const TALL := 5.2
const FOOT := 0.35

static var _mesh: ArrayMesh

var left := 1.0: set = _set_left      ## how much of it is left

var flame: Flame
var _mat := ShaderMaterial.new()


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	if _mesh == null:
		_mesh = _wax()
	_mat.shader = load("res://shaders/mote_wax.gdshader")
	_mat.set_shader_parameter("u_tall", TALL)
	var m := MeshInstance3D.new()
	m.mesh = _mesh
	m.material_override = _mat
	add_child(m)
	flame = Flame.new(1.5)
	add_child(flame)
	var body := StaticBody3D.new()
	body.collision_layer = 2
	body.collision_mask = 0
	var c := CollisionShape3D.new()
	var s := CylinderShape3D.new()
	s.radius = 0.85
	s.height = 2.0
	c.shape = s
	c.position.y = 1.0
	body.add_child(c)
	add_child(body)
	left = 1.0
	flame.set_amount(1.0, 0.0)


func _set_left(k: float) -> void:
	left = clampf(k, 0.0, 1.0)
	if flame:
		_mat.set_shader_parameter("u_left", left)
		flame.position.y = FOOT + (TALL - FOOT) * lerpf(0.10, 1.0, left) - 0.12


## Out, or burning again.
func burn(on: bool) -> void:
	flame.set_amount(1.0 if on else 0.0, 0.8)
	var t := create_tween()
	t.tween_method(func(k: float) -> void: _mat.set_shader_parameter("u_lit", k), 0.0 if on else 1.0, 1.0 if on else 0.0, 0.9)


## A turned body with runs of wax down its sides and a pool at its foot.
static func _wax() -> ArrayMesh:
	const N := 40
	const ROWS := 26
	var rng := RandomNumberGenerator.new()
	rng.seed = 4
	var runs := PackedFloat32Array()
	for j in N:
		runs.append(rng.randf_range(0.25, 1.0))
	var v := PackedVector3Array()
	var idx := PackedInt32Array()
	for i in ROWS + 1:
		var k := float(i) / ROWS
		for j in N:
			var run := smoothstep(1.0 - runs[j] * 0.9, 1.02 - runs[j] * 0.9, k) * 0.05 * (1.0 if j % 3 else 1.7)
			var r := 0.62 + run + 0.55 * exp(-k * 26.0) - 0.10 * smoothstep(0.985, 1.0, k)
			var a := TAU * j / N
			v.append(Vector3(cos(a) * r, k * TALL + (0.06 * sin(a * 3.0) * smoothstep(0.95, 1.0, k)), sin(a) * r))
	for i in ROWS:
		for j in N:
			var a := i * N + j
			var b := i * N + (j + 1) % N
			idx.append_array([a, b, a + N, b, b + N, a + N])
	v.append(Vector3(0, TALL - 0.16, 0))
	for j in N:
		idx.append_array([ROWS * N + j, ROWS * N + (j + 1) % N, v.size() - 1])
	var st := SurfaceTool.new()
	st.create_from_arrays(_arrays(v, idx))
	st.generate_normals()
	return st.commit()


static func _arrays(v: PackedVector3Array, idx: PackedInt32Array) -> Array:
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = v
	a[Mesh.ARRAY_INDEX] = idx
	return a
