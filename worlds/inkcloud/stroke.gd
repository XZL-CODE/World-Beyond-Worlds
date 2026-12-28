class_name InkStroke
extends Node3D
## One brush stroke through the air that paints itself on ahead of whoever steps onto its wet end, and dries behind them.
##   var s := InkStroke.new();  add_child(s);  s.draw([...], [40.0, 43.0], brush)      points, where the brush lifts, the brush that paints
##   s.ready_to_run = true;  await s.crossed                                           then it stays
## The whole ribbon is made at once; the shader shows what lies between its tail and its head.

signal begun
signal crossed
signal lost

enum Is {WAITING, WET, DRYING, SET}

const EVERY := 0.5                    ## metres between two rows of the ribbon
const HALF := 1.75                    ## half its width as it is seen
const PIECE := 1.5                    ## metres of one solid piece
const LEAD := 6.5                     ## metres the wet tip likes to be ahead
const DRIES := 4.2                    ## seconds until it lets go
const POOL := 2.6                     ## metres that lie there wet and wait

var state := Is.WAITING
var ready_to_run := false             ## the ink can flow
var by_itself := 0.0                  ## metres a second when it runs without a runner
var long := 0.0
var head := 0.0
var tail := -20.0
var brush: Node3D

var _at := PackedVector3Array()       ## its middle, every EVERY metres
var _mat: ShaderMaterial
var _body: StaticBody3D
var _pieces: Array[Vector2] = []      ## from, to
var _firm := PackedByteArray()
var _gap := PackedByteArray()         ## where the brush was lifted: firm only once the stroke stays
var _lifts := PackedFloat32Array()
var _was := PackedFloat32Array()      ## where the tip was, ten times a second, a ring
var _tick := 0.0
var _turn := 0
var _me := 0.0                        ## how far the runner is
var _astray := 0.0
var _sang := 0
var _drip := 0.0
var _set := 0.0


## lifts: from, to, from, to: at most two.
func draw(points: Array[Vector3], lifts := PackedFloat32Array(), with: Node3D = null, seed_ := 0.0) -> void:
	brush = with
	_lifts = lifts
	var c := Warden.path(points, 0.62)
	c.bake_interval = 0.25
	long = c.get_baked_length()
	for i in int(long / EVERY) + 1:
		_at.append(c.sample_baked(i * EVERY, true))
	_mat = ShaderMaterial.new()
	_mat.shader = load("res://shaders/inkcloud_story_stroke.gdshader")
	_mat.set_shader_parameter("u_seed", seed_)
	_mat.set_shader_parameter("u_lifts", Vector4(lifts[0] if lifts.size() > 1 else -1.0, lifts[1] if lifts.size() > 1 else -1.0, lifts[2] if lifts.size() > 3 else -1.0, lifts[3] if lifts.size() > 3 else -1.0))
	var m := MeshInstance3D.new()
	m.mesh = _ribbon(seed_)
	m.material_override = _mat
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	m.custom_aabb = m.mesh.get_aabb().grow(8.0)
	add_child(m)
	_make_solid()
	_was.resize(int(DRIES * 10.0))
	rest()


## Back to a pool of wet ink at its beginning.
func rest() -> void:
	state = Is.WAITING
	head = POOL
	tail = -20.0
	_me = 0.0
	_astray = 0.0
	_sang = 0
	_was.fill(-20.0)
	_show()
	place_brush(0.0)


## It is there for good. quiet: it was painted before this visit.
func stay(quiet := false) -> void:
	state = Is.SET
	if quiet:
		head = long + 2.0
		tail = -20.0
		_set = 1.0
	_show()


## Something runs along it without anybody on it.
func run(pace: float) -> void:
	by_itself = pace
	_begin()


## For someone who has fallen off it twice: the brush no longer lifts, and the ink stays wet longer.
func ease() -> void:
	_lifts.clear()
	_gap.fill(0)
	_mat.set_shader_parameter("u_lifts", Vector4(-1, -1, -1, -1))
	_was.resize(int(DRIES * 16.0))
	_was.fill(-20.0)


## Dries from its beginning to its end and falls.
func fall() -> void:
	state = Is.DRYING
	_set = 0.0


## The middle of the stroke, metres from its beginning.
func point(s: float) -> Vector3:
	var k := clampf(s / EVERY, 0.0, _at.size() - 1.001)
	return _at[int(k)].lerp(_at[int(k) + 1], k - int(k))


## All of it, for the wisp.
func line() -> PackedVector3Array:
	var out := PackedVector3Array()
	for i in range(0, _at.size(), 4):
		out.append(_at[i])
	out.append(_at[_at.size() - 1])
	return out


