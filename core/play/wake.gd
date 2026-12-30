class_name Wake
extends MeshInstance3D
## The foam a boat draws behind it. Tell it every frame where the bow is.

const PLACES := 40
const STEP := 1.1                    ## metres between two places

static var _strip: ArrayMesh

var _path := PackedVector4Array()
var _mat: ShaderMaterial


func _init() -> void:
	if _strip == null:
		_strip = _make()
	mesh = _strip
	top_level = true
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	custom_aabb = AABB(Vector3(-2000, -20, -2000), Vector3(4000, 40, 4000))
	_mat = Quads.mat("wake", 1).duplicate()
	material_override = _mat
	visible = false


## fast: 0..1. Laid by the drawn place of the boat, so call it from _process.
func follow(bow: Vector3, fast: float, delta: float) -> void:
	if _path.is_empty() or Vector2(_path[0].x, _path[0].y).distance_to(Vector2(bow.x, bow.z)) > 12.0:
		_path.resize(PLACES)
		_path.fill(Vector4(bow.x, bow.z, 9.0, 0.0))
	for i in PLACES:
		_path[i].z += delta
	_path[0] = Vector4(bow.x, bow.z, 0.0, fast)
	if Vector2(_path[1].x - bow.x, _path[1].y - bow.z).length() > STEP:
		for i in range(PLACES - 1, 0, -1):
			_path[i] = _path[i - 1]
	visible = fast > 0.02 or _path[1].z < 9.0
	if visible:
		_mat.set_shader_parameter("u_path", _path)


static func _make() -> ArrayMesh:
	const ACROSS := 8
	var v := PackedVector3Array()
	var uv := PackedVector2Array()
	var idx := PackedInt32Array()
	for i in PLACES:
		for j in ACROSS + 1:
			v.append(Vector3.ZERO)
			uv.append(Vector2(j * 2.0 / ACROSS - 1.0, i))
			if i + 1 < PLACES and j < ACROSS:
				var k := i * (ACROSS + 1) + j
				idx.append_array([k, k + 1, k + ACROSS + 2, k, k + ACROSS + 2, k + ACROSS + 1])
	return Quads.from_arrays(v, idx, {Mesh.ARRAY_TEX_UV: uv})
