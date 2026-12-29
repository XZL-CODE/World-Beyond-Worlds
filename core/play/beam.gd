class_name Beam
extends MeshInstance3D
## A ray of light between two points.  var b := Beam.new();  add_child(b);  b.reach(from, to)

static var _strip: ArrayMesh
static var _mat: ShaderMaterial

var color := Color(1.0, 0.78, 0.46)
var width := 0.2
var strength := 1.0


func _init(tint := Color(1.0, 0.78, 0.46), half_width := 0.2) -> void:
	color = tint
	width = half_width
	if _strip == null:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		const ROWS := 12
		for i in ROWS:
			for q: Vector2 in [Vector2(0, 0), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0), Vector2(0, 1), Vector2(1, 1)]:
				st.set_uv(Vector2(q.x, (i + q.y) / ROWS))
				st.add_vertex(Vector3(q.x * 2.0 - 1.0, (i + q.y) / ROWS, 0))
		_strip = st.commit()
		_mat = ShaderMaterial.new()
		_mat.shader = load("res://shaders/beam.gdshader")
	mesh = _strip
	material_override = _mat
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF


## open: 0 for a ray that arrives somewhere, up to 1 for one that spreads and fades away.
func reach(from: Vector3, to: Vector3, open := 0.0) -> void:
	var d := to - from
	var long := d.length()
	if long < 0.01:
		visible = false
		return
	visible = true
	var y := d / long
	var x := y.cross(Vector3.UP if absf(y.y) < 0.98 else Vector3.RIGHT).normalized()
	global_transform = Transform3D(Basis(x, y, x.cross(y)), from)
	custom_aabb = AABB(Vector3(-width * 3.0, -width, -width * 3.0), Vector3(width * 6.0, long + width * 2.0, width * 6.0))
	set_instance_shader_parameter("i_color", color)
	set_instance_shader_parameter("i_beam", Vector4(long, width, strength, open))
