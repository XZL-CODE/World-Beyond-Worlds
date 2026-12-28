class_name Sheet
extends ColorRect
## A piece of paper. The paper itself lies MARGIN inside this rect; its shadow uses the rest.

const MARGIN := 26.0


## torn: which edges are torn (left, top, right, bottom).
static func make(torn := Vector4.ONE, tint := Ink.PAPER, rough := 1.0) -> Sheet:
	var s := Sheet.new()
	s.material.set_shader_parameter("u_torn", torn)
	s.material.set_shader_parameter("u_colour", tint)
	s.material.set_shader_parameter("u_rough", rough)
	return s


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	material = ShaderMaterial.new()
	material.shader = load("res://shaders/ui_paper.gdshader")
	material.set_shader_parameter("u_noise", load("res://art/noise.png"))
	material.set_shader_parameter("u_margin", MARGIN)


## Lays the paper over this rect.
func cover(r: Rect2) -> void:
	position = r.position - Vector2.ONE * MARGIN
	size = r.size + Vector2.ONE * MARGIN * 2.0
	material.set_shader_parameter("u_size", size)


## A round window in it, through which one sees what lies beneath.
func open_window(at: Vector2, radius: float) -> void:
	material.set_shader_parameter("u_window", Vector3(at.x - position.x, at.y - position.y, radius))
