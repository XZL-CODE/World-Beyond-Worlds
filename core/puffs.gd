class_name Puffs
extends MultiMeshInstance3D
## Loose clouds to fly through on the way up.
##   var p := Puffs.new();  add_child(p);  p.along(curve, 70, 40.0, 210.0);  p.come(6.0)

var _on := 0.0


func _init() -> void:
	name = "Puffs"
	var q := QuadMesh.new()
	q.size = Vector2.ONE
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_custom_data = true
	multimesh.mesh = q
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/puff.gdshader")
	m.render_priority = 3
	material_override = m
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	custom_aabb = AABB(Vector3(-1200, -200, -1200), Vector3(2400, 2400, 2400))
	_show(0.0)


## n clouds about a curve, none closer to it than near metres; only above y.
func along(curve: Curve3D, n: int, y := 40.0, near := 18.0, size := 90.0) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var long := curve.get_baked_length()
	var out: Array = []
	for i in n:
		for tries in 12:
			var p := curve.sample_baked(rng.randf() * long, true)
			if p.y < y:
				continue
			var s := size * rng.randf_range(0.35, 1.2)
			var away := Vector3(rng.randf() - 0.5, (rng.randf() - 0.5) * 0.7, rng.randf() - 0.5).normalized() * (near + s * 0.45 + 150.0 * pow(rng.randf(), 1.6))
			out.append([Transform3D(Basis().scaled(Vector3.ONE * s), p + away), Color(rng.randf(), rng.randf_range(0.45, 0.95), rng.randf_range(0.2, 1.4))])
			break
	multimesh.instance_count = out.size()
	for i in out.size():
		multimesh.set_instance_transform(i, out[i][0])
		multimesh.set_instance_custom_data(i, out[i][1])


func come(seconds := 4.0) -> void:
	create_tween().tween_method(_show, _on, 1.0, seconds)


func go(seconds := 4.0) -> void:
	create_tween().tween_method(_show, _on, 0.0, seconds)


func _show(k: float) -> void:
	_on = k
	visible = k > 0.003
	(material_override as ShaderMaterial).set_shader_parameter("u_on", k)
