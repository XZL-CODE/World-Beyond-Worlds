extends RefCounted
## Makes the meshes of Celadon Valley that are neither land nor model: river, terraces, glazed rim, mist.
## Everything is read from the lists the bake left in land.res, eight numbers a row.

const STEPS := 5            ## cuts across a river


## x y z of the middle of the stream, half its width.
static func river(land: LandData, list: String) -> ArrayMesh:
	var a: PackedFloat32Array = land.lists[list]
	var p := PackedVector3Array()
	for k in range(0, a.size(), 8):
		p.append(Vector3(a[k], a[k + 1], a[k + 2]))
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var uv := PackedVector2Array()
	var col := PackedColorArray()
	var along := 0.0
	for i in p.size():
		var d := p[mini(i + 1, p.size() - 1)] - p[maxi(i - 1, 0)]
		var half := a[i * 8 + 3]
		if i > 0:
			along += p[i].distance_to(p[i - 1])
		var side := Vector3(-d.z, 0, d.x).normalized()
		var steep := absf(d.y) / maxf(d.length(), 0.001)
		var up := side.cross(d.normalized())
		for k in STEPS + 1:
			var q := float(k) / STEPS * 2.0 - 1.0
			v.append(p[i] + side * q * half)
			n.append(up if up.y > 0.0 else -up)
			uv.append(Vector2(q * half, along))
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
	var a: PackedFloat32Array = land.lists.fields
	var along := 0.0
	for i in a.size() / 8:
		var k := i * 8
		var inner := Vector3(a[k], a[k + 1], a[k + 2])
		var outer := Vector3(a[k + 3], a[k + 4], a[k + 5])
		var level := int(a[k + 6])
		if i == 0 or int(a[k - 2]) != level:
			along = 0.0
		else:
			along += outer.distance_to(v[-1])
			var q := i * 2
			idx.append_array([q - 2, q - 1, q, q - 1, q + 1, q])
		var turn := 0.0
		for m in range(1, mains.size()):
			turn += clampf(float(level - mains[m - 1]) / (mains[m] - mains[m - 1]), 0.0, 1.0)
		v.append_array([inner, outer])
		n.append_array([Vector3.UP, Vector3.UP])
		uv.append_array([Vector2(along, 0), Vector2(along, inner.distance_to(outer))])
		uv2.append_array([Vector2(turn, level), Vector2(turn, level)])
	return _mesh(v, n, uv, PackedColorArray(), idx, uv2)


## The lip of the tray, ring by ring from its foot, over the crest and down the outside. UV: metres round and up.
static func rim(land: LandData) -> ArrayMesh:
	var v := PackedVector3Array()
	var uv := PackedVector2Array()
	var up := PackedFloat32Array()
	var a: PackedFloat32Array = land.lists.rim
	var rings := int(a[a.size() - 5]) + 1
	var wide := a.size() / 8 / rings
	up.resize(wide)
	for i in a.size() / 8:
		var p := Vector3(a[i * 8], a[i * 8 + 1], a[i * 8 + 2])
		if i >= wide:
			up[i % wide] += p.distance_to(v[i - wide])
		v.append(p)
		uv.append(Vector2(float(i % wide) / (wide - 1) * TAU * 590.0, up[i % wide]))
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
