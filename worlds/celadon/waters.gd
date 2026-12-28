extends RefCounted
## Makes the meshes of Celadon Valley that are neither land nor model: river, terraces, glazed rim, mist.
## Everything is read from the lines and lists the bake left in land.res.

const STEPS := 5            ## cuts across a river


static func river(land: LandData, line: String) -> ArrayMesh:
	var p: PackedVector3Array = land.lines[line]
	var w: PackedFloat32Array = land.lines[line + ".width"]
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var uv := PackedVector2Array()
	var col := PackedColorArray()
	var along := 0.0
	for i in p.size():
		var a := p[maxi(i - 1, 0)]
		var b := p[mini(i + 1, p.size() - 1)]
		var d := b - a
		if i > 0:
			along += p[i].distance_to(p[i - 1])
		var side := Vector3(-d.z, 0, d.x).normalized()
		var steep := absf(d.y) / maxf(d.length(), 0.001)
		var up := side.cross(d.normalized())
		for k in STEPS + 1:
			var q := float(k) / STEPS * 2.0 - 1.0
			v.append(p[i] + side * q * w[i])
			n.append(up if up.y > 0.0 else -up)
			uv.append(Vector2(q * w[i], along))
			col.append(Color(steep, absf(q), 0, 1))
	return _mesh(v, n, uv, col, _strip(p.size(), STEPS + 1))


## All the flooded fields in one mesh. UV: metres along the hill and across the field.
## UV2.x: how far the water must have come for this level to be full, 0 for the first terrace, 4 for the last.
static func paddies(land: LandData, mains: PackedInt32Array) -> ArrayMesh:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var uv := PackedVector2Array()
	var uv2 := PackedVector2Array()
	var idx := PackedInt32Array()
	var level := 0
	while land.lines.has("paddy_%02d_in" % level):
		var a: PackedVector3Array = land.lines["paddy_%02d_in" % level]
		var b: PackedVector3Array = land.lines["paddy_%02d_out" % level]
		var turn := 0.0
		for m in range(1, mains.size()):
			turn += clampf(float(level - mains[m - 1]) / (mains[m] - mains[m - 1]), 0.0, 1.0)
		var base := v.size()
		var along := 0.0
		for i in a.size():
			if i > 0:
				along += b[i].distance_to(b[i - 1])
			for q: Vector3 in [a[i], b[i]]:
				v.append(q)
				n.append(Vector3.UP)
				uv2.append(Vector2(turn, level))
			uv.append(Vector2(along, 0))
			uv.append(Vector2(along, a[i].distance_to(b[i])))
		for i in _strip(a.size(), 2):
			idx.append(base + i)
		level += 1
	return _mesh(v, n, uv, PackedColorArray(), idx, uv2)


## The lip of the tray, ring by ring from its foot, over the crest and down the outside. UV: metres round and up.
static func rim(land: LandData) -> ArrayMesh:
	var v := PackedVector3Array()
	var uv := PackedVector2Array()
	var rings := 0
	var up := PackedFloat32Array()
	while land.lines.has("rim_%02d" % rings):
		var p: PackedVector3Array = land.lines["rim_%02d" % rings]
		if rings == 0:
			up.resize(p.size())
		for i in p.size():
			if rings > 0:
				up[i] += p[i].distance_to(v[(rings - 1) * p.size() + i])
			v.append(p[i])
			uv.append(Vector2(float(i) / (p.size() - 1) * TAU * 590.0, up[i]))
		rings += 1
	var wide := v.size() / rings
	var n := PackedVector3Array()
	for j in rings:
		for i in wide:
			var x := v[j * wide + (i + 1) % (wide - 1)] - v[j * wide + (i - 1 + wide - 1) % (wide - 1)]
			var z := v[mini(j + 1, rings - 1) * wide + i] - v[maxi(j - 1, 0) * wide + i]
			n.append(x.cross(z).normalized())
	return _mesh(v, n, uv, PackedColorArray(), _strip(rings, wide))


## Sheets of mist that turn to the eye. variant 0 hangs about the pinnacles when the hour is misty, 1 always, at the falls.
static func mist(land: LandData) -> MultiMesh:
	var a: PackedFloat32Array = land.lists.mist
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE
	var m := MultiMesh.new()
	m.transform_format = MultiMesh.TRANSFORM_3D
	m.use_custom_data = true
	m.mesh = quad
	m.instance_count = a.size() / 8
	for i in m.instance_count:
		var k := i * 8
		m.set_instance_transform(i, Transform3D(Basis(), Vector3(a[k], a[k + 1], a[k + 2])))
		m.set_instance_custom_data(i, Color(a[k + 4], a[k + 5], a[k + 7], a[k + 3]))
	return m


static func _strip(rows: int, wide: int) -> PackedInt32Array:
	var idx := PackedInt32Array()
	for j in rows - 1:
		for i in wide - 1:
			var a := j * wide + i
			idx.append_array([a, a + 1, a + wide, a + 1, a + wide + 1, a + wide])
	return idx


static func _mesh(v: PackedVector3Array, n: PackedVector3Array, uv: PackedVector2Array, col: PackedColorArray, idx: PackedInt32Array, uv2 := PackedVector2Array()) -> ArrayMesh:
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = v
	a[Mesh.ARRAY_NORMAL] = n
	a[Mesh.ARRAY_TEX_UV] = uv
	if col.size():
		a[Mesh.ARRAY_COLOR] = col
	if uv2.size():
		a[Mesh.ARRAY_TEX_UV2] = uv2
	a[Mesh.ARRAY_INDEX] = idx
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	return m
