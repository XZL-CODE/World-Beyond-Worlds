extends Passer
## Diniang of the Candlestar Sea walks past the scroll on its stand. The sky here is paper: one sees her light come through it, and her shadow.
## In the middle of her way she stops and bends over the painting.

## How she looks, here and at home: World 6 takes it from this small file, or its whole story would have to be read for the sake of her outline.
const LOOK := {robe = 0x4E6A62, under = 0xD8D2BE, hair = 0xB9B6AE, hat = "scarf", hat_col = 0x7E8F86, sash = 0x8A7A52, trim = 0x2F4640, age = 0.78, eyes = "smile", wrinkles = true, brows = "soft", size = 0.98, sleeve = 0.07}
const FRAME := Rect2(-1.6, -0.15, 3.2, 2.4)      ## metres of her world in the small picture of her outline
const SHEET := Rect2(-5.0, -0.6, 10.0, 5.6)      ## and on the piece of sky that her light reaches
const STEPS := 0.24                   ## her time against ours
const WALK := 0.80                    ## metres a second, in her world and time
const STAY := 15.5                    ## seconds she stands before the painting
const LOW := 0.12                     ## metres of her that are under the horizon

var _view := SubViewport.new()
var _eye := Camera3D.new()
var _who: Figure
var _sheet: MeshInstance3D
var _paint: ShaderMaterial
var _shine: OmniLight3D               ## what falls through the paper on the hills
var _angle := 0.0                     ## where she passes, radians clockwise from north
var _turn := 1.0
var _go := 1.0
var _stood := 0.0
var _late := 0.0
var _lamp := Vector2(0.5, 1.0)


func _init(w: World) -> void:
	super(w)
	size = 520.0                          # larger, her head would be over the edge of the picture for whoever does not look up
	near = 2000.0
	half = 1550.0
	pace = 100.0
	told = 750.0


func build() -> void:
	_view.size = Vector2i(1280, 960)            # large instead of smoothed: for a view that is smoothed (msaa) the engine has all programs of the world made once more
	_view.own_world_3d = true
	_view.transparent_bg = true
	_view.positional_shadow_atlas_size = 0
	_view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(_view)
	_eye.fov = rad_to_deg(2.0 * atan(FRAME.size.y * 0.5 / 7.0))
	_eye.position = Vector3(FRAME.get_center().x, FRAME.get_center().y, 7.0)
	_view.add_child(_eye)
	var look := LOOK.duplicate()
	look.fine = true
	look.hold = "lantern"
	_who = Figure.make(look)
	_who.set_process(false)
	_who._body.material_override = ShaderMaterial.new()
	_who._body.material_override.shader = load("res://shaders/inkcloud_outline.gdshader")
	_who._glow.hide()
	_view.add_child(_who)
	_who.stepped.connect(_on_step)
	_view.render_target_update_mode = SubViewport.UPDATE_ONCE       # once while nobody looks: what draws her is made ready now, not when she comes

	_paint = ShaderMaterial.new()
	_paint.shader = load("res://shaders/inkcloud_shadow.gdshader")
	_paint.set_shader_parameter("u_her", _view.get_texture())
	_paint.set_shader_parameter("u_frame", Vector4(FRAME.position.x, FRAME.position.y, FRAME.size.x, FRAME.size.y))
	_sheet = MeshInstance3D.new()
	_sheet.mesh = _piece()
	_sheet.material_override = _paint
	_sheet.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_sheet.custom_aabb = AABB(Vector3.ONE * -3000.0, Vector3.ONE * 6000.0)
	_sheet.ignore_occlusion_culling = true
	_sheet.sorting_offset = -4950.0             # on the gold leaf, under the seal
	giant.add_child(_sheet)

	_shine = OmniLight3D.new()
	_shine.light_color = Color(1.0, 0.70, 0.34)
	_shine.light_specular = 0.0
	_shine.omni_range = 3000.0
	_shine.omni_attenuation = 0.0
	_shine.visible = false
	add_child(_shine)


## A flat piece of sky before the eye; UV2: metres of her world, from under her feet.
func _piece() -> ArrayMesh:
	var v := PackedVector3Array()
	var uv := PackedVector2Array()
	for c: Vector2 in [Vector2(0, 0), Vector2(0, 1), Vector2(1, 1), Vector2(1, 0)]:
		var q := SHEET.position + SHEET.size * c
		uv.append(q)
		v.append(Vector3(q.x, q.y - LOW, 0.0) * size + Vector3.FORWARD * near)
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = v
	a[Mesh.ARRAY_TEX_UV2] = uv
	a[Mesh.ARRAY_INDEX] = PackedInt32Array([0, 1, 2, 0, 2, 3])
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	return m


