extends Node3D
## Draws a scatter list that is too long for one instance each: thousands of culms, hedges and crowns.
## The land is cut into blocks, each block into small cells. A cell is one MultiMesh per variant and level of detail;
## a block far from the eye is drawn as a whole in its simplest level. Bodies are shared by a cell too.

const BLOCK := 128.0

var _meshes: Array[RID] = []
var _drawn: Array[RID] = []
var _bodies: Array[RID] = []
var _keep: Array[Resource] = []
var _blocks: Array[Dictionary] = []     # {at, far (metres), whole: Array[RID], parts: Array[RID], is_far}
var _dressed: Dictionary = {}           # mesh of a prop -> the same with a crowd's materials
var _eye := Vector3.INF
var _small := false
var _plants: Array[RID] = []
var _ranges := PackedVector4Array()     # normal near and far, then near and far for a smaller 3D picture


func _exit_tree() -> void:
	for r in _drawn + _meshes:
		RenderingServer.free_rid(r)
	for b in _bodies:
		PhysicsServer3D.free_rid(b)
	_meshes.clear()
	_drawn.clear()
	_bodies.clear()
	_keep.clear()
	_blocks.clear()
	_dressed.clear()
	_plants.clear()
	_ranges.clear()


## cell: metres across the small squares; the finest level is drawn a little further than it asks for by that much.
## kinds: how many variants one cell may mix; neighbours differ, and each kind costs a draw.
## solid: a radius for trunks (cylinder), 0 for the prop's own shapes, -1 for nothing to bump into.
## A shadow is thrown by a shape one step simpler than the one that is seen (up to four shadow maps draw it again), and by none finer
## than level caster: nobody counts the leaves of a shadow.
func add(land: LandData, list: String, props: Array, reach := 1200.0, solid := -1.0, shadows := true, cell := 32.0, kinds := 1, caster := 0) -> void:
	var a: PackedFloat32Array = land.lists.get(list, PackedFloat32Array())
	var data: Array[PropData] = []
	for p: String in props:
		data.append(PropData.of(p))
		_keep.append(data[-1])
	var last := data[0].levels.size() - 1
	var foliage := list in ["bamboo", "tree", "willow"] and Quality.supports_metal_high()
	var switch := maxf(data[0].from[last], 90.0) + cell
	var blocks := {}
	for k in range(0, a.size(), 8):
		var t := LandData.row(a, k)
		var b := Vector2i((Vector2(t.origin.x, t.origin.z) / BLOCK).floor())
		var c := Vector2i((Vector2(t.origin.x, t.origin.z) / cell).floor())
		var v := (int(a[k + 7]) % kinds + absi(c.x * 7 + c.y * 3) * kinds) % data.size()
		if not blocks.has(b):
			blocks[b] = {}
		if not blocks[b].has(c):
			blocks[b][c] = {}
		if not blocks[b][c].has(v):
			blocks[b][c][v] = [] as Array[Transform3D]
		blocks[b][c][v].append(t)
	for b: Vector2i in blocks:
		var box := AABB()
		var whole := {}
		var parts: Array[RID] = []
		for c: Vector2i in blocks[b]:
			var body := RID() if solid < 0.0 else _body()
			for v: int in blocks[b][c]:
				var ts: Array[Transform3D] = blocks[b][c][v]
				var d := data[v]
				for level in d.levels.size():
					var far := d.from[level + 1] + cell * 0.35 if level < last else maxf(reach, switch * 2.0)
					var near := 0.0 if level == 0 else d.from[level] + cell * 0.35
					var throws := shadows and near < 90.0
					var by := mini(maxi(level + 1, caster), last)
					far = minf(far, reach)
					parts.append(_draw(d, level, ts, near, far, throws and by == level))
					if foliage and level > 0:
						# The finest branches and the distance to the last tree stay the same.
						var start := _handover(near) if level > 1 else near
						var end := _handover(far) if level < last else far
						_remember(parts[-1], near, far, start, end)
					if throws and by > level:
						parts.append(_draw(d, by, ts, near, far, true))
						RenderingServer.instance_geometry_set_cast_shadows_setting(
							parts[-1], RenderingServer.SHADOW_CASTING_SETTING_SHADOWS_ONLY
						)
						# Bamboo has two shadow shapes. Move their common boundary together.
						if foliage and list == "bamboo":
							if level == 1:
								_remember(parts[-1], near, far, near, far * 0.5)
							elif level == 2:
								_remember(parts[-1], near, far, near * 0.5, far)
				if solid >= 0.0:
					for t in ts:
						_shape(body, d, t, solid)
				for t in ts:
					box = AABB(t.origin, Vector3.ONE) if box.size == Vector3.ZERO else box.expand(t.origin)
				if not whole.has(v):
					whole[v] = [] as Array[Transform3D]
				whole[v].append_array(ts)
		var all: Array[RID] = []
		if reach > switch:
			for v: int in whole:
				all.append(_draw(data[v], last, whole[v], 0.0, reach + BLOCK, false))
				RenderingServer.instance_set_visible(all[-1], false)
			_blocks.append({box = box, far = switch, whole = all, parts = parts, is_far = false})


