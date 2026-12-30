extends Passer
## The caravan of the Sandfall crosses the desert on which this valley stands in its tray: Tuoling with a lantern on his staff and three
## camels on one rope. The rim hides their feet. From the lake one sees heads and humps go by above it, from high up all of them.

## How he looks, here and at home: World 3 takes it from this small file, or its whole story would have to be read for the sake of one man.
const LOOK := {robe = 0x5B4A3C, under = 0xD9CBB0, trim = 0xB08D4C, hat = "scarf", hat_col = 0xCFC0A2, beard = 0.34, age = 0.75, wrinkles = true, brows = "thick", eyes = "narrow", vest = 0x46566B, sash = 0x8A5A3A, girth = 1.1, size = 1.05}
const HEAD := Vector3(0, 0, -4.9)     ## where he walks, in metres of their own world from the middle of the caravan
const CAMELS := [[-1.7, 1.0, 0.0], [2.2, 0.94, 0.37], [5.2, 0.70, 0.71]]      ## of each: how far behind the middle, how large, what part of a stride ahead
const WHOLE := 350.0                  ## so large that from high up all four are in sight at once
const OVER_HILLS := 480.0             ## and so large that from the lake more than the humps stands above the hills
const STEP := 0.52                    ## metres a foot goes forward and back from where it stands
const DOWN := 0.60                    ## the part of a stride for which it is on the ground
const JOINTS := [[Vector2(-0.60, 1.25), Vector2(-0.625, 0.68), Vector2(-0.62, 0.10)], [Vector2(0.62, 1.30), Vector2(0.82, 0.64), Vector2(0.72, 0.10)]]      ## z, y of hip, knee and foot, as in giant_walker.gdshader
const NECK := Vector3(0, 1.36, -0.75)
const GRIP := Vector3(0.31, 0.98, -0.20)
const STAFF := 2.35

var _on: Array[ShaderMaterial] = []   # where their shadows fall
var _skin: ShaderMaterial
var _camels: Array[Dictionary] = []
var _who: Figure
var _man: MeshInstance3D
var _staff := Node3D.new()
var _light := Node3D.new()
var _ropes: Array[MeshInstance3D] = []
var _gone := 0.0                      ## metres of their own world they have walked


func _init(w: World, sands: float, on: Array[ShaderMaterial]) -> void:
	super(w)
	level = -sands
	near = 2100.0                         # behind the columns, the arch and the stone head
	lost = Vector2(2800, 3500)
	air = 0.22
	patience = 90.0
	grow(WHOLE)
	_on = on


## How many times larger than life they are this time, and what follows from that.
func grow(to: float) -> void:
	size = to
	pace = to * 0.25
	half = 3400.0 + to * 5.2
	front = to * 2.6                      # the head of the first camel: of him the hills leave little more than the lantern
	told = 1600.0 + front


func come(look: float) -> void:
	grow(WHOLE if world.player.global_position.y > 60.0 else OVER_HILLS)
	super(look)


## Not before one is over the lake, in the ferry or some other way: where the ferry lies the pillars hide nearly all of them.
func _may_come() -> bool:
	return super() and (Game.has("story", "celadon.crossed") or world.player.global_position.z < 0.0)


