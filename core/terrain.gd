class_name Terrain
extends Node3D
## Draws and collides with a LandData heightfield.
## The world is cut into square chunks. All chunks share five flat grids, one per level of detail; the shader lifts
## them to the heightfield and eases a chunk into its next level before the switch, so nothing pops.

const CELLS: Array[int] = [128, 64, 32, 16, 8]
const SAMPLES := 64        ## of the heightfield along one side of a chunk
const REACH := 56.0        ## metres at which the finest level hands over; doubles per level
const LENS := 58.0         ## degrees the picture is high in play. A longer lens brings the land nearer, so everything hands over later

var land: LandData
var material: ShaderMaterial
var collider: StaticBody3D
var sunk := -INF           ## ground that lies wholly below this is under water and throws no shadow

var _grids: Array[ArrayMesh] = []
var _rids: Array[RID] = []
var _centres := PackedVector2Array()
var _levels := PackedInt32Array()
var _eye := Vector2(INF, INF)
var _reach := REACH


func setup(data: LandData, mat: ShaderMaterial, collide := true) -> void:
	land = data
	land.unpack()
	material = mat
	material.set_shader_parameter("u_reach", _reach)
	for level in CELLS.size():
		_grids.append(_grid(CELLS[level], level))
	if collide:
		_collide()
	if is_inside_tree():
		_build()


func _enter_tree() -> void:
	if land and _rids.is_empty():
		_build()


func _exit_tree() -> void:
	_clear()


func _clear() -> void:
	for r in _rids:
		RenderingServer.free_rid(r)
	_rids.clear()


func _build() -> void:
	var chunks := (land.size - 1) / SAMPLES
	var side := land.span / chunks
	var n := SAMPLES
	var world := get_world_3d().scenario
	_centres.resize(chunks * chunks)
	_levels.resize(chunks * chunks)
	for j in chunks:
		for i in chunks:
			var lo := INF
			var hi := -INF
			for v in range(0, n + 1, 4):
				var k := (j * n + v) * land.size + i * n
				for u in range(0, n + 1, 4):
					var y := land.heights[k + u]
					lo = minf(lo, y)
					hi = maxf(hi, y)
			var at := Vector3(i * side - land.span * 0.5, 0.0, j * side - land.span * 0.5)
			var r := RenderingServer.instance_create2(_grids[-1].get_rid(), world)
			RenderingServer.instance_set_transform(r, Transform3D(Basis.from_scale(Vector3(side, 1.0, side)), at))
			RenderingServer.instance_set_custom_aabb(r, AABB(Vector3(-0.03, lo - 4.0, -0.03), Vector3(1.06, hi - lo + 8.0, 1.06)))
			RenderingServer.instance_geometry_set_material_override(r, material.get_rid())
			if hi - lo < 1.5 or hi < sunk:
				RenderingServer.instance_geometry_set_cast_shadows_setting(r, RenderingServer.SHADOW_CASTING_SETTING_OFF)
			_rids.append(r)
			_centres[j * chunks + i] = Vector2(at.x + side * 0.5, at.z + side * 0.5)
			_levels[j * chunks + i] = CELLS.size() - 1
	_eye = Vector2(INF, INF)


## Call once a frame with the place the picture is taken from.
func follow(eye: Vector3) -> void:
	var e := Vector2(eye.x, eye.z)
	var cam := get_viewport().get_camera_3d()
	var reach := REACH * (clampf(tan(deg_to_rad(LENS * 0.5)) / tan(deg_to_rad(cam.fov * 0.5)), 1.0, 3.5) if cam else 1.0)
	if e.distance_squared_to(_eye) < 0.25 and absf(reach - _reach) < 1.0:
		return
	_eye = e
	if reach != _reach:
		_reach = reach
		material.set_shader_parameter("u_reach", reach)
	var last := CELLS.size() - 1
	for k in _rids.size():
		var d := _centres[k].distance_to(e) / _reach
		var level := 0 if d < 1.0 else mini(int(floor(log(d) / log(2.0))) + 1, last)
		if level != _levels[k]:
			_levels[k] = level
			RenderingServer.instance_set_base(_rids[k], _grids[level].get_rid())


func _collide() -> void:
	collider = StaticBody3D.new()
	collider.collision_layer = 1
	collider.collision_mask = 0
	var s := CollisionShape3D.new()
	var h := HeightMapShape3D.new()
	h.map_width = land.size
	h.map_depth = land.size
	# the shape's grid is one unit wide, so heights are divided by the uniform scale that makes it the right size
	var a := land.heights.duplicate()
	var k := 1.0 / land.cell
	for i in a.size():
		a[i] *= k
	h.map_data = a
	s.shape = h
	collider.scale = Vector3.ONE * land.cell
	collider.add_child(s)
	add_child(collider)


static func _grid(n: int, level: int) -> ArrayMesh:
	var v := PackedVector3Array()
	var uv := PackedVector2Array()
	var idx := PackedInt32Array()
	var tag := Vector2(n, level)
	for j in n + 1:
		for i in n + 1:
			v.append(Vector3(float(i) / n, 0.0, float(j) / n))
			uv.append(tag)
	for j in n:
		for i in n:
			var a := j * (n + 1) + i
			# alternate the diagonal so ridges do not all lean one way
			if (i + j) & 1:
				idx.append_array([a, a + 1, a + n + 1, a + 1, a + n + 2, a + n + 1])
			else:
				idx.append_array([a, a + 1, a + n + 2, a, a + n + 2, a + n + 1])
	# a skirt hangs from the rim and hides the seam between levels
	var drop := -0.6 * pow(2.0, level) - 0.6
	for edge in 4:
		var base := v.size()
		for i in n + 1:
			var t := float(i) / n
			var p: Vector3 = [Vector3(t, 0, 0), Vector3(1, 0, t), Vector3(1.0 - t, 0, 1), Vector3(0, 0, 1.0 - t)][edge]
			v.append(p)
			v.append(p + Vector3(0, drop, 0))
			uv.append(tag)
			uv.append(tag)
		for i in n:
			var a := base + i * 2
			idx.append_array([a, a + 1, a + 2, a + 2, a + 1, a + 3])
	var m := ArrayMesh.new()
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_TEX_UV] = uv
	arr[Mesh.ARRAY_INDEX] = idx
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return m
