extends Node3D
## The thing this small world lies in, seen from within: a bottle, a shell, a teacup … a hundred and thirty paces away all round.
## Uses the model vessel_<kind> when there is one and turns a wall of its own when there is not.

const RIM := 134.0                    ## metres from the middle to the wall at the water
const SIDES := 192
const KINDS: Array[String] = ["bottle", "shell", "teacup", "music_box", "hand_drum", "snow_shaker", "ink_box"]
## The wall from its foot upwards: metres from the middle, height, 1 where it is ceiling. square: how far the round is pressed into a box.
const WALLS := {
	bottle = {top = 112.0, line = [[136, -14, 0], [136, 0, 0], [137, 60, 0], [136, 88, 0], [130, 104, 0], [114, 119, 0], [88, 132, 0], [60, 144, 0], [42, 156, 0], [35, 172, 0], [33, 205, 0], [36, 226, 0], [41, 234, 0]]},
	shell = {top = 150.0, line = [[137, -14, 0], [137, 0, 0], [139, 24, 0], [135, 52, 0], [123, 82, 0], [103, 110, 0], [78, 132, 0], [50, 148, 0], [24, 157, 0], [2, 160, 0]]},
	teacup = {top = 74.0, line = [[118, -14, 0], [126, 0, 0], [137, 16, 0], [144, 36, 0], [148, 58, 0], [152, 72, 0], [153.5, 74, 0], [157, 74, 0]]},
	music_box = {top = 82.0, square = 0.62, line = [[122, -14, 0], [122, 0, 0], [122, 40, 0], [122, 82, 0], [128, 82, 0]]},
	hand_drum = {top = 92.0, line = [[134, -14, 0], [136, 0, 0], [143, 30, 0], [144, 50, 0], [139, 78, 0], [134, 92, 0], [133.9, 92, 1], [90, 95, 1], [45, 97, 1], [1, 97.5, 1]]},
	snow_shaker = {top = 138.0, line = [[134, -14, 0], [136, 0, 0], [136, 9, 0], [139, 26, 0], [138, 52, 0], [131, 80, 0], [116, 106, 0], [92, 126, 0], [62, 139, 0], [30, 146, 0], [1, 148, 0]]},
	ink_box = {top = 58.0, square = 0.62, line = [[122, -14, 0], [122, 0, 0], [122, 30, 0], [122, 58, 0], [129, 58, 0]]},
}

var kind := "bottle"

var _run: MeshInstance3D
var _run_mat: ShaderMaterial


func _init(of_kind: String) -> void:
	kind = of_kind if of_kind in KINDS else "bottle"
	name = "Vessel"
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF


func _ready() -> void:
	var model := "vessel_" + kind
	if PropData.exists(model):
		add_child(Prop.make(model, false, false))
	else:
		_show(_wall(WALLS[kind]), _paint())
	_run_mat = ShaderMaterial.new()
	_run_mat.shader = load("res://shaders/mote_run.gdshader")
	_run_mat.render_priority = 3
	var square: float = WALLS[kind].get("square", 0.0)
	_run = _show(_turned([[116.0, 2, 0], [116.0, 52, 0]], square, 1.0 / 50.0, 2.0), _run_mat)
	_run.visible = false


## Light runs round the wall once and goes out slowly.
func shine(seconds := 6.0) -> void:
	_run.visible = true
	var t := create_tween()
	t.tween_method(func(k: float) -> void:
		_run_mat.set_shader_parameter("u_at", k * 1.25)
		_run_mat.set_shader_parameter("u_on", smoothstep(0.0, 0.05, k) * smoothstep(1.0, 0.62, k)), 0.0, 1.0, seconds)
	await t.finished
	_run.visible = false


func _show(mesh: Mesh, mat: Material) -> MeshInstance3D:
	var i := MeshInstance3D.new()
	i.mesh = mesh
	i.material_override = mat
	i.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	i.ignore_occlusion_culling = true
	add_child(i)
	return i


func _paint() -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/mote_vessel.gdshader")
	m.set_shader_parameter("u_kind", KINDS.find(kind))
	m.set_shader_parameter("u_top", WALLS[kind].top)
	m.set_shader_parameter("u_wide", TAU * 136.0)
	return m


## The wall as one smooth sheet: the line of its side drawn finer, turned round the middle.
func _wall(w: Dictionary) -> ArrayMesh:
	var line: Array = []
	var from: Array = w.line
	for i in from.size() - 1:
		var a: Array = from[maxi(i - 1, 0)] if from[maxi(i - 1, 0)][2] == from[i][2] else from[i]
		var b: Array = from[i]
		var c: Array = from[i + 1]
		var d: Array = from[mini(i + 2, from.size() - 1)]
		if b[2] != c[2] or w.has("square"):
			line.append(b)
			continue
		for k in 5:
			var p := Vector2(b[0], b[1]).cubic_interpolate(Vector2(c[0], c[1]), Vector2(a[0], a[1]), Vector2(d[0], d[1]), k / 5.0)
			line.append([p.x, p.y, b[2]])
	line.append(from[-1])
	return _turned(line, w.get("square", 0.0), 1.0, 0.0)


## grow, from: what the height is worth in uv.y.
static func _turned(line: Array, square: float, grow: float, from: float) -> ArrayMesh:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var uv := PackedVector2Array()
	var col := PackedColorArray()
	var idx := PackedInt32Array()
	for i in line.size():
		var a: Array = line[maxi(i - 1, 0)]
		var b: Array = line[mini(i + 1, line.size() - 1)]
		var along := Vector2(b[0] - a[0], b[1] - a[1]).normalized()
		for j in SIDES + 1:
			var w := TAU * j / SIDES
			var c := Vector2(sin(w), cos(w))
			# from a circle to a box with round corners
			var flat := 1.0 / pow(pow(absf(c.x), 8.0) + pow(absf(c.y), 8.0), 0.125)
			var r: float = line[i][0] * lerpf(1.0, flat, square)
			v.append(Vector3(c.x * r, line[i][1], c.y * r))
			var out := c
			if square > 0.0:
				out = Vector2(signf(c.x) * pow(absf(c.x), 5.0), signf(c.y) * pow(absf(c.y), 5.0)).normalized().lerp(c, 1.0 - square).normalized()
			n.append(Vector3(-out.x * along.y, along.x, -out.y * along.y).normalized())
			uv.append(Vector2(float(j) / SIDES, (line[i][1] - from) * grow))
			col.append(Color(line[i][2], 0, 0))
	for i in line.size() - 1:
		for j in SIDES:
			var k := i * (SIDES + 1) + j
			idx.append_array([k, k + 1, k + SIDES + 1, k + 1, k + SIDES + 2, k + SIDES + 1])
	return Quads.from_arrays(v, idx, {Mesh.ARRAY_NORMAL: n, Mesh.ARRAY_TEX_UV: uv, Mesh.ARRAY_COLOR: col})
