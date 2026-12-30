class_name FigureMesh
extends RefCounted
## Builds one skinned mesh out of lofts: closed rings of points, joined one after another. Everything a person is and carries
## goes into the same surface, so a person is one draw call.

enum Kind {CLOTH, STRAW, PAPER, WOOD, GLOW, HAIR, METAL}

var kind := Kind.CLOTH
var tint := Color(0.5, 0.5, 0.5)     ## linear albedo of what is added next
var rough := 0.9
var figured := 0.0                   ## how much of the cloth's own pattern shows
var bone: Variant = 0                ## a bone, or Callable(p) -> PackedFloat32Array [bone, weight, bone, weight, ...] of eight
var at := Transform3D()              ## moves what is added next

var _v := PackedVector3Array()
var _n := PackedVector3Array()
var _t := PackedFloat32Array()
var _c := PackedColorArray()
var _uv := PackedVector2Array()
var _x := PackedFloat32Array()
var _b := PackedInt32Array()
var _w := PackedFloat32Array()
var _i := PackedInt32Array()
var _parts := 0


## What the next parts are made of.
func of(k: Kind, hex: int, r := 0.9, fig := 0.0) -> FigureMesh:
	kind = k
	tint = Color.hex((hex << 8) | 0xFF).srgb_to_linear()
	rough = r
	figured = fig
	return self


func on(b: Variant, where := Transform3D()) -> FigureMesh:
	bone = b
	at = where
	return self


## Joins rings of equal length. ao: one number, or one per point in ring order. caps close the ends.
func loft(rings: Array[PackedVector3Array], ao: Variant = 1.0, caps := true) -> void:
	var n := rings[0].size()
	if caps:
		rings = rings.duplicate()
		rings.push_front(_dot(rings[0], n))
		rings.push_back(_dot(rings[-1], n))
	var m := rings.size()
	var mid := PackedVector3Array()
	for r in rings:
		var c := Vector3.ZERO
		for p in r:
			c += p
		mid.append(c / n)
	var base := _v.size()
	var col := Color(sqrt(tint.r), sqrt(tint.g), sqrt(tint.b), 1.0)
	var phase := fmod(_parts * 0.381966, 1.0)
	_parts += 1
	var many := ao is PackedFloat32Array
	var normals := PackedVector3Array()
	var sum := 0.0
	for i in m:
		var r := rings[i]
		var lo := rings[maxi(i - 1, 0)]
		var hi := rings[mini(i + 1, m - 1)]
		var axis := mid[mini(i + 1, m - 1)] - mid[maxi(i - 1, 0)]
		for j in n:
			var a := r[(j + 1) % n] - r[j - 1]
			var q := a.cross(hi[j] - lo[j])
			if q.length_squared() < 1e-16:
				q = axis * (1.0 if i > 0 else -1.0) * 1e-6
				normals.append(q)
				continue
			q = q.normalized()
			normals.append(q)
			sum += q.dot(r[j] - mid[i])
	var out := 1.0 if sum >= 0.0 else -1.0
	# straw has the same strands on every ring, and whole ones: measured in metres the plait would shear on a cone and not meet itself
	var strands := 0.0
	var girth := PackedFloat32Array()
	if kind == Kind.STRAW:
		for r in rings:
			var g := 0.0
			for j in n:
				g += r[j].distance_to(r[(j + 1) % n])
			girth.append(maxf(g, 1e-5))
			strands = maxf(strands, g)
		strands = maxf(1.0, roundf(strands * 230.0 / TAU)) * TAU / 230.0      # 230: as shaders/figure.gdshader weaves
	var along := 0.0
	var rot := at.basis.orthonormalized()
	for i in m:
		var r := rings[i]
		if i > 0:
			along += r[0].distance_to(rings[i - 1][0]) if i > 1 or not caps else 0.0
		var round_ := 0.0
		for j in n + 1:
			var p := r[j % n]
			var q := normals[i * n + j % n]
			if j > 0:
				round_ += p.distance_to(r[j - 1])
			var pole := q.length_squared() < 0.5
			q = q.normalized() * (1.0 if pole else out)
			var w := at * p
			_v.append(w)
			q = (rot * q).normalized()
			_n.append(q)
			var tg := (rot * (r[(j + 1) % n] - r[(j % n) - 1])).normalized()
			if tg.length_squared() < 0.5 or absf(tg.dot(q)) > 0.9:
				tg = q.cross(Vector3(0.31, 0.2, 0.93)).normalized()
			_t.append_array([tg.x, tg.y, tg.z, 1.0])
			if many:
				col.a = ao[clampi(i - (1 if caps else 0), 0, m - (3 if caps else 1)) * n + j % n]
			else:
				col.a = ao
			_c.append(col)
			_uv.append(Vector2(round_ * strands / girth[i] if kind == Kind.STRAW else round_, along))
			_x.append_array([float(kind), rough, figured, phase])
			_bind(p, w)
	for i in m - 1:
		var a := base + i * (n + 1)
		var b := a + n + 1
		for j in n:
			if out > 0.0:
				_i.append_array([a + j, b + j, a + j + 1, a + j + 1, b + j, b + j + 1])
			else:
				_i.append_array([a + j, a + j + 1, b + j, a + j + 1, b + j + 1, b + j])


