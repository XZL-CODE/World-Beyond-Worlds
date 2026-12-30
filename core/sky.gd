class_name Sky3D
extends Node3D
## The one place that decides how a world is lit. Holds the current hour (see Hours) and hands it to every shader
## as global uniforms, turns the sun, paints the cloud panorama a strip at a time and works out where hills cast shade.

const ROWS := 3
const FILL := 1.0                      ## prints have open shadows: skylight is this much stronger than life
const DOME := 3600.0                    ## the sky is drawn this far away, inside the camera's far plane (4000). It hides whatever stands beyond it

const ROUND := 14400.0                 ## the clock begins anew after four hours, seen as one jump of all that moves; more would be too coarse for 32 bits. TIME: time_rollover_secs
static var clock := 0.0                 ## seconds the waves have run, also g_time in shaders

var now: Dictionary = Hours.make("day")
var light: DirectionalLight3D
var env: Environment
var sun := Vector3.UP                   ## towards the sun or moon
var dome_radius := 600.0
var water_level := 0.0
static var fine := false                ## the whole width also without a graphics chip, for photographs
var pano := Vector2i(4096, 512)         ## the painted sky all round, one of its ROWS
var band := 1.0                         ## how strong the river of stars is
var outer := 0.0                        ## how far under this world's water lies the water it floats in; 0: it floats in none
var sands := 0.0                        ## the same for the sand it stands on

var _from: Dictionary
var _to: Dictionary
var _t := 1.0
var _secs := 1.0
var _dome: MeshInstance3D
var _sky_mat: ShaderMaterial
var _pano_view: SubViewport
var _strip_rect: ColorRect
var _strip_mat: ShaderMaterial
var _strip := 0
var _strips := 64                       # one of them is painted every frame
var _mix := 1.0
var _rows := [0, 1, 2]                  # fading out, fading in, being painted
var _drift := 0.0
var _shade_view: SubViewport
var _shade_mat: ShaderMaterial
var _shade_for := Vector3.ZERO
var _lit := true
var _hold := 0                          # frames to wait so a whole-sky painting is not painted over


func _init() -> void:
	name = "Sky"


func _ready() -> void:
	if RenderingServer.get_video_adapter_type() == RenderingDevice.DEVICE_TYPE_CPU and not fine:
		pano.x = mini(pano.x, 2048)     # drawn without a graphics chip, for tests: half as fine will do
	_strips = maxi(8, pano.x / 64)
	light = lamp()
	add_child(light)
	env = air()
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)

	_dome = MeshInstance3D.new()
	var ball := SphereMesh.new()
	ball.radius = 1.0
	ball.height = 2.0
	ball.radial_segments = 64
	ball.rings = 32
	_dome.mesh = ball
	_dome.scale = Vector3.ONE * DOME
	_sky_mat = ShaderMaterial.new()
	_sky_mat.shader = load("res://shaders/sky.gdshader")
	_sky_mat.set_shader_parameter("u_wave_a", load("res://art/wave_a.png"))
	_sky_mat.set_shader_parameter("u_wave_b", load("res://art/wave_b.png"))
	_dome.material_override = _sky_mat
	_dome.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_dome.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(_dome)

	_pano_view = _painter(Vector2i(pano.x, pano.y * ROWS))
	_strip_mat = ShaderMaterial.new()
	_strip_mat.shader = load("res://shaders/clouds.gdshader")
	_strip_mat.set_shader_parameter("u_volume", load("res://art/volume.png"))
	_strip_rect = ColorRect.new()
	_strip_rect.material = _strip_mat
	_pano_view.add_child(_strip_rect)
	RenderingServer.global_shader_parameter_set("g_clouds", _pano_view.get_texture())

	_shade_view = _painter(Vector2i(512, 512))
	_shade_mat = ShaderMaterial.new()
	_shade_mat.shader = load("res://shaders/shade.gdshader")
	var r := ColorRect.new()
	r.material = _shade_mat
	r.size = Vector2(512, 512)
	_shade_view.add_child(r)
	RenderingServer.global_shader_parameter_set("g_shade", _shade_view.get_texture())
	apply()
	fill()


## The light and the air as the graphics chip has to know them: whatever changes here has it make other programs (see Kiln).
static func lamp() -> DirectionalLight3D:
	var l := DirectionalLight3D.new()
	l.shadow_enabled = true
	l.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	l.directional_shadow_max_distance = 170.0
	l.directional_shadow_split_1 = 0.055
	l.directional_shadow_split_2 = 0.16
	l.directional_shadow_split_3 = 0.42
	l.directional_shadow_blend_splits = true
	l.directional_shadow_fade_start = 0.86
	l.shadow_normal_bias = 1.4
	l.shadow_bias = 0.04
	l.shadow_blur = 1.8                   # with this the simpler filter looks like the finest one, see Quality.use()
	l.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_ONLY
	return l


static func air() -> Environment:
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color.BLACK
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color.BLACK
	e.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	e.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	e.glow_enabled = true
	e.glow_blend_mode = Environment.GLOW_BLEND_MODE_MIX
	e.glow_hdr_threshold = 0.0
	e.glow_bloom = 1.0
	e.glow_intensity = 1.0
	e.glow_strength = 1.0
	return e


func _painter(size: Vector2i) -> SubViewport:
	var v := SubViewport.new()
	v.size = size
	v.disable_3d = true
	v.use_hdr_2d = true
	v.transparent_bg = true
	v.render_target_clear_mode = SubViewport.CLEAR_MODE_NEVER
	v.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(v)
	return v


## Jump to an hour.
func set_hour(look: Dictionary) -> void:
	now = look
	_t = 1.0
	if is_node_ready():
		apply()
		fill()


