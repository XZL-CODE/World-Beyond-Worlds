class_name Flame
extends Node3D
## A painted fire, from a lantern's wick to a beacon: paper-thin tongues, sparks, and the light it throws.
##   var f := Flame.new(0.3);  add_child(f);  f.set_amount(1.0)        grows softly;  f.set_amount(0.0, 2.0) dies down
## size is its height in metres when it burns fully. The origin is where it sits.

const COLOR := Color(1.0, 0.56, 0.22)
const NEAR := 70.0                    ## beyond this it is not worth flickering
## Tongues, back to front: x to the side, height, width, layer (-1 halo, 0 vermilion .. 1 pale heart).
const SMALL: Array[Vector4] = [
	Vector4(0, 0, 3.4, -1), Vector4(-0.13, 0.70, 0.44, 0), Vector4(0.15, 0.80, 0.42, 0), Vector4(0, 1.0, 0.56, 0.12),
	Vector4(-0.07, 0.62, 0.34, 0.5), Vector4(0.07, 0.74, 0.34, 0.55), Vector4(0, 0.46, 0.27, 1)]
const GREAT: Array[Vector4] = [
	Vector4(0, 0, 3.6, -1), Vector4(-0.13, 0.94, 0.36, 0), Vector4(0.14, 1.04, 0.36, 0.05), Vector4(0, 1.05, 0.98, 0.1),
	Vector4(0.02, 1.0, 0.36, 0.5), Vector4(0, 0.86, 0.78, 0.55), Vector4(-0.13, 0.62, 0.22, 0.6), Vector4(0, 0.62, 0.56, 1)]
const TONGUES: Array[int] = [0, 0, 0, 5, 0, 4, 0, 3]     ## how many each card of a great fire paints; 0 is one that sways alone

static var _meshes: Dictionary = {}
static var _mat: ShaderMaterial

var size := 0.3
var amount := 0.0                     ## how far it burns now
var lean := Vector2.ZERO              ## where the wind or a movement bends it: x, z
var crackle := true                   ## can be heard close by
var light: OmniLight3D
var full := 1.0                       ## the light's energy at night

var _want := 0.0
var _secs := 1.0
var _beat := 0.0
var _heard := false
var _body: MeshInstance3D
var _sparks: GPUParticles3D


func _init(height := 0.3) -> void:
	size = height
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_body = MeshInstance3D.new()
	_body.mesh = _tongues(size > 1.0)
	_body.material_override = _material()
	_body.scale = Vector3.ONE * size
	_body.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_body)
	light = OmniLight3D.new()
	light.light_color = COLOR
	light.omni_range = 5.5 + 9.0 * sqrt(size)
	light.omni_attenuation = 1.35
	light.light_specular = 0.35
	light.position.y = size * 0.55
	light.distance_fade_enabled = true
	light.distance_fade_begin = 60.0 + 60.0 * size
	light.distance_fade_length = 25.0
	full = 0.9 + 1.7 * size
	add_child(light)
	if size >= 0.25:
		_sparks = Fx.sparks_over(size)
		add_child(_sparks)


func _ready() -> void:
	_beat = fposmod(global_position.x * 1.7 + global_position.z * 2.3, 40.0)
	_show()


func _exit_tree() -> void:
	_hear(false)


## Grows or dies to this (0 out, 1 full; a little over 1 flares) within so many seconds; 0 seconds for at once.
func set_amount(k: float, seconds := 1.2) -> void:
	_want = k
	_secs = maxf(seconds, 0.001)
	if seconds <= 0.0:
		amount = k
	if is_node_ready():
		_show()
	set_process(true)


func _process(delta: float) -> void:
	amount = lerpf(amount, _want, 1.0 - exp(-delta * 4.0 / _secs))
	if absf(amount - _want) < 0.002:
		amount = _want
	var cam := get_viewport().get_camera_3d()
	var far := cam.global_position.distance_to(global_position) if cam else 0.0
	if far < NEAR + size * 60.0 or amount != _want:
		_show()
	_hear(crackle and amount > 0.3 and far < 14.0 + 10.0 * size)
	if amount == 0.0 and _want == 0.0:
		set_process(false)


func _show() -> void:
	visible = amount > 0.004
	if not visible:
		return
	_body.set_instance_shader_parameter("i_flame", Vector4(amount, _beat, lean.x, lean.y))
	var t := Sky3D.clock + _beat
	var flicker := 0.9 + 0.07 * sin(t * 9.1) * sin(t * 5.3) + 0.05 * sin(t * 2.3)
	light.light_energy = full * amount * flicker * lerpf(0.4, 1.0, World.evening)
	if _sparks:
		_sparks.emitting = amount > 0.08
		_sparks.amount_ratio = clampf(amount, 0.1, 1.0)


func _hear(on: bool) -> void:
	if on != _heard:
		_heard = on
		Sound.loop("fire", clampf(0.35 + size * 0.3, 0.0, 1.0) if on else 0.0, self)


static func _material() -> ShaderMaterial:
	if _mat == null:
		_mat = ShaderMaterial.new()
		_mat.shader = load("res://shaders/flame.gdshader")
		_mat.render_priority = 2
	return _mat


static func _tongues(great: bool) -> ArrayMesh:
	if _meshes.has(great):
		return _meshes[great]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_custom_format(0, SurfaceTool.CUSTOM_RGBA_FLOAT)
	var cards := GREAT if great else SMALL
	for i in cards.size():
		var c := cards[i]
		for q: Vector2 in [Vector2(0, 0), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0), Vector2(0, 1), Vector2(1, 1)]:
			st.set_uv(q)
			st.set_uv2(Vector2(i * 2.399, TONGUES[i] if great else 0))
			st.set_custom(0, Color(c.x, c.y, c.z, c.w))
			st.add_vertex(Vector3(q.x - 0.5, q.y, 0))
	var mesh := st.commit()
	mesh.custom_aabb = AABB(Vector3(-1.8, -1.4, -1.8), Vector3(3.6, 3.8, 3.6))
	_meshes[great] = mesh
	return mesh