func _bind(p: Vector3, w: Vector3) -> void:
	if bone is int:
		_b.append_array([bone, 0, 0, 0])
		_w.append_array([1.0, 0.0, 0.0, 0.0])
		return
	var k: PackedFloat32Array = bone.call(p if at == Transform3D() else w)
	_b.append_array([int(k[0]), int(k[2]), int(k[4]), int(k[6])])
	_w.append_array([k[1], k[3], k[5], k[7]])


func _dot(r: PackedVector3Array, n: int) -> PackedVector3Array:
	var c := Vector3.ZERO
	for p in r:
		c += p
	var out := PackedVector3Array()
	out.resize(n)
	out.fill(c / n)
	return out


## A body of revolution about y: each profile entry is (radius x, y, radius z).
func lathe(profile: Array[Vector3], sides := 20, ao: Variant = 1.0, caps := true) -> void:
	var rings: Array[PackedVector3Array] = []
	for q in profile:
		var r := PackedVector3Array()
		for j in sides:
			var a := TAU * j / sides
			r.append(Vector3(sin(a) * q.x, q.y, -cos(a) * q.z))
		rings.append(r)
	loft(rings, ao, caps)


func ball(c: Vector3, r: Vector3, sides := 12, rows := 7, ao := 1.0) -> void:
	var rings: Array[PackedVector3Array] = []
	for i in rows:
		var e := PI * (i + 0.5) / rows
		var ring := PackedVector3Array()
		for j in sides:
			var a := TAU * j / sides
			ring.append(c + Vector3(sin(a) * sin(e), cos(e), -cos(a) * sin(e)) * r)
		rings.append(ring)
	loft(rings, ao)


## A rope, stick or strap along points. size: half width across `flat`, half thickness the other way; taper: at the far end.
func rod(path: PackedVector3Array, size: Vector2, sides := 6, flat := Vector3.UP, taper := 1.0, ao: Variant = 1.0) -> void:
	var rings: Array[PackedVector3Array] = []
	var m := path.size()
	for i in m:
		var d := (path[mini(i + 1, m - 1)] - path[maxi(i - 1, 0)]).normalized()
		var s := (flat - d * flat.dot(d)).normalized()
		if s.length_squared() < 0.5:
			s = d.cross(Vector3(0.3, 0.1, 0.9)).normalized()
		var o := d.cross(s)
		var k := lerpf(1.0, taper, float(i) / maxi(m - 1, 1))
		var ring := PackedVector3Array()
		for j in sides:
			var a := TAU * (j + 0.5) / sides
			ring.append(path[i] + (s * cos(a) * size.x + o * sin(a) * size.y) * k)
		rings.append(ring)
	loft(rings, ao)


func stick(a: Vector3, b: Vector3, r: float, sides := 6, taper := 1.0) -> void:
	rod(PackedVector3Array([a, a.lerp(b, 0.5), b]), Vector2(r, r), sides, Vector3(0.37, 0.61, 0.70), taper)


## A strap that lies on the body: normals tell which way is off it.
func strap(path: PackedVector3Array, normals: PackedVector3Array, half: float, thick: float) -> void:
	var rings: Array[PackedVector3Array] = []
	var m := path.size()
	for i in m:
		var d := (path[mini(i + 1, m - 1)] - path[maxi(i - 1, 0)]).normalized()
		var o := normals[i].normalized()
		var s := d.cross(o).normalized() * half
		var p := path[i]
		o *= thick
		rings.append(PackedVector3Array([p - s - o, p - s * 1.0 + o * 0.6, p - s * 0.7 + o, p + s * 0.7 + o, p + s + o * 0.6, p + s - o]))
	loft(rings)


func points() -> int:
	return _v.size()


func mesh(material: Material) -> ArrayMesh:
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = _v
	a[Mesh.ARRAY_NORMAL] = _n
	a[Mesh.ARRAY_TANGENT] = _t
	a[Mesh.ARRAY_COLOR] = _c
	a[Mesh.ARRAY_TEX_UV] = _uv
	a[Mesh.ARRAY_CUSTOM0] = _x
	a[Mesh.ARRAY_BONES] = _b
	a[Mesh.ARRAY_WEIGHTS] = _w
	a[Mesh.ARRAY_INDEX] = _i
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
	m.surface_set_material(0, material)
	return m
