extends Bounce
## A low drum to leap from: a hoop of dark wood, a pale skin. Its origin is in the middle of the skin.

const TALL := 0.62

static var _mesh: ArrayMesh


func _ready() -> void:
	if _mesh == null:
		_mesh = _turn()
	var m := MeshInstance3D.new()
	m.mesh = _mesh
	m.material_override = Mats.of("paint")
	m.scale = Vector3(radius, 1.0, radius)
	add_child(m)
	squash = m
	super()
	_stand()


static func _turn() -> ArrayMesh:
	const N := 36
	# radius, height, colour: from the foot over the hoop and the nails to the middle of the skin
	var wood := Color(0.42, 0.24, 0.16)
	var skin := Color(0.93, 0.87, 0.74)
	var gold := Color(0.80, 0.62, 0.34)
	var line: Array = [[0.90, -TALL, wood], [0.99, -TALL * 0.7, wood], [1.0, -TALL * 0.35, wood], [0.985, -0.20, wood], [0.99, -0.20, gold], [0.99, -0.15, gold], [0.975, -0.15, skin], [0.965, -0.03, skin], [0.92, 0.0, skin], [0.6, 0.0, skin], [0.2, 0.0, Color(0.86, 0.76, 0.60)], [0.0, 0.0, Color(0.86, 0.76, 0.60)]]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in line.size() - 1:
		for j in N:
			for q: Vector2i in [Vector2i(0, 0), Vector2i(0, 1), Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1), Vector2i(1, 0)]:
				var p: Array = line[i + q.x]
				var a := TAU * (j + q.y) / N
				st.set_color(line[i][2] if line[i][2] == line[i + 1][2] else line[i + 1][2])
				st.set_smooth_group(i if i in [3, 5, 8] else 20)
				st.add_vertex(Vector3(cos(a) * p[0], p[1], sin(a) * p[0]))
	st.generate_normals()
	return st.commit()


## All of it is solid, not only the skin.
func _stand() -> void:
	var b := StaticBody3D.new()
	b.collision_layer = 2
	b.collision_mask = 0
	var c := CollisionShape3D.new()
	var s := CylinderShape3D.new()
	s.radius = radius * 0.95
	s.height = TALL
	c.shape = s
	c.position.y = -TALL * 0.5
	b.add_child(c)
	add_child(b)