## Turn slowly to an hour.
func sweep(look: Dictionary, seconds := 12.0) -> void:
	_from = now
	_to = look
	_t = 0.0
	_secs = maxf(seconds, 0.01)


func sweeping() -> bool:
	return _t < 1.0


## From where to where the light is on its way, and how far it has come. Empty when it stands.
func on_its_way() -> Array:
	return [_from, _to, _t, _secs] if sweeping() else []


## Lets it go on from there.
func go_on(way: Array) -> void:
	_from = way[0]
	_to = way[1]
	_t = way[2]
	_secs = way[3]


func _process(delta: float) -> void:
	clock = fmod(clock + delta, ROUND)
	RenderingServer.global_shader_parameter_set("g_time", clock)
	if _t < 1.0:
		_t = minf(1.0, _t + delta / _secs)
		now = Hours.blend(_from, _to, smoothstep(0.0, 1.0, _t))
		apply()
	_drift += delta * (0.004 + 0.012 * now.wind)
	if not RenderingServer.render_loop_enabled:
		return      # nothing is being drawn (tests): a strip painted now would be lost
	if _hold > 0:
		_hold -= 1
	else:
		_paint(1)


## Everything that has to know where the picture is taken from.
func follow(eye: Vector3) -> void:
	_dome.position = eye
	RenderingServer.global_shader_parameter_set("g_eye", eye)


func apply() -> void:
	var g := RenderingServer.global_shader_parameter_set
	sun = Hours.sun_dir(now.sun)
	g.call("g_sun_dir", sun)
	g.call("g_sun_col", now.sun_col)
	g.call("g_zenith", now.zenith)
	g.call("g_mid", now.mid)
	g.call("g_horizon", now.horizon)
	g.call("g_glow", now.glow)
	g.call("g_haze", now.haze)
	g.call("g_amb_up", now.amb_up * FILL)
	g.call("g_amb_side", now.amb_side * FILL)
	g.call("g_amb_down", now.amb_down * FILL)
	g.call("g_sky", Vector4(now.stars, dome_radius, now.moon, water_level))
	g.call("g_lamps", now.lamps)
	World.evening = now.lamps
	if is_inside_tree():
		get_tree().call_group("evening", "evening", now.lamps)
	g.call("g_sea", now.sea)
	g.call("g_sea_deep", now.sea_deep)
	g.call("g_sea_clear", now.sea_clear)
	g.call("g_weather", Vector4(now.wind, now.wet, now.snow, now.drift))
	var c: Vector3 = now.sun_col
	var top := maxf(c.x, maxf(c.y, c.z))
	_lit = top > 0.004 and sun.y > 0.005
	light.visible = _lit
	if _lit:
		light.light_color = Color(c.x / top, c.y / top, c.z / top).linear_to_srgb()
		light.light_energy = top / PI * smoothstep(0.005, 0.05, sun.y)
		light.look_at_from_position(Vector3.ZERO, -sun, Vector3.UP if absf(sun.y) < 0.99 else Vector3.RIGHT)
	_sky_mat.set_shader_parameter("u_band", band)
	_sky_mat.set_shader_parameter("u_outer", outer)
	_sky_mat.set_shader_parameter("u_sands", sands)
	env.glow_mix = clampf(now.bloom * 2.2, 0.0, 0.5)
	if _shade_for == Vector3.ZERO or sun.angle_to(_shade_for) > 0.004:     # the angle to ZERO is 0
		_shade_for = sun
		_shade_mat.set_shader_parameter("u_dir", sun)
		_shade_view.render_target_update_mode = SubViewport.UPDATE_ONCE


## Redraw the hill shade even though the sun has not moved: the land under it is new.
func refresh_shade() -> void:
	_shade_for = Vector3.ZERO
	apply()


## Paint a whole sky at once: when a world opens, or for a still picture.
func fill() -> void:
	_strip = 0
	_hold = 2
	_strip_to(_rows[1], 0.0, 1.0)
	_mix = 1.0
	_show()


func _paint(count: int) -> void:
	_strip_to(_rows[2], float(_strip) / _strips, float(_strip + count) / _strips)
	_strip += count
	_mix = minf(1.0, _mix + float(count) / _strips)
	if _strip >= _strips:
		_strip = 0
		_mix = 0.0
		_rows = [_rows[1], _rows[2], _rows[0]]
	_show()


## All strips of one sky are painted from the moment its first one was, or they would not meet.
func _strip_to(row: int, x0: float, x1: float) -> void:
	if x0 == 0.0:
		var c: Vector3 = now.cloud
		_strip_mat.set_shader_parameter("u_cloud", Vector4(c.x, c.y, c.z, _drift))
		_strip_mat.set_shader_parameter("u_sun", now.cloud_sun)
		_strip_mat.set_shader_parameter("u_amb", now.cloud_amb)
		_strip_mat.set_shader_parameter("u_dir", Vector3(sun.x, maxf(sun.y, 0.03), sun.z).normalized())
		_strip_mat.set_shader_parameter("u_cirrus", now.cirrus)
	_strip_mat.set_shader_parameter("u_strip", Vector2(x0, x1))
	var a := roundi(x0 * pano.x)
	var b := roundi(x1 * pano.x)
	_strip_rect.position = Vector2(a, row * pano.y)
	_strip_rect.size = Vector2(b - a, pano.y)
	_pano_view.render_target_update_mode = SubViewport.UPDATE_ONCE


func _show() -> void:
	var w := Vector3.ZERO
	w[_rows[0]] = 1.0 - _mix
	w[_rows[1]] = _mix
	RenderingServer.global_shader_parameter_set("g_clouds_w", w)
