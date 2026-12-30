class_name FigureUmbrella
extends MeshInstance3D
## An oil-paper umbrella. Its origin is where the hand holds it, y runs up the stick. open: 0 rolled, 1 spread.

const RIBS := 14
const REACH := 0.62                    ## length of a rib
const CROWN := 0.76                    ## height of the crown over the hand

var open := 0.0:
	set(v):
		open = v
		(material_override as ShaderMaterial).set_shader_parameter("u_open", v)

static var _mesh: ArrayMesh


func _init(color := 0xC8321E) -> void:
	name = "Umbrella"
	if _mesh == null:
		_mesh = _build()
	mesh = _mesh
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/figure_umbrella.gdshader")
	m.set_shader_parameter("u_ribs", float(RIBS))
	m.set_shader_parameter("u_size", Vector3(REACH, CROWN, 0.034))
	m.set_shader_parameter("u_color", Color.hex((color << 8) | 0xFF))
	m.set_shader_parameter("u_open", 0.0)
	material_override = m


static func _build() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_custom_format(0, SurfaceTool.CUSTOM_RGBA_FLOAT)
	var n := 0
	# paper
	const ACROSS := RIBS * 6
	const ALONG := 9
	for i in ALONG + 1:
		for j in ACROSS + 1:
			_point(st, Vector3.ZERO, Vector3.UP, Color.WHITE, Vector2(j / 6.0, float(i) / ALONG), Color(0, 0, 0, 0))
	for i in ALONG:
		for j in ACROSS:
			var a := i * (ACROSS + 1) + j
			for k in [a, a + 1, a + ACROSS + 1, a + 1, a + ACROSS + 2, a + ACROSS + 1]:
				st.add_index(k)
	n = (ALONG + 1) * (ACROSS + 1)
	# ribs and struts
	var wood := Color(0.62, 0.50, 0.34)
	for part in [1, 2]:
		for r in RIBS:
			for i in 5:
				for q: Vector2 in [Vector2(-0.0035, -0.0015), Vector2(0.0035, -0.0015), Vector2(0.0, -0.0095)]:
					_point(st, Vector3.ZERO, Vector3.UP, wood, Vector2(0, (i / 4.0) * (0.985 if part == 1 else 1.0)), Color(part, r, q.x, q.y))
			for i in 4:
				for k in 3:
					var a := n + i * 3 + k
					var b := n + i * 3 + (k + 1) % 3
					for x in [a, b, a + 3, b, b + 3, a + 3]:
						st.add_index(x)
			n += 15
	# the stick, its runner, its cap and its handle
	for q: Array in [
		[[0.0085, -0.10], [0.0085, CROWN]], [[0.016, 0.46], [0.016, 0.52]],
		[[0.004, CROWN + 0.055], [0.013, CROWN + 0.050], [0.015, CROWN + 0.02], [0.034, CROWN - 0.012], [0.030, CROWN - 0.03]],
		[[0.012, -0.145], [0.017, -0.135], [0.0165, -0.05], [0.0135, 0.02], [0.009, 0.05]]]:
		var col := Color(0.42, 0.29, 0.20) if q.size() < 5 else Color(0.20, 0.15, 0.12)
		for e: Array in q:
			for j in 9:
				var d := Vector3(sin(TAU * j / 8), 0, -cos(TAU * j / 8))
				_point(st, d * float(e[0]) + Vector3(0, e[1], 0), d, col, Vector2.ZERO, Color(3, 0, 0, 0))
		for i in q.size() - 1:
			for j in 8:
				var a := n + i * 9 + j
				for x in [a, a + 9, a + 1, a + 1, a + 9, a + 10]:
					st.add_index(x)
		n += q.size() * 9
	var m := st.commit()
	m.custom_aabb = AABB(Vector3(-0.75, -0.25, -0.75), Vector3(1.5, 1.25, 1.5))
	return m


static func _point(st: SurfaceTool, p: Vector3, normal: Vector3, col: Color, uv: Vector2, custom: Color) -> void:
	st.set_normal(normal)
	st.set_color(col)
	st.set_uv(uv)
	st.set_custom(0, custom)
	st.add_vertex(p)
