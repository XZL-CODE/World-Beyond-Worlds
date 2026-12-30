class_name Rings
extends Node3D
## Rings of light to pass through in order, on foot, by boat or in the air.
## Passing the first one starts the clock. After failing, the first one shines again and everything can be tried anew.

signal passed(index: int)
signal finished
signal failed

const ROUND := 72
const GLINTS := 54
const ROOM := 0.45                   ## metres of kindness round the edge

static var _mesh: ArrayMesh

var time_limit := 0.0                ## seconds for the whole course; 0 for no hurry
var time_left := 0.0
var next := 0                        ## the ring to go through now
var running := false                 ## shown and waiting to be passed

var _at: Array[Transform3D] = []
var _looks: Array[MeshInstance3D] = []
var _bright := PackedFloat32Array()
var _burst := PackedFloat32Array()   ## seconds since it was passed, -1 while it hangs
var _show := 0.0
var _radius := 2.4
var _was := Vector3.INF


## Where each ring hangs and which way it faces (its -z is the way through).
func lay(rings: Array[Transform3D], radius := 2.4) -> void:
	_empty()
	if _mesh == null:
		_mesh = _make()
	_radius = radius
	_at = rings.duplicate()
	var room := AABB(Vector3.ONE * -(radius + 3.0), Vector3.ONE * (radius + 3.0) * 2.0)
	for t in rings:
		var m := Quads.show(_mesh, "ring", room, 3)
		m.transform = t
		m.visible = false
		m.layers = World.GUIDE
		add_child(m)
		_looks.append(m)
	_bright.resize(rings.size())
	_burst.resize(rings.size())


## Shows the course, the first ring bright. Also begins it again.
func start() -> void:
	next = 0
	running = not _at.is_empty()
	time_left = time_limit
	_was = Vector3.INF
	_bright.fill(0.0)
	_burst.fill(-1.0)
	set_process(true)


## Lets the course fade away.
func clear() -> void:
	running = false


func _empty() -> void:
	for m in _looks:
		m.queue_free()
	_looks.clear()
	running = false
	_show = 0.0


func _physics_process(delta: float) -> void:
	var p := World.current.player if World.current else null
	if not running or p == null:
		return
	if time_limit > 0.0 and next > 0:
		time_left -= delta
		if time_left <= 0.0:
			_fail()
			return
	var now := p.global_position + Vector3.UP * 0.8
	if _was.is_finite() and _was.distance_to(now) < 6.0 and _through(global_transform * _at[next], _was, now):
		_pass()
	_was = now


func _through(ring: Transform3D, a: Vector3, b: Vector3) -> bool:
	var inv := ring.affine_inverse()
	a = inv * a
	b = inv * b
	if (a.z > 0.0) == (b.z > 0.0):
		return false
	var at := a.lerp(b, a.z / (a.z - b.z))
	return Vector2(at.x, at.y).length() < _radius + ROOM


func _pass() -> void:
	var i := next
	next += 1
	_burst[i] = 0.0
	Sound.note("n_glass", i, _looks[i].global_position)
	Fx.burst("light", _looks[i].global_position)
	passed.emit(i)
	if next >= _at.size():
		running = false
		finished.emit()


func _fail() -> void:
	Sound.play("ui_back")
	start()
	failed.emit()


func _process(delta: float) -> void:
	_show = move_toward(_show, 1.0 if running else 0.0, delta * 1.4)
	var left := time_left / time_limit if time_limit > 0.0 and next > 0 else 1.0
	var busy := running or _show > 0.0
	for i in _looks.size():
		var on := running and i == next
		_bright[i] = move_toward(_bright[i], 1.0 if on else 0.0, delta * 3.0)
		if _burst[i] >= 0.0:
			_burst[i] += delta / 1.5
		var burst := maxf(_burst[i], 0.0)
		busy = busy or (burst > 0.0 and burst < 1.0)
		var seen := 0.0 if i > next + 3 and _burst[i] < 0.0 else _show
		_looks[i].visible = burst < 1.0 and (seen > 0.0 or burst > 0.0)
		_looks[i].set_instance_shader_parameter("i_ring", Vector4(_bright[i], burst, left if on else 1.0, _radius * (1.0 if burst > 0.0 else lerpf(0.6, 1.0, _show))))
	set_process(busy)


static func _make() -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var v := PackedVector3Array()
	var uv := PackedVector2Array()
	var way := PackedVector2Array()
	var col := PackedColorArray()
	var idx := PackedInt32Array()
	for i in ROUND + 1:
		for j in 9:
			var a := j / 8.0 * TAU
			v.append(Vector3(cos(a), sin(a), 0))
			uv.append(Vector2(j / 8.0, 0))
			way.append(Vector2(0, float(i) / ROUND))
			col.append(Color.WHITE)
			if i < ROUND and j < 8:
				var k := i * 9 + j
				idx.append_array([k, k + 1, k + 10, k, k + 10, k + 9])
	for i in GLINTS:
		var c := Color(rng.randf(), rng.randf(), rng.randf(), rng.randf())
		var a := v.size()
		var round_at := (i + rng.randf()) / GLINTS
		for k in 4:
			v.append(Vector3.ZERO)
			uv.append(Vector2((k & 1) * 2 - 1, (k >> 1) * 2 - 1))
			way.append(Vector2(1, round_at))
			col.append(c)
		idx.append_array([a, a + 1, a + 3, a, a + 3, a + 2])
	return Quads.from_arrays(v, idx, {Mesh.ARRAY_TEX_UV: uv, Mesh.ARRAY_TEX_UV2: way, Mesh.ARRAY_COLOR: col})
