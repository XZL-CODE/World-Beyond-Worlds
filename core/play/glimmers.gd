class_name Glimmers
extends Node3D
## All the glimmers of a world, drawn as one. Each is a mote of light that drifts, comes when the traveller is near and
## sings one note higher than the last when it is taken.

signal taken(id: String, at: Vector3)

const CELL := 16.0                    ## metres of a square of the look-up
const FLYERS := 24                    ## how many can be on their way at once
const RUN := 1.8                      ## seconds in which the next one still belongs to the same climbing tune

var world: World

var _ids: PackedStringArray = []
var _at: PackedVector3Array = []
var _here: PackedByteArray = []       ## 1 while it can still be found
var _cells: Dictionary = {}           ## Vector2i -> PackedInt32Array
var _stale := false
var _wait := 0.0
var _step := 0
var _since := 10.0
var _all: MultiMesh
var _fly: MultiMesh
var _flying: Array[Flight] = []
var _idle: Array[Flight] = []

static var _mesh: ArrayMesh


## One glimmer on its way to the traveller.
class Flight:
	var index := -1
	var from := Vector3.ZERO
	var side := Vector3.ZERO
	var t := 0.0
	var secs := 0.6
	var slot := 0


func _init() -> void:
	name = "Glimmers"
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_all = _drawn()
	_fly = _drawn()
	_fly.instance_count = FLYERS
	for i in FLYERS:
		_fly.set_instance_custom_data(i, Color(0, 0, 0, 0))
		var f := Flight.new()
		f.slot = i
		_idle.append(f)


func _ready() -> void:
	Fx.prepare(self)


## One glimmer. The id must stay the same between visits.
func add(id: String, at: Vector3) -> void:
	if Game.has("glimmer", id):
		return
	var i := _ids.size()
	_ids.append(id)
	_at.append(at)
	_here.append(1)
	var c := _cell(at)
	var list: PackedInt32Array = _cells.get(c, PackedInt32Array())
	list.append(i)
	_cells[c] = list
	if not _stale:
		_stale = true
		_redraw.call_deferred()


## A trail of them: count glimmers along the points, height metres above the ground (or on the points if ground is false).
func trail(id: String, points: PackedVector3Array, count: int, height := 0.8, ground := true) -> void:
	if points.is_empty():
		return
	var length := 0.0
	for i in points.size() - 1:
		length += points[i].distance_to(points[i + 1])
	var seg := 0
	var gone := 0.0
	for n in count:
		var want := length * n / maxf(count - 1, 1)
		while seg < points.size() - 2 and gone + points[seg].distance_to(points[seg + 1]) < want:
			gone += points[seg].distance_to(points[seg + 1])
			seg += 1
		var p := points[seg]
		if seg + 1 < points.size():
			p = p.lerp(points[seg + 1], clampf((want - gone) / maxf(points[seg].distance_to(points[seg + 1]), 0.001), 0.0, 1.0))
		if ground and world:
			p.y = maxf(world.land.y_at(p.x, p.z), 0.0 if world.has_sea() else -INF) + height
		add("%s_%d" % [id, n], p)


## The one that is nearest to a place, or INF.
func nearest(at: Vector3) -> Vector3:
	var best := Vector3.INF
	for i in _ids.size():
		if _here[i] and _at[i].distance_squared_to(at) < best.distance_squared_to(at):
			best = _at[i]
	return best


## How many are left within reach of a place.
func left(at: Vector3, radius: float) -> int:
	var n := 0
	for i in _ids.size():
		if _here[i] and _at[i].distance_squared_to(at) < radius * radius:
			n += 1
	return n


func _process(delta: float) -> void:
	_since += delta
	var who := world.player if world else null
	if who == null:
		return
	_wait -= delta
	if _wait <= 0.0:
		_wait = 0.08
		_call_near(who.global_position + Vector3.UP * 0.8)
	for i in range(_flying.size() - 1, -1, -1):
		_move(_flying[i], who, delta)


