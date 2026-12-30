class_name Sea
extends MeshInstance3D
## One sheet of water that follows the camera, and the height of its swell for anything that floats.

const SWELL: Array[Vector4] = [
	Vector4(0.32, 0.947, 47.0, 0.170), Vector4(-0.55, 0.835, 31.0, 0.115), Vector4(0.83, 0.558, 19.0, 0.062),
	Vector4(-0.12, 0.993, 12.5, 0.036), Vector4(0.62, 0.785, 8.2, 0.021), Vector4(-0.71, 0.704, 5.3, 0.012)]

var mat: ShaderMaterial
var level := 0.0
var _land: LandData


func _init(land: LandData, skin := "sea", water_level := 0.0, rings := 150, spokes := 200) -> void:
	name = "Sea"
	_land = land
	level = water_level
	mesh = _grid(rings, spokes)
	mat = ShaderMaterial.new()
	mat.shader = load("res://shaders/%s.gdshader" % skin)
	mat.set_shader_parameter("u_wave_a", load("res://art/wave_a.png"))
	mat.set_shader_parameter("u_wave_b", load("res://art/wave_b.png"))
	material_override = mat
	custom_aabb = AABB(Vector3(-3000, -6, -3000), Vector3(6000, 12, 6000))
	sorting_offset = -4000.0               # drawn before all else that is clear, or it would wipe out glass and lights that stand over it
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ignore_occlusion_culling = true


## Height of the water at a place, and the slope of it. Same sum as shaders/lib/swell.gdshaderinc.
func surface(x: float, z: float, swell: float) -> Vector3:
	var t := clock()
	var s := Vector3.ZERO
	for i in SWELL.size():
		var w := SWELL[i]
		var k := TAU / w.z
		var a := (x * w.x + z * w.y) * k + t * sqrt(9.8 * k) + i * 1.7
		s += w.w * Vector3(sin(a), cos(a) * k * w.x, cos(a) * k * w.y)
	var bed := _land.y_at(x, z) - level
	s *= lerpf(0.16, 1.0, smoothstep(-0.2, -5.5, bed)) * swell
	s.x += level
	return s


## The clock the waves run on: the shader's g_time.
static func clock() -> float:
	return Sky3D.clock


static func _grid(rings: int, spokes: int) -> ArrayMesh:
	var v := PackedVector3Array()
	var uv := PackedVector2Array()
	var idx := PackedInt32Array()
	for i in rings + 1:
		for j in spokes:
			v.append(Vector3.ZERO)
			uv.append(Vector2((j + (i & 1) * 0.5) / spokes * TAU, float(i) / rings))
	for i in rings:
		for j in spokes:
			var j1 := (j + 1) % spokes
			var a := i * spokes + j
			var b := i * spokes + j1
			var c := (i + 1) * spokes + j
			var d := (i + 1) * spokes + j1
			if i & 1:
				idx.append_array([a, b, d, a, d, c])
			else:
				idx.append_array([a, b, c, b, d, c])
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_TEX_UV] = uv
	arr[Mesh.ARRAY_INDEX] = idx
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return m
