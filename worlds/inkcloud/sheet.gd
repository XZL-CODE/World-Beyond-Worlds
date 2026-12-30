class_name InkSheet
extends Node3D
## What the painting is made of besides rock: the sea of cloud, brushfuls of mist, the seal in the sky, gold leaf,
## the brocade it is mounted on, and its water.

const SEAL_FAR := 2000.0
const SEAL_WIDE := 5.0               ## degrees
const RIM := 600.0

var world: World
var seal: MeshInstance3D
var leaf: MeshInstance3D
var _puff: MeshInstance3D
var _puff_left := 0.0
var _silk: ShaderMaterial


func _ready() -> void:
	name = "Sheet"
	_cloud()
	_mist()
	_brocade()
	leaf = _show(_ball(), "inkcloud_leaf")
	leaf.scale = Vector3.ONE * 2500.0
	leaf.sorting_offset = -5000.0
	seal = _show(QuadMesh.new(), "inkcloud_seal")
	seal.scale = Vector3.ONE * SEAL_FAR * tan(deg_to_rad(SEAL_WIDE * 0.5)) * 2.2
	seal.sorting_offset = -2900.0        # over the shadow behind the paper (passer.gd)
	add_child(contour())
	_stream("spring", 1.3)
	_stream("brook", 1.5)
	_fall(_end("spring"), world.place("pool"), 2.4)
	_fall(_end("brook"), Vector3(_end("brook").x + 5.0, -6.0, _end("brook").z + 17.0), 2.8)
	_pool(world.place("pool"), 10.5)


func follow(look: Dictionary) -> void:
	var eye := get_viewport().get_camera_3d()
	if eye:
		seal.global_position = eye.global_position + world.sky.sun * SEAL_FAR
		seal.look_at(eye.global_position, Vector3.UP)
		leaf.global_position = eye.global_position
	seal.visible = look.moon < 0.98
	seal.material_override.set_shader_parameter("u_show", (1.0 - look.moon) * (1.0 - 0.72 * look.fall.x))
	leaf.visible = look.get("gold", 0.0) > 0.01
	leaf.material_override.set_shader_parameter("u_gold", look.get("gold", 0.0))
	_silk.set_shader_parameter("u_level", look.get("level", 1.0))
	_puff_left = maxf(0.0, _puff_left - get_process_delta_time())
	_puff.visible = _puff_left > 0.0


## Puts the painter's brush into the hands of the ground, the grass, the rocks and the plants. Without it they are washes only.
static func brush(ground: ShaderMaterial, grass: Grass) -> void:
	var mats: Array[ShaderMaterial] = [ground, Mats.of("inkrock"), Mats.of("inkleaf")]
	if grass._mat:
		mats.append(grass._mat)
	for m in mats:
		m.set_shader_parameter("u_strokes", load("res://worlds/inkcloud/strokes.png"))


## The brush that goes over the whole sheet and draws the edges of things.
static func contour() -> MeshInstance3D:
	var c := _painted(QuadMesh.new(), "inkcloud_contour")
	c.custom_aabb = AABB(Vector3(-2000, -2000, -2000), Vector3(4000, 4000, 4000))
	c.sorting_offset = -2000.0
	c.ignore_occlusion_culling = true
	return c


## A cushion of cloud under someone who is being carried.
func puff(at: Vector3) -> void:
	_puff.global_position = at + Vector3(0, -0.9, 0)
	_puff_left = 0.8


## ------------------------------------------------------------------ making

func _show(mesh: Mesh, shader: String) -> MeshInstance3D:
	var i := _painted(mesh, shader)
	add_child(i)
	return i


static func _painted(mesh: Mesh, shader: String) -> MeshInstance3D:
	var i := MeshInstance3D.new()
	i.mesh = mesh
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/%s.gdshader" % shader)
	i.material_override = m
	i.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	i.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	return i


func _ball() -> SphereMesh:
	var s := SphereMesh.new()
	s.radius = 1.0
	s.height = 2.0
	s.radial_segments = 48
	s.rings = 24
	return s


func _cloud() -> void:
	var c := _show(Sea._grid(110, 180), "inkcloud_sea")
	c.custom_aabb = AABB(Vector3(-2000, -14, -2000), Vector3(4000, 28, 4000))
	c.sorting_offset = -1500.0
	c.ignore_occlusion_culling = true


func _brocade() -> void:
	var c := CylinderMesh.new()
	c.top_radius = RIM
	c.bottom_radius = RIM
	c.height = 460.0
	c.radial_segments = 128
	c.rings = 1
	c.cap_top = false
	c.cap_bottom = false
	var b := _show(c, "inkcloud_brocade")
	b.position.y = 190.0
	b.sorting_offset = -2500.0
	_silk = b.material_override


## Wisps where the cloud laps at the rocks, and long bands that cut the mountains off from their feet.
func _mist() -> void:
	var rows: PackedFloat32Array = world.land.lists.get("wisp", PackedFloat32Array())
	var bands: PackedFloat32Array = world.land.lists.get("band", PackedFloat32Array())
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = QuadMesh.new()
	mm.instance_count = (rows.size() + bands.size()) / 8
	var n := 0
	for a: PackedFloat32Array in [rows, bands]:
		var wide := a == bands
		for k in range(0, a.size(), 8):
			var s := a[k + 4]
			var size := Vector3(150.0 * s, 26.0 * s, 1.0) if wide else Vector3(46.0 * s, 24.0 * s, 1.0)
			mm.set_instance_transform(n, Transform3D(Basis.from_scale(size), Vector3(a[k], a[k + 1], a[k + 2])))
			mm.set_instance_custom_data(n, Color(fposmod(a[k + 3], 1.0), 0.62 if wide else 0.72, 0, 0))
			n += 1
	var i := MultiMeshInstance3D.new()
	i.multimesh = mm
	i.material_override = _mist_mat()
	i.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	i.custom_aabb = AABB(Vector3(-700, -20, -700), Vector3(1400, 260, 1400))
	add_child(i)
	_puff = _show(QuadMesh.new(), "inkcloud_puff")
	_puff.scale = Vector3(5.0, 2.6, 1.0)
	_puff.top_level = true
	_puff.visible = false