func come_by(a: float, turn: float, before: float) -> void:
	_angle = a
	_turn = turn
	_go = 1.0
	_stood = 0.0
	_late = 1.0
	_who.play("")
	super(a, turn, before)


func go_away() -> void:
	super()
	_shine.visible = false


func pose(delta: float) -> void:
	if at >= 0.0 and _stood < STAY:
		_stood += delta
	var stands := _stood > 0.0 and _stood < STAY - 1.5
	_go = lerpf(_go, 0.0 if stands else 1.0, 1.0 - exp(-delta * 1.1))
	pace = 100.0 * _go
	var bend := smoothstep(1.6, 6.4, _stood) * (1.0 - smoothstep(9.8, 14.6, _stood))
	if _stood > 1.6 and _stood - delta <= 1.6:
		Sound.play("giant_paper", _from())
	_late += delta
	if _late > 0.03:
		_move(minf(_late, 0.2) * STEPS, bend)
		_late = 0.0
	_show(bend)


## Her body, a small step on.
func _move(delta: float, bend: float) -> void:
	_who.rotation.y = -_turn * (PI * 0.5 + lerpf(0.10, 0.22, bend))
	_who.speed = WALK * _go
	_who.gaze = _who.transform * Vector3(-0.1, lerpf(1.1, 0.45, bend), -lerpf(3.0, 1.0, bend))
	_who.holds[0] = Vector3(-0.10, 1.02, -0.40).lerp(Vector3(-0.14, 0.90, -0.62), bend)
	# the free hand reaches down to the painting
	_who.holds[1] = Vector3(0.20, 0.62, -0.10).lerp(Vector3(0.10, 0.60, -0.50), bend) if bend > 0.02 else Vector3.INF
	if bend > 0.0:
		_who.play("bow")
		_who._gesture_t = 0.44 * bend
	else:
		_who.play("")
	_who.advance(delta)
	_view.render_target_update_mode = SubViewport.UPDATE_ONCE
	var p := _who._rig.global_transform * _who._bones[FigureBuild.SWING] * FigureBuild.FLAME
	var k := 7.0 / (7.0 - p.z)
	var mid := FRAME.get_center()
	_lamp = mid + (Vector2(p.x, p.y) - mid) * k


## The sheet turns about the eye, as everything that is painted on the sky.
func _show(bend: float) -> void:
	var cam := get_viewport().get_camera_3d()
	var grown := lerpf(1.0, 1.15, bend)
	var a := _angle + _turn * at / near
	giant.global_transform = Transform3D(Basis(Vector3.UP, -a), cam.global_position if cam else Vector3.ZERO)
	_sheet.scale = Vector3(grown, grown, 1.0)
	# first the light alone, wandering; then she
	var lit := smoothstep(-half, -half + 480.0, at) * (1.0 - smoothstep(half - 520.0, half - 60.0, at))
	var seen := smoothstep(-half + 330.0, -half + 900.0, at) * (1.0 - smoothstep(half - 760.0, half - 250.0, at))
	var stray := Vector2(0.55 * _turn + 0.30 * sin(at * 0.011), 0.24 * sin(at * 0.017 + 1.0)) * (1.0 - seen)
	var beat := 1.0 + 0.03 * sin(at * 0.05 + _stood * 2.3) + 0.02 * sin(_stood * 5.1)
	_paint.set_shader_parameter("u_lamp", _lamp + stray)
	_paint.set_shader_parameter("u_paper", Vector2(tan(at / near) * near / size * _turn + _angle * near / size, 0.0))
	_paint.set_shader_parameter("u_light", lit * beat)
	_paint.set_shader_parameter("u_shade", seen)
	_paint.set_shader_parameter("u_bend", bend)
	var dim := lerpf(0.25, 1.0, smoothstep(0.1, 0.55, world.sky.now.horizon.y))
	_shine.light_energy = bend * 0.9 * dim * beat
	_shine.visible = bend > 0.01
	_shine.position = Vector3(sin(a), 0.75, -cos(a)) * 1000.0


## Where one hears her.
func _from() -> Vector3:
	var a := _angle + _turn * at / near
	return Vector3(sin(a), 0.1, -cos(a)) * 1500.0


func _on_step(_left: bool) -> void:
	if passing and _go > 0.4:
		Sound.play("giant_tread", _from(), -4.0)
