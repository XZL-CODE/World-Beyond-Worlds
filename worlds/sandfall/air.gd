extends Node3D
## What moves in the air of the Sandfall: the falling thread, the cloud at its foot, sand low over the ground, smoke on the crests.

const THREAD_ROWS := 72
const PUFFS := 30
const RINGS := 40
const SPOKES := 56

var thread: ShaderMaterial
var smoke: ShaderMaterial


## foot: where the thread lands. crests: the land's list of places where sand leaves a crest.
func setup(foot: Vector3, crests: PackedFloat32Array) -> void:
	thread = _add(_ribbon(), "thread", foot + Vector3.DOWN * 1.5, AABB(Vector3(-40, -10, -40), Vector3(80, 700, 80)))
	smoke = _add(_puffs(), "smoke", foot, AABB(Vector3(-45, -25, -45), Vector3(90, 50, 90)))
	_add(_ring(), "drift", Vector3.ZERO, AABB(Vector3(-800, -30, -800), Vector3(1600, 160, 1600)))
	_plumes(crests)


## The thread shines a little by itself after dark, so the way is never lost.
func glow(k: float) -> void:
	thread.set_shader_parameter("u_own", k)
	smoke.set_shader_parameter("u_own", k)


func _add(mesh: Mesh, kind: String, at: Vector3, box: AABB) -> ShaderMaterial:
	var i := MeshInstance3D.new()
	i.name = kind.to_pascal_case()
	i.mesh = mesh
	i.position = at
	i.custom_aabb = box
	i.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	i.material_override = _mat(kind)
	add_child(i)
	return i.material_override


func _mat(kind: String) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/sandfall_%s.gdshader" % kind)
	return m


func _plumes(crests: PackedFloat32Array) -> void:
	var m := MultiMesh.new()
	m.transform_format = MultiMesh.TRANSFORM_3D
	m.mesh = _strip()
	m.instance_count = crests.size() / 8
	for i in m.instance_count:
		m.set_instance_transform(i, LandData.row(crests, i * 8))
	var n := MultiMeshInstance3D.new()
	n.name = "Plumes"
	n.multimesh = m
	n.material_override = _mat("plume")
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.custom_aabb = AABB(Vector3(-650, -10, -650), Vector3(1300, 140, 1300))
	add_child(n)


## A ladder of quads; the shader decides how high and wide it is.
static func _ribbon() -> ArrayMesh:
	var v := PackedVector3Array()
	var uv := PackedVector2Array()
	var idx := PackedInt32Array()
	for j in THREAD_ROWS + 1:
		for i in 3:
			v.append(Vector3.ZERO)
			uv.append(Vector2(i - 1, float(j) / THREAD_ROWS))
	for j in THREAD_ROWS:
		for i in 2:
			var a := j * 3 + i
			idx.append_array([a, a + 1, a + 4, a, a + 4, a + 3])
	return _mesh(v, uv, idx)


static func _puffs() -> ArrayMesh:
	var v := PackedVector3Array()
	var uv := PackedVector2Array()
	var uv2 := PackedVector2Array()
	var idx := PackedInt32Array()
	for i in PUFFS:
		for c: Vector2 in [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]:
			v.append(Vector3.ZERO)
			uv.append(c)
			uv2.append(Vector2(fposmod(i * 0.61803, 1.0), fposmod(i * 0.38197 + 0.1, 1.0)))
		idx.append_array([i * 4, i * 4 + 1, i * 4 + 2, i * 4, i * 4 + 2, i * 4 + 3])
	return _mesh(v, uv, idx, uv2)


static func _ring() -> ArrayMesh:
	var v := PackedVector3Array()
	var uv := PackedVector2Array()
	var idx := PackedInt32Array()
	for j in RINGS + 1:
		for i in SPOKES + 1:
			v.append(Vector3.ZERO)
			uv.append(Vector2(TAU * i / SPOKES, float(j) / RINGS))
	for j in RINGS:
		for i in SPOKES:
			var a := j * (SPOKES + 1) + i
			idx.append_array([a, a + 1, a + SPOKES + 2, a, a + SPOKES + 2, a + SPOKES + 1])
	return _mesh(v, uv, idx)


static func _strip() -> ArrayMesh:
	var v := PackedVector3Array()
	var uv := PackedVector2Array()
	var idx := PackedInt32Array()
	for i in 6:
		for j in 2:
			v.append(Vector3(i * 2.0, j, 0))
			uv.append(Vector2(i / 5.0, j))
	for i in 5:
		idx.append_array([i * 2, i * 2 + 1, i * 2 + 3, i * 2, i * 2 + 3, i * 2 + 2])
	return _mesh(v, uv, idx)


static func _mesh(v: PackedVector3Array, uv: PackedVector2Array, idx: PackedInt32Array, uv2 := PackedVector2Array()) -> ArrayMesh:
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = v
	a[Mesh.ARRAY_TEX_UV] = uv
	a[Mesh.ARRAY_INDEX] = idx
	if not uv2.is_empty():
		a[Mesh.ARRAY_TEX_UV2] = uv2
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	return m
