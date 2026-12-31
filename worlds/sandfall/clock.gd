extends MeshInstance3D
## The hourglass stands on a terrace of World 4, before the house of Geng, who mends clocks. This is that house as one sees it from in here:
## at its true size, twenty thousand metres high and tens of thousands of metres away, over the sundial for whoever comes out of the courtyard.

## Where the two of them stand out there, and how they are turned. World 4 has these numbers from here, or its whole story would have to be read
## for the sake of one house.
const HOURGLASS := Vector3(40, 66.59, 375)
const TURNED := -0.605
const LAND := 0.345                   ## metres from the foot of the hourglass up to the land in it
const HOUSE := Vector3(62, 66.6, 382)
const FACING := 1.12

const TIMES := 1500.0                 ## as many times larger than out there, like the posts of the hourglass (passer.gd)
const DIAL := Vector3(0, 5.6, -4.80)  ## the middle of the clock's face in the model "clock_house", which looks to -z
const WIDE := 1.90                    ## metres from there to its rim
const DRAWN := Vector2(3080, 3230)    ## metres from the eye: before the sky (Sky3D.DOME), behind the giants who pass


func _init() -> void:
	name = "Clock"
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mesh = PropData.of("clock_house").levels[0]
	var glass := Transform3D(Basis(Vector3.UP, TURNED), HOURGLASS + Vector3.UP * LAND)
	transform = Transform3D(Basis.from_scale(Vector3.ONE * TIMES), Vector3.ZERO) * glass.affine_inverse() * Transform3D(Basis(Vector3.UP, FACING), HOUSE)
	custom_aabb = AABB(Vector3(-60, -30, -60), Vector3(120, 60, 120))       # it is drawn elsewhere than it stands
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/sandfall_clock.gdshader")
	material_override = m
	# its door is a model of its own, for one can go in there
	var leaf := MeshInstance3D.new()
	leaf.mesh = PropData.of("clock_house_door").levels[0]
	leaf.transform = PropData.of("clock_house").marks.hinge
	leaf.material_override = m
	leaf.cast_shadow = cast_shadow
	leaf.custom_aabb = custom_aabb
	add_child(leaf)
	var face := transform * DIAL
	var out := (transform.basis * Vector3.FORWARD).normalized()
	var to := (transform * Vector3(0, 6.6, 0)).normalized()
	var span := Vector2(INF, 0.0)
	var box := mesh.get_aabb()
	for i in 8:
		var z := (transform * box.get_endpoint(i)).dot(to)
		span = Vector2(minf(span.x, z), maxf(span.y, z))
	m.set_shader_parameter("u_face", Vector4(face.x, face.y, face.z, WIDE * TIMES))
	m.set_shader_parameter("u_out", Vector4(out.x, out.y, out.z, 0.3 * TIMES))
	m.set_shader_parameter("u_to", to)
	m.set_shader_parameter("u_span", Vector4(span.x, span.y, DRAWN.x, DRAWN.y))