func _mist_mat() -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/inkcloud_mist.gdshader")
	return m


## Small things by the hundred: one MultiMesh for each kind in each square of the land. level: which level of detail to draw.
func sow(list: String, models: Array[String], level: int, reach: float) -> void:
	const SIDE := 96.0
	var a: PackedFloat32Array = world.land.lists.get(list, PackedFloat32Array())
	var beds := {}
	for k in range(0, a.size(), 8):
		if list == "dots" and not _lies(LandData.row(a, k)):
			continue
		var bed := Vector3i(int(floor(a[k] / SIDE)), int(floor(a[k + 2] / SIDE)), int(a[k + 7]) % models.size())
		if not beds.has(bed):
			beds[bed] = [] as Array[Transform3D]
		beds[bed].append(LandData.row(a, k))
	for bed: Vector3i in beds:
		var rows: Array[Transform3D] = beds[bed]
		var middle := Vector3.ZERO
		for t in rows:
			middle += t.origin / rows.size()
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = Mats.dress(PropData.of(models[bed.z]), level)
		mm.instance_count = rows.size()
		for n in rows.size():
			mm.set_instance_transform(n, rows[n].translated(-middle))
		var i := MultiMeshInstance3D.new()
		i.multimesh = mm
		i.position = middle
		i.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		i.visibility_range_end = reach + SIDE * 0.5
		add_child(i)


## A flat patch on a brink or a wall would hang in the air.
func _lies(t: Transform3D) -> bool:
	if world.land.normal_at(t.origin.x, t.origin.z).y < 0.72:
		return false
	for o: Vector3 in [Vector3(1.2, 0, 0), Vector3(-1.2, 0, 0), Vector3(0, 0, 0.7), Vector3(0, 0, -0.7)]:
		var q := t * o
		if q.y - world.land.y_at(q.x, q.z) > 0.2:
			return false
	return true


## ------------------------------------------------------------------ water

func _end(line: String) -> Vector3:
	var l: PackedVector3Array = world.land.lines[line]
	return l[l.size() - 1]


## A ribbon along points. fall: 0 a stream, 1 a waterfall, one per point.
func _ribbon(points: PackedVector3Array, half: PackedFloat32Array, fall: PackedFloat32Array) -> void:
	var v := PackedVector3Array()
	var uv := PackedVector2Array()
	var uv2 := PackedVector2Array()
	var idx := PackedInt32Array()
	var along := 0.0
	var across := 4
	for i in points.size():
		var d := points[mini(i + 1, points.size() - 1)] - points[maxi(i - 1, 0)]
		var side := Vector3(-d.z, 0, d.x).normalized()
		if i > 0:
			along += points[i].distance_to(points[i - 1])
		for j in across + 1:
			var u := float(j) / across
			v.append(points[i] + side * (u * 2.0 - 1.0) * half[i])
			uv.append(Vector2(u, along))
			uv2.append(Vector2(fall[i], 0))
	for i in points.size() - 1:
		for j in across:
			var a := i * (across + 1) + j
			idx.append_array([a, a + across + 1, a + 1, a + 1, a + across + 1, a + across + 2])
	_water(v, uv, uv2, idx)


func _water(v: PackedVector3Array, uv: PackedVector2Array, uv2: PackedVector2Array, idx: PackedInt32Array) -> void:
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_TEX_UV] = uv
	arr[Mesh.ARRAY_TEX_UV2] = uv2
	arr[Mesh.ARRAY_INDEX] = idx
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	_show(m, "inkcloud_water")


func _stream(line: String, half: float) -> void:
	var points: PackedVector3Array = world.land.lines[line]
	var h := PackedFloat32Array()
	var f := PackedFloat32Array()
	for i in points.size():
		h.append(half)
		f.append(0.0)
	f[-1] = 0.5
	_ribbon(points, h, f)


## Over the lip and down, thrown a little forward, wider as it goes.
func _fall(from: Vector3, to: Vector3, wide: float) -> void:
	var points := PackedVector3Array()
	var h := PackedFloat32Array()
	var f := PackedFloat32Array()
	for i in 25:
		var t := i / 24.0
		var fore := minf(1.0, sqrt(t) * 1.25) if t < 0.64 else 1.0
		points.append(Vector3(lerpf(from.x, to.x, fore), lerpf(from.y, to.y, t), lerpf(from.z, to.z, fore)))
		h.append(wide * lerpf(0.5, 1.15, t))
		f.append(smoothstep(0.0, 0.08, t))
	_ribbon(points, h, f)


func _pool(at: Vector3, radius: float) -> void:
	var v := PackedVector3Array([at])
	var uv := PackedVector2Array([Vector2(0.5, 0)])
	var uv2 := PackedVector2Array([Vector2.ZERO])
	var idx := PackedInt32Array()
	for i in 40:
		var a := TAU * i / 40.0
		v.append(at + Vector3(cos(a), 0, sin(a)) * radius)
		uv.append(Vector2(0.5 + cos(a) * 1.5, sin(a) * radius))
		uv2.append(Vector2.ZERO)
		idx.append_array([0, 1 + i, 1 + (i + 1) % 40])
	_water(v, uv, uv2, idx)