## Those within the traveller's reach set out.
func _call_near(p: Vector3) -> void:
	var reach := Game.draw_reach()
	var span := ceili(reach / CELL)
	var mid := _cell(p)
	for x in range(mid.x - span, mid.x + span + 1):
		for z in range(mid.y - span, mid.y + span + 1):
			for i: int in _cells.get(Vector2i(x, z), PackedInt32Array()):
				if _here[i] and not _idle.is_empty() and _at[i].distance_squared_to(p) < reach * reach:
					_set_out(i, p)


func _set_out(i: int, to: Vector3) -> void:
	_here[i] = 0
	if i < _all.instance_count:
		_all.set_instance_custom_data(i, Color(0, 0, 0, 0))
	var f: Flight = _idle.pop_back()
	f.index = i
	f.from = _at[i]
	f.t = 0.0
	f.secs = 0.5 + 0.05 * f.from.distance_to(to) + 0.12 * _beat(i)
	var way := to - f.from
	f.side = (way.cross(Vector3.UP).normalized() * (1.0 if _beat(i) > 0.5 else -1.0) * 0.9 + Vector3.UP * 1.1) * (0.6 + 0.16 * way.length())
	_flying.append(f)


func _move(f: Flight, who: Player, delta: float) -> void:
	f.t += delta / f.secs
	var to := who.global_position + Vector3.UP * 0.95
	if f.t >= 1.0:
		_fly.set_instance_custom_data(f.slot, Color(0, 0, 0, 0))
		_flying.erase(f)
		_idle.append(f)
		_take(f.index, to)
		return
	var k := f.t * f.t * (2.2 - 1.2 * f.t)
	var p := f.from.lerp(to, k) + f.side * sin(PI * pow(f.t, 0.8)) * (1.0 - 0.4 * f.t)
	_fly.set_instance_transform(f.slot, Transform3D(Basis(), p))
	_fly.set_instance_custom_data(f.slot, Color(_beat(f.index), lerpf(1.15, 0.55, k), 1.0, 1.0 - f.t))


func _take(i: int, at: Vector3) -> void:
	_step = _step + 1 if _since < RUN else 0
	_since = 0.0
	Sound.note("n_glimmer", int(pingpong(_step, 14)), at)
	Fx.burst("light", at, {amount = 0.7, size = 0.75})
	Game.note("glimmer", _ids[i], at)
	taken.emit(_ids[i], at)


func _redraw() -> void:
	_stale = false
	_all.instance_count = _ids.size()
	for i in _ids.size():
		_all.set_instance_transform(i, Transform3D(Basis(), _at[i]))
		_all.set_instance_custom_data(i, Color(_beat(i), 1.0 if _here[i] else 0.0, _beat(i + 77), 1.0))


func _drawn() -> MultiMesh:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = _mote()
	var m := MultiMeshInstance3D.new()
	m.multimesh = mm
	m.custom_aabb = AABB(Vector3.ONE * -1000.0, Vector3.ONE * 2000.0)
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	m.layers = World.GUIDE
	add_child(m)
	return mm


static func _cell(p: Vector3) -> Vector2i:
	return Vector2i(floori(p.x / CELL), floori(p.z / CELL))


static func _beat(i: int) -> float:
	return fposmod(i * 0.618034, 1.0)


## Two crossed uses of one card: the mote, and the thread of light above it.
static func _mote() -> ArrayMesh:
	if _mesh == null:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for part in 2:
			var rows := 1 if part == 0 else 5
			for i in rows:
				for q: Vector2 in [Vector2(0, 0), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0), Vector2(0, 1), Vector2(1, 1)]:
					st.set_uv(Vector2(q.x, (q.y + i) / rows))
					st.set_uv2(Vector2(part, 0))
					st.add_vertex(Vector3(q.x, q.y, 0))
		_mesh = st.commit()
		var mat := ShaderMaterial.new()
		mat.shader = load("res://shaders/glimmer.gdshader")
		mat.render_priority = 1
		_mesh.surface_set_material(0, mat)
	return _mesh