## At half resolution the thin leaves cover less than a pixel well before the usual
## change to broader leaves. Keep the first 54 metres intact even in the heaviest view.
static func _handover(distance: float) -> float:
	return minf(distance, maxf(54.0, distance * 0.5))


func _remember(r: RID, near: float, far: float, start: float, end: float) -> void:
	if near != start or far != end:
		_plants.append(r)
		_ranges.append(Vector4(near, far, start, end))


func _fit_leaves() -> void:
	var window := get_window()
	var small := (
		Quality.high_view(window)
		and window.scaling_3d_scale < 0.99
		and window.size.y * window.scaling_3d_scale < (1050.0 if _small else 960.0)
	)
	if small == _small:
		return
	_small = small
	for i in _plants.size():
		var r := _ranges[i]
		_range(_plants[i], r.z if small else r.x, r.w if small else r.y)


## A change of resolution can happen while the eye is still.
func follow(eye: Vector3) -> void:
	if not _plants.is_empty():
		_fit_leaves()
	if eye.distance_squared_to(_eye) < 4.0:
		return
	_eye = eye
	for b in _blocks:
		var box: AABB = b.box
		var is_far: bool = eye.distance_to(eye.clamp(box.position, box.end)) > b.far
		if is_far == b.is_far:
			continue
		b.is_far = is_far
		for r: RID in b.whole:
			RenderingServer.instance_set_visible(r, is_far)
		for r: RID in b.parts:
			RenderingServer.instance_set_visible(r, not is_far)


func _draw(d: PropData, level: int, ts: Array[Transform3D], near: float, far: float, shadows: bool) -> RID:
	var rs := RenderingServer
	var m := rs.multimesh_create()
	rs.multimesh_set_mesh(m, _dress(d, level).get_rid())
	rs.multimesh_allocate_data(m, ts.size(), RenderingServer.MULTIMESH_TRANSFORM_3D)
	var mid := Vector3.ZERO
	for t in ts:
		mid += t.origin / ts.size()
	var f := PackedFloat32Array()
	f.resize(ts.size() * 12)
	var k := 0
	for t in ts:
		for q in 3:
			f[k] = t.basis.x[q]
			f[k + 1] = t.basis.y[q]
			f[k + 2] = t.basis.z[q]
			f[k + 3] = t.origin[q] - mid[q]
			k += 4
	rs.multimesh_set_buffer(m, f)
	var r := rs.instance_create2(m, get_world_3d().scenario)
	rs.instance_set_transform(r, Transform3D(Basis(), mid))
	_range(r, near, far)
	if not shadows:
		rs.instance_geometry_set_cast_shadows_setting(r, RenderingServer.SHADOW_CASTING_SETTING_OFF)
	_meshes.append(m)
	_drawn.append(r)
	return r


func _range(r: RID, near: float, far: float) -> void:
	RenderingServer.instance_geometry_set_visibility_range(
		r, near, far, 0.0 if near == 0.0 else 1.0, 1.0, RenderingServer.VISIBILITY_RANGE_FADE_DISABLED
	)


func _dress(d: PropData, level: int) -> ArrayMesh:
	var from := d.levels[level]
	if not _dressed.has(from):
		var m: ArrayMesh = from.duplicate()
		for i in m.get_surface_count():
			m.surface_set_material(i, Mats.of("crowd_" + Mats.near(d.kinds[level][i], level)))
		_dressed[from] = m
	return _dressed[from]


func _body() -> RID:
	var b := PhysicsServer3D.body_create()
	PhysicsServer3D.body_set_mode(b, PhysicsServer3D.BODY_MODE_STATIC)
	PhysicsServer3D.body_set_space(b, get_world_3d().space)
	PhysicsServer3D.body_set_collision_layer(b, 2)
	PhysicsServer3D.body_set_collision_mask(b, 0)
	_bodies.append(b)
	return b


func _shape(body: RID, d: PropData, t: Transform3D, solid: float) -> void:
	if solid == 0.0:
		for i in d.shapes.size():
			PhysicsServer3D.body_add_shape(body, d.shapes[i].get_rid(), t * d.shape_at[i])
		return
	var size := t.basis.get_scale().x
	var c := CylinderShape3D.new()
	c.radius = solid * size
	c.height = 6.0 * size
	_keep.append(c)
	PhysicsServer3D.body_add_shape(body, c.get_rid(), Transform3D(Basis(), t.origin + Vector3(0, 2.6 * size, 0)))
