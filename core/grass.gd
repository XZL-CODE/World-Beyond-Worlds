class_name Grass
extends Node3D
## Grass and flowers around the eye. The land's cover map says where; the shader grows each blade from the height map.
## Squares of 12 m share three meshes: the same blades, fewer and simpler with distance.

const SIDE := 12.0
const MOST := 90                                    ## blades per square metre in the finest mesh
const FROM: Array[float] = [0.0, 13.0, 34.0]        ## metres at which each level takes over
const REACH := 92.0
const FLOWER_REACH := 46.0

static var _meshes: Array[ArrayMesh] = []
static var _flower_mesh: ArrayMesh

var land: LandData
var amount := 1.0: set = _set_amount                ## the quality setting's say, 1 is as it was drawn
var _mat: ShaderMaterial
var _flower_mat: ShaderMaterial
var _live: Dictionary = {}                          # cell -> [rid, level, flower rid or empty rid]
var _spare: Array[RID] = []
var _spare_flowers: Array[RID] = []
var _all: Array[RID] = []
var _grows: PackedByteArray
var _cells := 128
var _eye := Vector2(INF, INF)


## look: what World.turf() returns. {height, width, density, lean, tip (Vector3 on the ground's colour), flowers (0..1),
## petals = [Vector3, Vector3, Vector3], bare (no grass at all)}
func setup(data: LandData, look := {}, skin := "grass") -> void:
	land = data
	if look.get("bare", false):
		return
	if _meshes.is_empty():
		_flower_mesh = _flowers(1.6)
		for level in FROM.size():
			_meshes.append(_blades(_density(FROM[level]), level == 0))
	_mat = ShaderMaterial.new()
	_mat.shader = load("res://shaders/%s.gdshader" % skin)
	_mat.set_shader_parameter("u_blade", Vector2(look.get("height", 0.36), look.get("width", 0.011)))
	_mat.set_shader_parameter("u_lean", look.get("lean", 0.32))
	_mat.set_shader_parameter("u_tip", look.get("tip", Vector3(1.45, 1.38, 1.15)))
	_mat.set_shader_parameter("u_reach", REACH)
	_mat.set_shader_parameter("u_amount", amount)
	if look.get("flowers", 1.0) > 0.0:
		_flower_mat = _mat.duplicate()
		_flower_mat.set_shader_parameter("u_flowers", true)
		var petals: Array = look.get("petals", [Vector3(0.80, 0.78, 0.72), Vector3(0.72, 0.62, 0.26), Vector3(0.34, 0.30, 0.62)])
		for i in 3:
			_flower_mat.set_shader_parameter("u_petal_" + "abc"[i], petals[i])
	var m: Image = land.mask.duplicate()
	m.clear_mipmaps()
	while m.get_width() > 128:
		m.shrink_x2()
	_cells = ceili(land.span / SIDE)
	_grows = PackedByteArray()
	_grows.resize(_cells * _cells)
	var wide := m.get_width()
	var per := wide * SIDE / land.span
	for j in _cells:
		for i in _cells:
			var lush := 0.0
			for v in range(int(j * per), mini(ceili((j + 1) * per), wide)):
				for u in range(int(i * per), mini(ceili((i + 1) * per), wide)):
					lush = maxf(lush, m.get_pixel(u, v).g)
			_grows[j * _cells + i] = 1 if lush > 0.015 else 0


func _exit_tree() -> void:
	for r in _all:
		RenderingServer.free_rid(r)
	_all.clear()
	_live.clear()
	_spare.clear()
	_spare_flowers.clear()


func _set_amount(v: float) -> void:
	if v == amount:
		return
	amount = v
	_eye = Vector2(INF, INF)
	if _mat:
		_mat.set_shader_parameter("u_amount", v)


## Blades per square metre the shader keeps at this distance, a little more than it asks for.
static func _density(d: float) -> float:
	return MOST * minf(1.0, pow(7.0 / maxf(d - 1.0, 7.0), 1.35) * 1.12)


func follow(eye: Vector3) -> void:
	if _mat == null or land == null:
		return
	var e := Vector2(eye.x, eye.z)
	if e.distance_squared_to(_eye) < 1.0:
		return
	_eye = e
	var want := {}
	var step := pow(amount, 1.0 / 1.35)         # with less grass the simpler meshes hold enough of it sooner
	var half := land.span * 0.5
	var n := int(ceil(REACH / SIDE))
	var ci := int(floor((e.x + half) / SIDE))
	var cj := int(floor((e.y + half) / SIDE))
	for j in range(maxi(cj - n, 0), mini(cj + n + 1, _cells)):
		for i in range(maxi(ci - n, 0), mini(ci + n + 1, _cells)):
			if _grows[j * _cells + i] == 0:
				continue
			var low := Vector2(i * SIDE - half, j * SIDE - half)
			var d := e.distance_to(e.clamp(low, low + Vector2(SIDE, SIDE)))
			if d < REACH:
				want[j * _cells + i] = 2 if d > FROM[2] * step else 1 if d > FROM[1] * step else 0
	for c: int in _live.keys():
		if not want.has(c):
			var a: Array = _live[c]
			_rest(a[0], _spare)
			if a[2].is_valid():
				_rest(a[2], _spare_flowers)
			_live.erase(c)
	for c: int in want:
		var level: int = want[c]
		if not _live.has(c):
			_live[c] = [_take(_spare, _mat, c), -1, RID()]
		var a: Array = _live[c]
		if a[1] != level:
			a[1] = level
			RenderingServer.instance_set_base(a[0], _meshes[level].get_rid())
		if _flower_mat and (level < 2) != a[2].is_valid():
			if level < 2:
				a[2] = _take(_spare_flowers, _flower_mat, c)
				RenderingServer.instance_set_base(a[2], _flower_mesh.get_rid())
			else:
				_rest(a[2], _spare_flowers)
				a[2] = RID()


