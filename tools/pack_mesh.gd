extends SceneTree
## Packs build/mesh/<name>.mesh (written by tools/bake/kit.py) into props/<name>.res.
##   godot --headless --path . -s tools/pack_mesh.gd -- lighthouse pine_0 ...      or  -- all


func _initialize() -> void:
	var names := OS.get_cmdline_user_args()
	if names.size() == 1 and names[0] == "all":
		names = PackedStringArray()
		for f in DirAccess.get_files_at("res://build/mesh"):
			if f.ends_with(".mesh"):
				names.append(f.trim_suffix(".mesh"))
	var bad := 0
	for n in names:
		if not pack(n):
			bad += 1
	quit(bad)


func pack(name: String) -> bool:
	var path := "res://build/mesh/%s.mesh" % name
	var raw := FileAccess.get_file_as_bytes(path)
	if raw.is_empty():
		push_error("nothing at " + path)
		return false
	var head := raw.decode_u32(0)
	var info: Dictionary = JSON.parse_string(raw.slice(4, 4 + head).get_string_from_utf8())
	var at := 4 + head
	var get_bytes := func(r: Array) -> PackedByteArray: return raw.slice(at + int(r[0]), at + int(r[0]) + int(r[1]))
	var d := PropData.new()
	for level: Dictionary in info.levels:
		var im := ImporterMesh.new()
		var kinds := PackedStringArray()
		for s: Dictionary in level.surfaces:
			var a := []
			a.resize(Mesh.ARRAY_MAX)
			a[Mesh.ARRAY_VERTEX] = _v3(get_bytes.call(s.pos))
			a[Mesh.ARRAY_NORMAL] = _v3(get_bytes.call(s.nrm))
			a[Mesh.ARRAY_TANGENT] = get_bytes.call(s.tan).to_float32_array()
			a[Mesh.ARRAY_TEX_UV] = _v2(get_bytes.call(s.uv))
			a[Mesh.ARRAY_COLOR] = _col(get_bytes.call(s.col))
			a[Mesh.ARRAY_CUSTOM0] = get_bytes.call(s.aux)
			a[Mesh.ARRAY_INDEX] = get_bytes.call(s.idx).to_int32_array()
			var flags := (Mesh.ARRAY_CUSTOM_RGBA8_UNORM << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT) | Mesh.ARRAY_FLAG_COMPRESS_ATTRIBUTES
			im.add_surface(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, null, s.kind, flags)
			kinds.append(s.kind)
		if info.auto_lod:
			im.generate_lods(25.0, 60.0, [])
		var m := im.get_mesh()
		d.levels.append(m)
		d.kinds.append(kinds)
		d.from.append(level.from)
		d.bounds = m.get_aabb() if d.levels.size() == 1 else d.bounds.merge(m.get_aabb())
	var soup := PackedVector3Array()
	for s: Dictionary in info.shapes:
		match s.type:
			"box":
				var b := BoxShape3D.new()
				b.size = Vector3(s.size[0], s.size[1], s.size[2])
				_shape(d, b, Transform3D(Basis(Vector3.UP, s.yaw) * Basis(Vector3.RIGHT, s.tilt), _p(s.at)))
			"cylinder":
				var c := CylinderShape3D.new()
				c.radius = s.radius
				c.height = s.height
				_shape(d, c, Transform3D(Basis(), _p(s.at)))
			"hull":
				var h := ConvexPolygonShape3D.new()
				h.points = _v3(get_bytes.call(s.points))
				_shape(d, h, Transform3D())
			"mesh":
				soup.append_array(_v3(get_bytes.call(s.tri)))
	if soup.size() > 0:
		var c := ConcavePolygonShape3D.new()
		c.set_faces(soup)
		c.backface_collision = true
		_shape(d, c, Transform3D())
	for l: Dictionary in info.lamps:
		d.lamps.append({kind = l.kind, at = _p(l.at), color = Color(l.color[0], l.color[1], l.color[2]), energy = l.energy, reach = l.reach})
	for k: String in info.marks:
		d.marks[k] = Transform3D(Basis(Vector3.UP, info.marks[k].yaw), _p(info.marks[k].at))
	for r: Dictionary in info.get("rooms", []):
		d.rooms.append({at = Transform3D(Basis(Vector3.UP, r.yaw), _p(r.at)), size = _p(r.size), round = r.round})
	DirAccess.make_dir_recursive_absolute("res://props")
	var to := "res://props/%s.res" % name
	var err := ResourceSaver.save(d, to, ResourceSaver.FLAG_COMPRESS)
	print("%s: %s, %d KB, %d shapes" % [to, error_string(err), FileAccess.get_file_as_bytes(to).size() / 1024, d.shapes.size()])
	return err == OK


func _shape(d: PropData, s: Shape3D, t: Transform3D) -> void:
	d.shapes.append(s)
	d.shape_at.append(t)


static func _p(a: Array) -> Vector3:
	return Vector3(a[0], a[1], a[2])


static func _v3(b: PackedByteArray) -> PackedVector3Array:
	return b.to_vector3_array()


static func _v2(b: PackedByteArray) -> PackedVector2Array:
	return b.to_vector2_array()


static func _col(b: PackedByteArray) -> PackedColorArray:
	var out := PackedColorArray()
	out.resize(b.size() / 4)
	for i in out.size():
		out[i] = Color8(b[i * 4], b[i * 4 + 1], b[i * 4 + 2], b[i * 4 + 3])
	return out
