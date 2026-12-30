extends Node3D
## The flame of this world when it leans close: it comes down out of the painted sky and stands over the wick-stone.
## The painted flame, its image in the water and the light all follow it; from close by a sheet of living fire takes the painting's place.

const FOOT := 66.0                    ## metres above the sea where it begins
const HALF := 62.0                    ## half its height
const PAINTED := 0.0785               ## half its height in the painted sky, for size 1

var close := 0.0                      ## 0 where the hour has it .. 1 over the wick

var _world: World
var _sheet: MeshInstance3D
var _mat: ShaderMaterial
var _hour := Vector2.ZERO
var _look := Vector4.ZERO


func setup(world: World) -> void:
	_world = world
	name = "Candle"
	process_priority = 20                 # after the sky has turned and the camera has moved
	position = Vector3(0, FOOT + HALF, 0)
	var q := QuadMesh.new()
	q.size = Vector2(2, 2)
	_mat = ShaderMaterial.new()
	_mat.shader = load("res://shaders/candlestar_story_flame.gdshader")
	_mat.set_shader_parameter("u_half", HALF)
	_mat.render_priority = -1
	_sheet = MeshInstance3D.new()
	_sheet.mesh = q
	_sheet.material_override = _mat
	_sheet.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_sheet.custom_aabb = AABB(Vector3.ONE * -HALF * 2.7, Vector3.ONE * HALF * 5.4)
	_sheet.visible = false
	add_child(_sheet)
	set_process(false)


## Comes over the wick within so many seconds.
func come(seconds: float) -> void:
	_hour = _world.sky.now.sun
	_look = _world.sky.now.flame
	set_process(true)
	if seconds <= 0.0:
		close = 1.0
	else:
		create_tween().tween_property(self, "close", 1.0, seconds).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


## Call this before the hour is turned: gives the sky back what the hour had, so that the turn does not start from here.
func let_go() -> void:
	if is_processing():
		_world.sky.now.sun = _hour
		_world.sky.now.flame = _look


func _process(_delta: float) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var sky := _world.sky
	if sky.sweeping():
		_hour = sky.now.sun
		_look = sky.now.flame
	var way := position - cam.global_position
	var far := way.length()
	var dir := Hours.sun_dir(_hour).slerp(way / far, close)
	var near := close * maxf(smoothstep(330.0, 230.0, far), smoothstep(55.0, 85.0, cam.global_position.y))
	var now := sky.now
	now.sun = Vector2(rad_to_deg(atan2(dir.x, dir.z)), maxf(rad_to_deg(asin(dir.y)), 6.0))
	# the painted one is gone altogether in the end: seen from above it would stand beside the other, and black
	now.flame = Vector4(lerpf(_look.x, HALF / (PAINTED * far), close) * maxf(0.001, 1.0 - smoothstep(0.85, 1.0, near)), _look.y * (1.0 - near), _look.z, _look.w)
	sky.apply()
	_world.heavens.apply(now)
	_sheet.visible = near > 0.0
	_mat.set_shader_parameter("u_show", near * _look.y)
