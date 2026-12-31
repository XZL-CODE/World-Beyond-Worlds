class_name Post
extends CanvasLayer
## The print the finished picture is made into. Sits over the 3D view and under every menu.

const PRINT := 1.0                        ## how much lighter than life the prints are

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
	mat.shader = load("res://shaders/post.gdshader")
	mat.set_shader_parameter("u_noise", load("res://art/noise.png"))
	var r := ColorRect.new()
	r.set_anchors_preset(Control.PRESET_FULL_RECT)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.material = mat
	add_child(r)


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