## How far the next place is where one has to jump; INF when there is none ahead.
func to_lift(p: Vector3) -> float:
	var s := _along(p)
	for i in range(0, _lifts.size(), 2):
		if _lifts[i] > s - 0.3:
			return _lifts[i] - s
	return INF


func _begin() -> void:
	state = Is.WET
	_sang = 0
	Sound.play("splash", point(head), -5.0, 0.8)
	begun.emit()


func _physics_process(delta: float) -> void:
	var p := World.current.player if World.current else null
	match state:
		Is.WAITING:
			if ready_to_run and p and p.mode in [Player.Mode.WALK, Player.Mode.DASH] and p.velocity.dot((point(3.0) - point(0.0)).normalized()) > 1.2 and _off(p.global_position, 0.0, POOL) < 1.7:
				_begin()
		Is.WET:
			_flow(p, delta)
		Is.DRYING:
			tail = move_toward(maxf(tail, -2.0), head + 8.0, delta * maxf(18.0, long * 0.5))
			_show()
			if tail >= head + 8.0:
				rest()
				if by_itself > 0.0:
					ready_to_run = false
					hide()
		Is.SET:
			if _set < 1.0 or head < long + 2.0 or tail > -20.0:
				head = minf(long + 2.0, head + delta * 14.0)
				tail = maxf(-20.0, tail - delta * long * 0.6)
				_set = minf(1.0, _set + delta / 2.5)
				_show()


func _flow(p: Player, delta: float) -> void:
	var pace := by_itself
	if pace <= 0.0 and p:
		var s := _along(p.global_position)
		var off := p.global_position - point(s)
		_me = maxf(_me, s)
		if Vector2(off.x, off.z).length() > 6.0 or off.y < -4.0 or p.mode == Player.Mode.RIDE:
			_astray += delta
		else:
			_astray = 0.0
		if _astray > 0.4:
			state = Is.DRYING
			by_itself = 0.0
			lost.emit()
			return
		pace = clampf(p.velocity.length() + (s + LEAD - head) * 2.4, 1.6, 15.0) * smoothstep(LEAD + 9.0, LEAD + 4.0, head - s)
	head = minf(long + 2.0, head + pace * delta)
	_tick += delta
	if _tick > 0.1:
		_tick -= 0.1
		_was[_turn] = head
		_turn = (_turn + 1) % _was.size()
	if by_itself <= 0.0:
		tail = maxf(tail, minf(_was[_turn] - 1.0, long - 4.0))
	_show()
	_sing(delta)
	if by_itself > 0.0 and head >= long + 2.0 or by_itself <= 0.0 and _me > long - 1.6 and p and p.is_on_floor():
		stay()
		crossed.emit()


## Every few metres of ink are a note higher, and it drips.
func _sing(delta: float) -> void:
	var tip := point(head)
	if head < long:
		Sound.loop("boat_water", 0.9, self)
		if int(head / 5.0) > _sang:
			_sang = int(head / 5.0)
			Sound.note("n_pluck", _sang % 12, tip, -4.0)
		_drip -= delta
		if _drip < 0.0:
			_drip = 0.22
			Fx.burst("ink", tip + Vector3(randf_range(-1.4, 1.4), 0.1, randf_range(-1.4, 1.4)), {size = randf_range(0.35, 0.8), amount = 0.5})
	else:
		Sound.loop("boat_water", 0.0, self)
	place_brush(delta)


func _exit_tree() -> void:
	Sound.loop("boat_water", 0.0, self)


func _show() -> void:
	_mat.set_shader_parameter("u_head", head)
	_mat.set_shader_parameter("u_tail", tail)
	_mat.set_shader_parameter("u_set", _set)
	for i in _pieces.size():
		var firm := _pieces[i].x < head - 0.2 and _pieces[i].y > tail - 0.5 and (_gap[i] == 0 or _set >= 1.0)
		if firm != bool(_firm[i]):
			_firm[i] = int(firm)
			PhysicsServer3D.body_set_shape_disabled(_body.get_rid(), i, not firm)


