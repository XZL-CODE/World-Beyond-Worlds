class_name Beyond
extends Node3D
## What stands outside the glass: the next world, at its true size compared with this one, faint with distance.
## Shapes are ordinary props drawn with one hazy material and no shadows.

static var _mat: ShaderMaterial


static func haze() -> ShaderMaterial:
	if _mat == null:
		_mat = wet("res://shaders/giant.gdshader")
	return _mat


## A material of something that may stand in the water out there, see shaders/lib/outer.gdshaderinc.
static func wet(shader: String) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load(shader)
	m.set_shader_parameter("u_wave_a", load("res://art/wave_a.png"))
	m.set_shader_parameter("u_wave_b", load("res://art/wave_b.png"))
	return m


## Stands a prop beyond the glass. size: how many times larger than life it looks from in here.
func stand(prop: String, at: Vector3, yaw := 0.0, size := 60.0, tilt := Vector3.ZERO) -> Node3D:
	if not PropData.exists(prop):
		return null
	return mesh(PropData.of(prop).levels[0], at, yaw, size, tilt)


func mesh(m: Mesh, at: Vector3, yaw := 0.0, size := 1.0, tilt := Vector3.ZERO) -> MeshInstance3D:
	var i := MeshInstance3D.new()
	i.mesh = m
	i.material_override = haze()
	i.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	i.position = at
	i.rotation = Vector3(tilt.x, yaw, tilt.z)
	i.scale = Vector3.ONE * size
	i.extra_cull_margin = 200.0
	add_child(i)
	return i
