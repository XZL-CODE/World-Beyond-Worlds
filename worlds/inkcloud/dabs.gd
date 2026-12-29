extends Node3D
## Chains of stones in the air, each with one short dab of the brush on its back, broad and close to the next.
## They follow the fall of the way, dip under whoever steps on them, and ring; the next one calls with a soft light.

const WIDE := 2.5                     ## half its width
const LONG := 0.475                   ## half its length, as a part of the way to its neighbour
const END := 3.0                      ## half its length at either end of a chain, where it reaches for the land
const DIP := 0.16                     ## metres it gives under the feet
const DEEP: Array[float] = [0.8, 0.55, 1.2, 0.7, 0.95, 0.5, 1.35]   ## how far each rock hangs down: were they all alike, a chain would be a string of flags
const SEES := 90.0                    ## metres beyond which nothing here moves

class Stone:
	var node: Node3D
	var ink: MeshInstance3D
	var at := Vector3.ZERO
	var half := Vector2.ONE           ## across, along
	var near: Array[Stone] = []       ## before and after it
	var note := 0
	var sink := 0.0
	var lit := 0.0                    ## 1: it has been stepped on
	var call := 0.0                   ## how much it calls
	var since := 100.0                ## seconds since the feet came down on it
	var where := Vector2.ZERO         ## and where on its back

var _stones: Array[Stone] = []
var _stood: Stone
var _mat: ShaderMaterial
var _back: ArrayMesh


func _init() -> void:
	name = "Dabs"
	_mat = ShaderMaterial.new()
	_mat.shader = load("res://shaders/inkcloud_dab.gdshader")
	_back = _dab()


## One chain: the middles of its stones, first to last. props: the rocks that hang under them.
func chain(line: PackedVector3Array, props: Array[String]) -> void:
	var before: Stone
	for i in line.size():
		var on := line[mini(i + 1, line.size() - 1)] - line[maxi(i - 1, 0)]
		var s := Stone.new()
		s.at = line[i]
		s.note = i
		var reach := INF
		for k: int in [i - 1, i + 1]:
			if k >= 0 and k < line.size():
				reach = minf(reach, line[i].distance_to(line[k]) * LONG)
		s.half = Vector2(WIDE + 0.2 * sin(i * 2.3), reach)
		var ends := i == 0 or i == line.size() - 1
		_put(s, Basis.looking_at(on), props[i % props.size()], (END - reach) * (1.0 if i > 0 else -1.0) if ends else 0.0)
		if before:
			before.near.append(s)
			s.near.append(before)
		before = s
		_stones.append(s)


## more: metres it is drawn out at the end of the chain, forwards or back.
func _put(s: Stone, turn: Basis, prop: String, more: float) -> void:
	s.half.y += absf(more) * 0.5
	s.at -= turn.z * more * 0.5
	s.node = Node3D.new()
	s.node.transform = Transform3D(turn, s.at)
	add_child(s.node)
	var rock := Prop.make(prop, false)
	rock.scale = Vector3(1.0, DEEP[s.note % DEEP.size()], 1.0) * (s.half.x + s.half.y) * 0.46 / 2.3
	rock.rotation.y = s.note * 2.4
	rock.position.y = -0.10
	s.node.add_child(rock)
	s.ink = MeshInstance3D.new()
	s.ink.mesh = _back
	s.ink.material_override = _mat
	s.ink.scale = Vector3(s.half.x, 1.0, s.half.y)
	s.ink.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	s.ink.set_instance_shader_parameter("i_size", Vector3(s.half.x, s.half.y, fposmod(s.note * 0.37, 1.0)))
	s.node.add_child(s.ink)
	_show(s)
	var hull := ConvexPolygonShape3D.new()
	var points := PackedVector3Array()
	for k in 16:
		var a := k * TAU / 16.0
		# rounder than an egg, squarer than a disc: as the ink lies
		var p := Vector2(signf(cos(a)) * pow(absf(cos(a)), 0.7) * s.half.x, signf(sin(a)) * pow(absf(sin(a)), 0.7) * s.half.y)
		points.append(Vector3(p.x, 0.0, p.y))
		points.append(Vector3(p.x * 0.8, -0.5, p.y * 0.8))
	hull.points = points
	var c := CollisionShape3D.new()
	c.shape = hull
	var body := StaticBody3D.new()
	body.collision_layer = 2
	body.collision_mask = 0
	body.add_child(c)
	s.node.add_child(body)


## Whether the traveller is on the way over one of them, be it in the middle of a leap.
func on() -> bool:
	return _stood != null


## The stone p stands on, null when it is none.
func under(p: Vector3) -> Stone:
	for s in _stones:
		if s.at.distance_squared_to(p) < 16.0:
			var d := s.node.transform.affine_inverse() * p
			if absf(d.x) < s.half.x + 0.3 and absf(d.z) < s.half.y + 0.3 and absf(d.y) < 0.5:
				return s
	return null


func _physics_process(delta: float) -> void:
	var p := World.current.player if World.current else null
	if p == null:
		return
	var here := under(p.global_position) if p.is_on_floor() else null
	if here and here != _stood:
		_land(here, p.global_position)
	if here or p.is_on_floor():
		_stood = here
	for s in _stones:
		if s.at.distance_squared_to(p.global_position) > SEES * SEES:
			continue
		var calls := _stood != null and s != _stood and s.lit < 0.5 and s in _stood.near
		var was := s.sink + s.call + s.lit
		s.sink = lerpf(s.sink, float(s == here), 1.0 - exp(-delta * 5.0))
		s.call = move_toward(s.call, float(calls), delta * 1.5)
		if absf(s.sink + s.call + s.lit - was) > 0.0001:
			s.node.position.y = s.at.y - DIP * s.sink
			_show(s)
		if s.since < 6.0:
			s.since += delta
			_show(s)


func _land(s: Stone, p: Vector3) -> void:
	var d := s.node.transform.affine_inverse() * p
	s.where = Vector2(d.x, d.z)
	s.since = 0.0
	Sound.note("n_pluck", s.note % 12, s.at, -5.0 if s.lit < 0.5 else -11.0)
	if s.lit < 0.5:
		Fx.burst("ink", p, {size = 0.6, amount = 0.6})
	s.lit = 1.0


func _show(s: Stone) -> void:
	s.ink.set_instance_shader_parameter("i_step", Vector4(s.where.x, s.where.y, s.since, s.lit))
	s.ink.set_instance_shader_parameter("i_call", s.call)


## A low back of ink, two by two metres before it is stretched.
static func _dab() -> ArrayMesh:
	const N := 14
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var idx := PackedInt32Array()
	for j in N + 1:
		for i in N + 1:
			var q := Vector2(i, j) * 2.0 / N - Vector2.ONE
			var r := minf(q.length(), 1.0)
			v.append(Vector3(q.x, 0.02 - 0.10 * r * r * r * r, q.y))
			n.append(Vector3(q.x * 0.12, 1.0, q.y * 0.12).normalized())
			if i < N and j < N:
				var k := j * (N + 1) + i
				idx.append_array([k, k + 1, k + N + 1, k + 1, k + N + 2, k + N + 1])
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = v
	a[Mesh.ARRAY_NORMAL] = n
	a[Mesh.ARRAY_INDEX] = idx
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	return m