## The great brush stands on the wet tip, leans the way it goes and sways into the turns.
func place_brush(delta: float) -> void:
	if brush == null or state == Is.SET:
		return
	var s := minf(head, long - 0.3)
	var way := point(s + 1.0) - point(s - 1.0)
	way.y = 0.0
	way = way.normalized()
	var side := way.cross(Vector3.UP)
	var lifted := 0.0
	for i in range(0, _lifts.size(), 2):
		lifted = maxf(lifted, smoothstep(_lifts[i] - 0.8, _lifts[i] + 0.8, s) * smoothstep(_lifts[i + 1] + 0.8, _lifts[i + 1] - 0.8, s))
	var beat := Time.get_ticks_msec() * 0.001
	var busy := 1.0 if state == Is.WET else 0.35
	var up := (Vector3.UP + way * (0.30 * busy + 0.08) + side * 0.16 * sin(beat * 2.6) * busy + side * 0.24).normalized()
	var right := up.cross(-way).normalized()
	var to := Transform3D(Basis(right, up, right.cross(up)).scaled(Vector3.ONE * float(brush.get_meta("size", 2.0))),
			point(s) + way * 0.35 + Vector3.UP * (lifted * 1.6 + 0.05 + 0.05 * sin(beat * 5.0) * busy))
	brush.global_transform = to if delta <= 0.0 else brush.global_transform.interpolate_with(to, 1.0 - exp(-delta * 9.0))


## The place on the line nearest to p, looked for near where the runner was last.
func _along(p: Vector3) -> float:
	var best := _me
	var near := INF
	for i in range(maxi(0, int(_me / EVERY) - 8), mini(_at.size(), int(_me / EVERY) + 24)):
		var d := p.distance_squared_to(_at[i])
		if d < near:
			near = d
			best = i * EVERY
	return best


## How far p is from the part between these two places.
func _off(p: Vector3, from: float, to: float) -> float:
	var near := INF
	for i in range(int(from / EVERY), int(to / EVERY) + 1):
		near = minf(near, p.distance_to(_at[i]))
	return near


## ------------------------------------------------------------------ making it

## Pressed down at the beginning, lighter in the middle, swept out at the end.
func _width(s: float) -> float:
	return HALF * (0.86 + 0.24 * exp(-pow((s - 1.6) / 2.2, 2.0)) + 0.07 * sin(s * 0.55) + 0.05 * sin(s * 1.7 + 1.0)) * lerpf(0.72, 1.0, smoothstep(0.0, 4.0, long - s))


func _ribbon(seed_: float) -> ArrayMesh:
	const ACROSS := 8
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var uv := PackedVector2Array()
	var uv2 := PackedVector2Array()
	var idx := PackedInt32Array()
	for below in 2:
		var first := v.size()
		for i in _at.size():
			var s := i * EVERY
			var way := _at[mini(i + 1, _at.size() - 1)] - _at[maxi(i - 1, 0)]
			var side := way.cross(Vector3.UP).normalized()
			var up := side.cross(way).normalized()
			for k in ACROSS + 1:
				var a := k * 2.0 / ACROSS - 1.0
				var thick := 0.14 * (1.0 - a * a) + 0.02 * sin(a * 9.0 + s * 0.4 + seed_)
				v.append(_at[i] + side * a * _width(s) + up * (0.03 + (thick * 0.25 if below == 0 else -0.05 - thick)))
				n.append(up if below == 0 else -up)
				uv.append(Vector2(s, a))
				uv2.append(Vector2(below, long))
		for i in _at.size() - 1:
			for k in ACROSS:
				var q := first + i * (ACROSS + 1) + k
				idx.append_array([q, q + 1, q + ACROSS + 1, q + 1, q + ACROSS + 2, q + ACROSS + 1])
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = v
	a[Mesh.ARRAY_NORMAL] = n
	a[Mesh.ARRAY_TEX_UV] = uv
	a[Mesh.ARRAY_TEX_UV2] = uv2
	a[Mesh.ARRAY_INDEX] = idx
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	return m


func _make_solid() -> void:
	_body = StaticBody3D.new()
	_body.collision_layer = 2
	_body.collision_mask = 0
	add_child(_body)
	var s := 0.0
	while s < long - 0.05:
		var to := minf(s + PIECE, long)
		var free := true
		for i in range(0, _lifts.size(), 2):
			free = free and (to <= _lifts[i] + 0.6 or s >= _lifts[i + 1] - 0.6)
		var way := point(to) - point(s)
		var shape := BoxShape3D.new()
		shape.size = Vector3(2.9, 0.3, way.length() + 0.35)
		var c := CollisionShape3D.new()
		c.shape = shape
		var b := Basis.looking_at(way)
		c.transform = Transform3D(b, (point(s) + point(to)) * 0.5 - b.y * 0.13)
		_body.add_child(c)
		_pieces.append(Vector2(s, to))
		_gap.append(int(not free))
		_firm.append(1)
		s = to
