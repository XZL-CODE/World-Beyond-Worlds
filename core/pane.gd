class_name Pane
extends Node3D
## The skin of a world, met from inside: glass (or paper) that shows as one comes near, cracks, and gives way.
##   var p := Pane.new(820.0, Vector3(0, 1, 0));  p.position = the middle of the ball;  add_child(p)
##   ...fly at p.gate()...   await p.shatter(0.46)       ends as the first pieces fall; they go on falling while the picture turns white

const SHARDS := 110

var radius: float
var toward: Vector3
var mat: ShaderMaterial

var _near: float
var _skin: MeshInstance3D
var _shards: MultiMeshInstance3D
var _at: Array[Transform3D] = []
var _go: PackedVector3Array
var _spin: PackedVector3Array
var _t := -1.0


## toward: from the middle of the ball to where it will be broken. near: metres at which it begins to be seen.
func _init(ball := 820.0, way_out := Vector3.UP, paper := false, near := 420.0) -> void:
	radius = ball
	_near = near
	toward = way_out.normalized()
	name = "Pane"
	mat = ShaderMaterial.new()
	mat.shader = load("res://shaders/pane.gdshader")
	mat.set_shader_parameter("u_paper", 1.0 if paper else 0.0)
	mat.set_shader_parameter("u_near", near)
	mat.render_priority = 6
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var b := _basis()
	var rings := 26
	var parts := 64
	for i in rings + 1:
		var a := 0.62 * pow(float(i) / rings, 1.3)
		for k in parts + 1:
			var t := TAU * k / parts
			var n := b * Vector3(sin(a) * cos(t), cos(a), sin(a) * sin(t))
			st.set_normal(-n)
			st.set_uv(Vector2(cos(t), sin(t)) * a * radius)
			st.add_vertex(n * radius)
	for i in rings:
		for k in parts:
			var p := i * (parts + 1) + k
			for j: int in [p, p + 1, p + parts + 1, p + 1, p + parts + 2, p + parts + 1]:
				st.add_index(j)
	_skin = MeshInstance3D.new()
	_skin.mesh = st.commit()
	_skin.material_override = mat
	_skin.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_skin)


func _basis() -> Basis:
	var side := toward.cross(Vector3.RIGHT if absf(toward.x) < 0.8 else Vector3.BACK).normalized()
	return Basis(side, toward, side.cross(toward))


## Where one goes through.
func gate() -> Vector3:
	return global_position + toward * radius


## Cracks run out from the gate and the middle falls away.
func shatter(seconds := 0.46) -> void:
	Sound.play("glass_break" if mat.get_shader_parameter("u_paper") < 0.5 else "paper")
	var t := 0.0
	while t < seconds and is_inside_tree():
		await get_tree().process_frame
		t += get_process_delta_time()
		mat.set_shader_parameter("u_crack", ease(clampf(t / seconds, 0.0, 1.0), 0.55))
	_burst()


func _burst() -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rim: Array[Vector2] = [Vector2(-0.5, -0.35), Vector2(0.1, -0.6), Vector2(0.55, 0.0), Vector2(0.15, 0.62), Vector2(-0.4, 0.3)]
	st.set_color(Color(0.8, 0.95, 0.88))
	for i in range(1, rim.size() - 1):
		for v: Vector2 in [rim[0], rim[i], rim[i + 1]]:
			st.set_normal(Vector3.BACK)
			st.set_uv(v)
			st.add_vertex(Vector3(v.x, v.y, 0))
	mm.mesh = st.commit()
	mm.instance_count = SHARDS
	_shards = MultiMeshInstance3D.new()
	_shards.multimesh = mm
	_shards.material_override = Mats.of("glass" if mat.get_shader_parameter("u_paper") < 0.5 else "paper")
	_shards.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_shards.extra_cull_margin = 200.0
	_shards.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF      # they fly with the pictures, not with the steps
	add_child(_shards)
	var b := _basis()
	for i in SHARDS:
		var a := randf() * TAU
		var r := 3.0 + 46.0 * sqrt(randf())
		var out := b * Vector3(cos(a), 0, sin(a))
		_at.append(Transform3D(Basis.from_euler(Vector3(randf(), randf(), randf()) * TAU).scaled(Vector3.ONE * randf_range(0.8, 5.0)), toward * (radius - 0.5) + out * r))
		_go.append(out * randf_range(2.0, 16.0) + toward * randf_range(-16.0, 12.0))
		_spin.append(Vector3(randf() - 0.5, randf() - 0.5, randf() - 0.5) * 9.0)
	_t = 0.0


func _process(delta: float) -> void:
	if _t < 0.0:
		# from further off nothing is to be seen of it, and yet it would be worked out for the whole sky
		var eye := get_viewport().get_camera_3d()
		if eye:
			_skin.visible = mat.get_shader_parameter("u_crack") != null or radius - eye.global_position.distance_to(global_position) < _near
		return
	_t += delta
	mat.set_shader_parameter("u_gone", minf(1.0, _t / 0.5))
	for i in SHARDS:
		_go[i] += Vector3.DOWN * 9.8 * delta
		_at[i].origin += _go[i] * delta
		_at[i].basis = Basis.from_euler(_spin[i] * delta) * _at[i].basis
		_shards.multimesh.set_instance_transform(i, _at[i])
