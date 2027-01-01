class_name Post
extends CanvasLayer
## The print the finished picture is made into. Sits over the 3D view and under every menu.

const PRINT := 1.0                        ## how much lighter than life the prints are
const UPSCALE := 1.75                     ## MetalFX enlargement before the full-size print
const SCREEN := preload("res://shaders/post.gdshader")

static var _direct: Shader
var _drawing := false
var picture: SubViewport
var mat: ShaderMaterial
var paper := 0.0: set = _set_paper        ## 1 is blank paper
var passing := 0.0                         ## looking through moving glass
var faint := 0.0                           ## the flame is going out
var ink := 0.0                             ## brush and wash instead of light
var exposure := 1.0                        ## on top of the hour's own
var indoors := 0.0                         ## eyes that have grown used to a room, see core/play/room.gd


func _init() -> void:
	layer = -1
	name = "Post"
	mat = ShaderMaterial.new()
	mat.shader = SCREEN
	mat.set_shader_parameter("u_noise", load("res://art/noise.png"))
	var r := ColorRect.new()
	r.set_anchors_preset(Control.PRESET_FULL_RECT)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.material = mat
	add_child(r)


func _ready() -> void:
	if Quality.supports_metal_high():
		RenderingServer.frame_pre_draw.connect(_before_draw)
		RenderingServer.frame_post_draw.connect(_restore_window)


func _exit_tree() -> void:
	if RenderingServer.frame_pre_draw.is_connected(_before_draw):
		RenderingServer.frame_pre_draw.disconnect(_before_draw)
		RenderingServer.frame_post_draw.disconnect(_restore_window)
		_restore_window()


## On High, read the HDR picture directly. This avoids a second copy of the
## entire window. The print, grain and all the lettering still run at full size.
func _before_draw() -> void:
	var window := get_window()
	if not visible or not Quality.high_view(window):
		if picture:
			picture.render_target_update_mode = SubViewport.UPDATE_DISABLED
			picture.queue_free()
			picture = null
			mat.set_shader_parameter("u_screen", null)
			mat.shader = SCREEN
		return

	var camera := window.get_camera_3d()
	if window.disable_3d or not camera or window.size.x < 2 or window.size.y < 2:
		return

	if not picture:
		if not _direct:
			_direct = Shader.new()
			_direct.code = "#define DIRECT_PICTURE\n" + SCREEN.code
		picture = SubViewport.new()
		picture.gui_disable_input = true
		picture.use_hdr_2d = true
		Quality.set_scaler(picture, true)
		add_child(picture)
		RenderingServer.viewport_set_measure_render_time(picture.get_viewport_rid(), true)
		mat.shader = _direct
		mat.set_shader_parameter("u_screen", picture.get_texture())

	# A camera can change during a journey or when taking a photograph. Keep it
	# on the window for picking and sound, but draw it just once, into the print.
	picture.render_target_update_mode = SubViewport.UPDATE_ONCE
	RenderingServer.viewport_attach_camera(picture.get_viewport_rid(), camera.get_camera_rid())
	RenderingServer.viewport_set_disable_3d(window.get_viewport_rid(), true)
	_drawing = true

	var scale := window.scaling_3d_scale
	var fraction := minf(1.0, scale * UPSCALE)
	var size := Vector2i((Vector2(window.size) * fraction).ceil())
	var k := Quality.whole(size, scale / fraction)
	if picture.size != size:
		picture.size = size
	if not is_equal_approx(picture.scaling_3d_scale, k):
		picture.scaling_3d_scale = k
	# Godot divides the threshold by the width of the viewport.
	picture.mesh_lod_threshold = window.mesh_lod_threshold * size.x / window.size.x


func _restore_window() -> void:
	if not _drawing:
		return
	_drawing = false
	var window := get_window()
	RenderingServer.viewport_set_disable_3d(window.get_viewport_rid(), window.disable_3d)


func _set_paper(v: float) -> void:
	paper = v


func apply(look: Dictionary) -> void:
	mat.set_shader_parameter("u_exposure", look.exposure * exposure * PRINT * lerpf(1.0, 1.45, indoors))
	mat.set_shader_parameter("u_saturation", look.saturation)
	mat.set_shader_parameter("u_shade", look.shade)
	mat.set_shader_parameter("u_tint", look.tint)
	mat.set_shader_parameter("u_paper", paper)
	mat.set_shader_parameter("u_pass", passing)
	mat.set_shader_parameter("u_faint", faint)
	mat.set_shader_parameter("u_ink", ink)