func _rest(r: RID, pool: Array[RID]) -> void:
	RenderingServer.instance_set_visible(r, false)
	pool.append(r)


func _take(pool: Array[RID], m: ShaderMaterial, cell: int) -> RID:
	var r: RID
	if pool.is_empty():
		r = RenderingServer.instance_create()
		RenderingServer.instance_set_scenario(r, get_world_3d().scenario)
		RenderingServer.instance_geometry_set_material_override(r, m.get_rid())
		RenderingServer.instance_geometry_set_cast_shadows_setting(r, RenderingServer.SHADOW_CASTING_SETTING_OFF)
		_all.append(r)
	else:
		r = pool.pop_back()
	var x := (cell % _cells) * SIDE - land.span * 0.5
	var z := (cell / _cells) * SIDE - land.span * 0.5
	var lo := INF
	var hi := -INF
	for q in 9:
		var y := land.y_at(x + (q % 3) * SIDE * 0.5, z + (q / 3) * SIDE * 0.5)
		lo = minf(lo, y)
		hi = maxf(hi, y)
	RenderingServer.instance_set_transform(r, Transform3D(Basis(), Vector3(x, 0, z)))
	RenderingServer.instance_set_custom_aabb(r, AABB(Vector3(-0.5, lo - 2.0, -0.5), Vector3(SIDE + 1.0, hi - lo + 5.0, SIDE + 1.0)))
	RenderingServer.instance_set_visible(r, true)
	return r


## Roots spread by a sequence whose every beginning is spread evenly too, so fewer blades are always a fair sample.
static func _blades(per_metre: float, fine: bool) -> ArrayMesh:
	var count := int(per_metre * SIDE * SIDE)
	var most := MOST * SIDE * SIDE
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var shape := [Vector2(-1, 0), Vector2(1, 0), Vector2(-1, 0.55), Vector2(1, 0.55), Vector2(0, 1)] if fine else [Vector2(-1, 0), Vector2(1, 0), Vector2(0, 1)]
	var tri := [0, 1, 2, 1, 3, 2, 2, 3, 4] if fine else [0, 1, 2]
	var k := shape.size()
	var v := PackedVector3Array()
	var uv := PackedVector2Array()
	var uv2 := PackedVector2Array()
	var col := PackedColorArray()
	var idx := PackedInt32Array()
	v.resize(count * k)
	uv.resize(count * k)
	uv2.resize(count * k)
	col.resize(count * k)
	idx.resize(count * tri.size())
	for b in count:
		var x := fposmod(0.5 + b * 0.7548776662466927, 1.0) * SIDE
		var z := fposmod(0.5 + b * 0.5698402909980532, 1.0) * SIDE
		var c := Color(rng.randf(), rng.randf(), rng.randf(), rng.randf())
		var rank := Vector2(b / most, c.a)
		for i in k:
			v[b * k + i] = Vector3(x, 0, z)
			uv[b * k + i] = shape[i]
			uv2[b * k + i] = rank
			col[b * k + i] = c
		for i in tri.size():
			idx[b * tri.size() + i] = b * k + tri[i]
	return _mesh(v, uv, uv2, col, idx)


static func _flowers(per_metre: float) -> ArrayMesh:
	var count := int(per_metre * SIDE * SIDE)
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var v := PackedVector3Array()
	var uv := PackedVector2Array()
	var uv2 := PackedVector2Array()
	var col := PackedColorArray()
	var idx := PackedInt32Array()
	for b in count:
		var at := Vector3(fposmod(0.31 + b * 0.7548776662466927, 1.0) * SIDE, 0, fposmod(0.77 + b * 0.5698402909980532, 1.0) * SIDE)
		var c := Color(rng.randf(), rng.randf(), rng.randf(), rng.randf())
		var s := v.size()
		var put := func(q: Vector2) -> void:
			v.append(at)
			uv.append(q)
			uv2.append(Vector2(float(b) / count, c.a))
			col.append(c)
		put.call(Vector2(-1, 0))
		put.call(Vector2(1, 0))
		put.call(Vector2(0, 1))
		idx.append_array([s, s + 1, s + 2])
		s = v.size()
		put.call(Vector2(0, 1.0001))
		for i in 10:       # five petals: far and near points in turn
			put.call(Vector2(-1.0 + i * 0.2, 2.0 if i % 2 == 0 else 1.42))
		for i in 10:
			idx.append_array([s, s + 1 + i, s + 1 + (i + 1) % 10])
	return _mesh(v, uv, uv2, col, idx)


static func _mesh(v: PackedVector3Array, uv: PackedVector2Array, uv2: PackedVector2Array, col: PackedColorArray, idx: PackedInt32Array) -> ArrayMesh:
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = v
	a[Mesh.ARRAY_TEX_UV] = uv
	a[Mesh.ARRAY_TEX_UV2] = uv2
	a[Mesh.ARRAY_COLOR] = col
	a[Mesh.ARRAY_INDEX] = idx
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	return m
