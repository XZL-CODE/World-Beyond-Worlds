extends Node3D
## The painted sky of the Candlestar Sea: stars, constellations, the flame, the paper of the lantern.
## One shader function draws it on a dome and mirrors it in the sea and in the salt pools (shaders/candlestar_heaven.gdshaderinc);
## this node keeps all three in step with the hour.
##   heavens.set_sign("whale", 1.0)          brighten a constellation
##   heavens.set_sign("whale", 1.0, 0.4)     with only this much of its line drawn
##   heavens.star("whale", 3)                the direction of one of its stars

const SIGNS: Array[String] = ["float", "tray", "hourglass", "globe", "scroll", "whale", "crane", "dragon"]
const RADIUS := 2400.0

var land: LandData

var _dome: MeshInstance3D
var _mats: Array[ShaderMaterial] = []
var _signs := PackedVector4Array()
var _shown := {}


func _init(data: LandData) -> void:
	name = "Heavens"
	land = data
	for s in SIGNS:
		_signs.append(Vector4(1, 1, 0, 0))
	var ball := SphereMesh.new()
	ball.radius = RADIUS
	ball.height = RADIUS * 2.0
	ball.radial_segments = 48
	ball.rings = 24
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/candlestar_heaven.gdshader")
	m.render_priority = -1
	_dome = MeshInstance3D.new()
	_dome.mesh = ball
	_dome.material_override = m
	_dome.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_dome.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(_dome)
	tell(m)


## A material that shows this sky too.
func tell(m: ShaderMaterial) -> void:
	m.set_shader_parameter("u_stars", load("res://worlds/candlestar/stars.png"))
	m.set_shader_parameter("u_ink", load("res://worlds/candlestar/ink.png"))
	m.set_shader_parameter("u_signs", _signs)
	_mats.append(m)
	_shown = {}


func follow(eye: Vector3) -> void:
	_dome.position = eye


## Takes the hour's own values: river of stars, nebula, paper and gold; the flame; the colour of the paper.
func apply(look: Dictionary) -> void:
	if _shown.get("heaven") == look.heaven and _shown.get("flame") == look.flame and _shown.get("paper") == look.paper:
		return
	_shown = {heaven = look.heaven, flame = look.flame, paper = look.paper}
	for m in _mats:
		m.set_shader_parameter("u_heaven", look.heaven)
		m.set_shader_parameter("u_flame", look.flame)
		m.set_shader_parameter("u_paper", look.paper)


func set_sign(sign_name: String, bright: float, drawn := 1.0) -> void:
	_signs[SIGNS.find(sign_name)] = Vector4(bright, drawn, 0, 0)
	for m in _mats:
		m.set_shader_parameter("u_signs", _signs)


## The shadow of whoever carries the lantern (bearer.gd): its picture, where on the paper and how large, seen from where and how much.
func shade(picture: Texture2D, at: Vector4, eye: Vector4) -> void:
	for m in _mats:
		m.set_shader_parameter("u_bearer", picture)
		m.set_shader_parameter("u_bearer_at", at)
		m.set_shader_parameter("u_bearer_eye", eye)


func star(sign_name: String, index: int) -> Vector3:
	return land.lines["sky_" + sign_name][index]
