class_name Scarf
extends MeshInstance3D
## A cloth ribbon that hangs from a point and trails in the wind: a short chain of points, moved here, drawn by its shader.
## Call pull() every frame.

const N := 12
const STEP := 1.0 / 60.0
const GROWS := 0.05                  ## metres longer with every golden thread

var length := 1.0
var splay := 0.0                     ## how far it drifts to the wearer's right, so that two tails part
var threads := 0.0: set = _weave     ## golden threads near the end; a part of one is a thread that is just being woven in
var pts := PackedVector3Array()
var _old := PackedVector3Array()
var _phase := 0.0
var _time := 0.0
var _left := 0.0
var _anchor := Vector3.INF
var _hung := PackedVector3Array()    ## the points seen from where it is tied, after the last step and after the one before
var _hung_was := PackedVector3Array()
var _shown := PackedVector3Array()   ## what is drawn: between those two, or the ends would halt and jump when pictures come faster than steps
var _beat := 1.0                     ## changes with every picture, see the shader
var _mat := ShaderMaterial.new()
var _bare := 1.0                     ## its length without any thread
var _wide := 0.12

static var _strip: ArrayMesh


func _init(len_ := 1.0, width := 0.12, color := 0xC8321E, phase := 0.0, splay_ := 0.0) -> void:
	length = len_
	_bare = len_
	_wide = width
	splay = splay_
	_phase = phase
	top_level = true
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	if _strip == null:
		_strip = _make_strip()
	mesh = _strip
	_mat.shader = load("res://shaders/figure_scarf.gdshader")
	_mat.set_shader_parameter("u_color", Color.hex((color << 8) | 0xFF))
	material_override = _mat
	_weave(0.0)
	pts.resize(N)
	_old.resize(N)


func dye(c: Color) -> void:
	_mat.set_shader_parameter("u_color", c)


func _weave(n: float) -> void:
	threads = clampf(n, 0.0, 18.0)
	length = _bare + GROWS * threads
	_mat.set_shader_parameter("u_size", Vector4(_wide, length, _phase, 0.5))
	_mat.set_shader_parameter("u_threads", threads)
	custom_aabb = AABB(Vector3.ONE * -length * 1.2, Vector3.ONE * length * 2.4)


static func _make_strip() -> ArrayMesh:
	const ALONG := 30
	const ACROSS := 4
	var v := PackedVector3Array()
	var uv := PackedVector2Array()
	var idx := PackedInt32Array()
	for i in ALONG + 1:
		for j in ACROSS + 1:
			v.append(Vector3.ZERO)
			uv.append(Vector2(float(j) / ACROSS - 0.5, float(i) / ALONG))
	for i in ALONG:
		for j in ACROSS:
			var a := i * (ACROSS + 1) + j
			idx.append_array([a, a + 1, a + ACROSS + 1, a + 1, a + ACROSS + 2, a + ACROSS + 1])
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = v
	a[Mesh.ARRAY_TEX_UV] = uv
	a[Mesh.ARRAY_INDEX] = idx
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	return m


## Everything in the world: where it is tied, the way it leaves the knot, the wearer's right, the wind in metres per second,
## and the body it lies on (origin at the waist, y up the back) with a floor under it.
func pull(anchor: Vector3, away: Vector3, right: Vector3, wind: Vector3, body: Transform3D, size: float, floor_y: float, delta: float, bowl := 0.0) -> void:
	var seg := length * size / (N - 1)
	if _anchor == Vector3.INF or anchor.distance_squared_to(_anchor) > 9.0:
		for i in N:
			pts[i] = anchor + (away * 0.3 + Vector3.DOWN).normalized() * seg * i
		_old = pts.duplicate()
		_anchor = anchor
		_shown = pts.duplicate()
		_hang(anchor)
		_hung_was = _hung
	_left = minf(_left + delta, STEP * 4.0)
	var from := _anchor
	var steps := int(_left / STEP)
	for s in steps:
		_left -= STEP
		_time += STEP
		# where wearer and knot were when this step was due, some time since the last picture
		var tied := from.lerp(anchor, clampf(1.0 - _left / delta, 0.0, 1.0))
		var there := Transform3D(body.basis, body.origin + tied - anchor)
		_step(tied, away, right, wind, there, there.affine_inverse(), seg, floor_y, size, bowl)
		_hung_was = _hung
		_hang(tied)
	_anchor = anchor
	pts[0] = anchor
	_mat.set_shader_parameter("u_was", _shown.duplicate())
	for i in N:
		_shown[i] = anchor + _hung_was[i].lerp(_hung[i], _left / STEP)
	_beat = 2.02 - _beat
	global_transform = Transform3D(Basis.from_scale(Vector3(_beat, 1.0, 1.0)), anchor)
	_mat.set_shader_parameter("u_beat", _beat)
	_mat.set_shader_parameter("u_pts", _shown)
	_mat.set_shader_parameter("u_side", right)


func _hang(tied: Vector3) -> void:
	_hung = pts.duplicate()
	for i in N:
		_hung[i] -= tied


func _step(anchor: Vector3, away: Vector3, right: Vector3, wind: Vector3, body: Transform3D, inv: Transform3D, seg: float, floor_y: float, size: float, bowl: float) -> void:
	var up := body.basis.y.normalized()
	for i in range(1, N):
		var p := pts[i]
		var v := (p - _old[i]) / STEP
		var t := float(i) / N
		# the air drags the cloth along; it flaps across its flow
		var air := wind - v
		var gale := minf(air.length(), 12.0)
		var wave := sin(_time * (3.0 + gale * 1.1) - t * 6.5 + _phase)
		var roll := sin(_time * (2.1 + gale * 0.6) - t * 4.0 + _phase * 2.3)
		var a := Vector3(0, -7.0, 0) + air * (1.25 + 0.17 * gale)
		a += (right * (roll * 0.9 + splay) + up * (wave * 1.2 + 0.4)) * gale * (0.35 + t)
		_old[i] = p
		pts[i] = p + (v * 0.985 + a * STEP) * STEP
	pts[0] = anchor
	for k in 3:
		var back := anchor + away * seg
		pts[1] = pts[1].lerp(back, 0.35)
		for i in range(1, N):
			var d := pts[i] - pts[i - 1]
			var e := d.length()
			if e > 1e-5:
				d *= (e - seg) / e
				if i == 1:
					pts[i] -= d
				else:
					pts[i] -= d * 0.5
					pts[i - 1] += d * 0.5
		pts[0] = anchor
	for i in range(1, N):
		# keep it off the back
		var q := inv * pts[i]
		if q.y > -0.6 and q.y < 0.30:
			var thick := (0.215 + 0.20 * clampf(-q.y / 0.55, 0.0, 1.0) - 0.05 * smoothstep(0.16, 0.30, q.y))
			var r := Vector2(q.x, q.z).length()
			if r < thick:
				var k := thick / maxf(r, 0.01)
				pts[i] = body * Vector3(q.x * k, q.y, q.z * k if absf(q.z) > 0.02 else 0.05)
		var low := floor_y + 0.02 * size
		if bowl > 0.0:
			low += bowl * pow(maxf(Vector2(pts[i].x - body.origin.x, pts[i].z - body.origin.z).length() - 0.45, 0.0), 2.0)
		if pts[i].y < low:
			pts[i].y = low
			_old[i] = _old[i].lerp(pts[i], 0.5)