func build() -> void:
	_skin = _material()
	_who = person(LOOK.merged({fine = true}))
	_who.speed = 1.15
	_who.holds[1] = GRIP
	_who.holds[0] = Vector3(-0.25, 0.90, 0.10)
	_man = _dress(body(_who, giant), _skin)
	_man.position = HEAD
	giant.add_child(_staff)
	_dress(shape(_rod([Vector3(0, -GRIP.y, 0), Vector3(0.01, -0.2, 0), Vector3(0, 0.6, 0.01), Vector3(0, STAFF - GRIP.y - 0.10, 0), Vector3(0, STAFF - GRIP.y, -0.07), Vector3(0, STAFF - GRIP.y - 0.02, -0.17)], 0.021, 0x5E4630), _staff), _skin)
	_light.position = Vector3(0, STAFF - GRIP.y - 0.03, -0.17)
	_staff.add_child(_light)
	var lantern := PropData.of("hand_lantern")
	var l := _dress(shape(lantern.levels[0], _light, 4.0), _skin)
	l.position.y = -lantern.bounds.end.y
	lamp(Vector3(0, -lantern.bounds.size.y * 0.55, 0), _light, 420.0)
	for c: Array in CAMELS:
		var young: bool = c[1] < 0.8
		var trunk := PropData.of("camel_young" if young else "camel")
		var m := _material()
		m.set_shader_parameter("u_camel", 1.0)
		m.set_shader_parameter("u_young", 1.0 if young else 0.0)
		var on := Node3D.new()
		giant.add_child(on)
		_dress(shape(trunk.levels[0], on), m)
		var one := {on = on, mat = m, z = c[0], size = c[1], ahead = c[2], young = young, head = Node3D.new(), tail = Node3D.new(), bell = Node3D.new(), neck = trunk.marks.neck.origin, hung = trunk.marks.bell.origin}
		for part: String in ["head", "tail"]:
			on.add_child(one[part])
			_dress(shape(PropData.of("camel_" + part).levels[0], one[part]), _skin)
		one.tail.position = trunk.marks.tail.origin
		if young:
			one.head.scale = Vector3.ONE * 1.18
		on.add_child(one.bell)
		_dress(shape(PropData.of("camel_bell").levels[0], one.bell), _skin).scale = Vector3.ONE * 1.3
		_camels.append(one)
		var sag := []
		for i in 9:
			sag.append(Vector3(0, -0.22 * sin(PI * i / 8.0), i / 8.0))
		_ropes.append(_dress(shape(_rod(sag, 0.014, 0x6B4A34), giant), _skin))


func pose(delta: float) -> void:
	giant.transform = place()
	_gone += pace * delta / size
	_who.advance(minf(delta, 0.1) * pace / size / _who.speed)       # in every picture: the lantern on his staff goes by his steps
	var swing := sin(_who.phase * TAU)
	_staff.transform = Transform3D(Basis.from_euler(Vector3(0.05 + 0.05 * swing, 0, 0.03)), HEAD + GRIP + Vector3(0, 0.03 + 0.03 * swing, 0))
	_light.basis = _staff.basis.inverse() * Basis.from_euler(Vector3(0.10 * sin(_who.phase * TAU - 1.1), 0, 0.05 * swing))
	var from := HEAD + Vector3(-0.25, 0.90, 0.10)
	var shadows := PackedVector4Array([_foot(_man, 1.0)])
	for i in _camels.size():
		var c := _camels[i]
		_walk(c)
		_tie(_ropes[i], from, c.on.transform * (c.head.transform * Vector3(0, -0.10, -0.42)))
		from = c.on.transform * Vector3(0, 1.50, 0.86)
		shadows.append(_foot(c.on, c.size))
	for m in _on:
		m.set_shader_parameter("u_walkers", shadows)


func go_away() -> void:
	super()
	for m in _on:
		m.set_shader_parameter("u_walkers", PackedVector4Array([Vector4.ZERO, Vector4.ZERO, Vector4.ZERO, Vector4.ZERO]))


