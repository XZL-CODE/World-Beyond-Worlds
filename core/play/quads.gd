class_name Quads
extends RefCounted
## Little squares that a shader moves about, and one shared material per effect: flecks, petals, glints, a moth.

static var _mats: Dictionary = {}
static var _clouds: Dictionary = {}


## The one material of shaders/<name>.gdshader. Drawn after the sea, so it can hang in front of water.
static func mat(shader: String, priority := 1) -> ShaderMaterial:
	if not _mats.has(shader):
		var m := ShaderMaterial.new()
		m.shader = load("res://shaders/%s.gdshader" % shader)
		m.render_priority = priority
		_mats[shader] = m
	return _mats[shader]


## count squares: UV runs from -1 to 1 over each, COLOR holds four random numbers that belong to it.
static func cloud(count: int) -> ArrayMesh:
	if not _clouds.has(count):
		var rng := RandomNumberGenerator.new()
		rng.seed = count
		var v := PackedVector3Array()
		var uv := PackedVector2Array()
		var col := PackedColorArray()
		var idx := PackedInt32Array()
		for i in count:
			var c := Color(rng.randf(), rng.randf(), rng.randf(), rng.randf())
			for k in 4:
				uv.append(Vector2((k & 1) * 2 - 1, (k >> 1) * 2 - 1))
				v.append(Vector3(uv[-1].x, uv[-1].y, 0.0))
				col.append(c)
			idx.append_array([i * 4, i * 4 + 1, i * 4 + 3, i * 4, i * 4 + 3, i * 4 + 2])
		_clouds[count] = from_arrays(v, idx, {Mesh.ARRAY_TEX_UV: uv, Mesh.ARRAY_COLOR: col})
	return _clouds[count]


static func from_arrays(v: PackedVector3Array, idx: PackedInt32Array, more := {}) -> ArrayMesh:
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_INDEX] = idx
	for k: int in more:
		arr[k] = more[k]
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return m


## A mesh in the world with one of these materials. room: how far from its middle the shader may move things.
static func show(mesh: Mesh, shader: String, room := AABB(), priority := 1) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = mesh
	m.material_override = mat(shader, priority)
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if room.size != Vector3.ZERO:
		m.custom_aabb = room
	return m