## A camel paces: both legs of one side go forward together, and it rocks from side to side over them like a boat.
func _walk(c: Dictionary) -> void:
	var stride := _gone / (2.0 * STEP / DOWN * float(c.size)) + float(c.ahead)
	var side := sin(TAU * stride)
	var nod := sin(TAU * (stride * 2.0 - 0.12))
	var bob := 0.030 * sin(TAU * (stride * 2.0 + 0.10)) - 0.035
	c.on.transform = Transform3D(Basis.from_euler(Vector3(0.014 * nod, 0.025 * side, 0.040 * side)).scaled(Vector3.ONE * float(c.size)), Vector3(0.05 * side, bob * float(c.size), c.z))
	var legs := PackedVector3Array()
	for i in 4:
		var k := fposmod(stride + 0.5 * (i % 2) - (0.07 if i < 2 else 0.0), 1.0)
		var up := maxf((k - DOWN) / (1.0 - DOWN), 0.0)
		var j: Array = JOINTS[0 if i < 2 else 1]
		var foot: Vector2 = j[2] + Vector2(lerpf(-STEP, STEP, k / DOWN) if up == 0.0 else lerpf(STEP, -STEP, smoothstep(0.0, 1.0, up)), 0.20 * sin(PI * up) - bob)
		legs.append(_leg(j[0], j[1], j[2], foot, 1.0 if i < 2 else -1.0))
	c.mat.set_shader_parameter("u_legs", legs)
	# the young one looks round for a while as they pass: there is something small and green in the sand
	var beside := at - float(c.z) * size
	var seen := smoothstep(-1500.0, -900.0, beside) * smoothstep(1100.0, 500.0, beside) if c.young else 0.0
	var inward := -signf(_along.cross(_mid).y) * seen
	var neck := Vector2(-0.05 + 0.065 * nod - (0.10 if c.young else 0.0), 0.02 * side + 0.45 * inward)
	c.mat.set_shader_parameter("u_neck", neck)
	var turned := Basis(Vector3.UP, neck.y) * Basis(Vector3.RIGHT, neck.x)
	c.head.transform = Transform3D((Basis(Vector3.UP, neck.y + 0.95 * inward) * Basis(Vector3.RIGHT, -0.10 - 0.05 * nod - 0.22 * seen)).scaled(c.head.scale), NECK + turned * (c.neck - NECK))
	c.bell.transform = Transform3D(Basis(Vector3.RIGHT, 0.16 * sin(TAU * (stride * 2.0 - 0.3))), NECK + turned * (c.hung - NECK))
	c.tail.basis = Basis.from_euler(Vector3(0.12, 0, 0.22 * sin(TAU * stride - 0.8)))
	if c == _camels[0]:
		if floorf(stride * 0.5) > float(c.get("rung", INF)) and absf(at) < 3000.0:
			Sound.play("giant_bell", c.on.global_position + Vector3.UP * size)
		c.rung = floorf(stride * 0.5)


## How a leg must bend for its foot to be there: what the shank and the thigh turn by, and how far the leg is stretched. fold: 1 the knee goes forward, -1 back.
func _leg(hip: Vector2, knee: Vector2, foot: Vector2, to: Vector2, fold: float) -> Vector3:
	var a := hip.distance_to(knee)
	var b := knee.distance_to(foot)
	var e := hip.distance_to(to)
	var k := maxf(1.0, e / ((a + b) * 0.998))
	a *= k
	b *= k
	var thigh := _hang(to - hip) + fold * acos(clampf((a * a + e * e - b * b) / (2.0 * a * e), -1.0, 1.0))
	var bent := hip - Vector2(sin(thigh), cos(thigh)) * a
	return Vector3(thigh - _hang(knee - hip), _hang(to - bent) - _hang(foot - knee), k)


## How far something is turned forward from hanging straight down. z, y
func _hang(v: Vector2) -> float:
	return atan2(-v.x, -v.y)


## Where somebody stands on the sand, how large, and which way they look: what outer_sand() makes a shadow of.
func _foot(who: Node3D, of: float) -> Vector4:
	var p := who.global_position
	return Vector4(p.x, p.z, size * of, atan2(_along.x, -_along.z))


func _tie(rope: Node3D, a: Vector3, b: Vector3) -> void:
	var d := b - a
	var x := Vector3.UP.cross(d).normalized()
	rope.transform = Transform3D(Basis(x, Vector3.UP, d), a)


func _material() -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/giant_walker.gdshader")
	m.set_shader_parameter("u_level", level)
	return m


func _dress(i: MeshInstance3D, m: ShaderMaterial) -> MeshInstance3D:
	i.material_override = m
	return i


## A thin round thing along some points.
func _rod(points: Array, thick: float, colour: int) -> ArrayMesh:
	var t := SurfaceTool.new()
	t.begin(Mesh.PRIMITIVE_TRIANGLES)
	t.set_color(Color.hex(colour << 8 | 0xFF))
	for i in points.size():
		var d: Vector3 = (points[mini(i + 1, points.size() - 1)] - points[maxi(i - 1, 0)]).normalized()
		var x := Vector3.RIGHT
		var y := d.cross(x).normalized()
		for j in 6:
			var n := x * cos(TAU * j / 6.0) + y * sin(TAU * j / 6.0)
			t.set_normal(n)
			t.add_vertex(points[i] + n * thick)
	for i in points.size() - 1:
		for j in 6:
			var a := i * 6 + j
			var b := i * 6 + (j + 1) % 6
			for k: int in [a, b, a + 6, b, b + 6, a + 6]:
				t.add_index(k)
	return t.commit()
