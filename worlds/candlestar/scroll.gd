extends OmniLight3D
## The day of the painted world: it comes through the paper of its scroll and lights what stands around it, by night as by day.
## As bright to the eye in every hour, however wide the picture opens itself.

const DAY := 0.36                     ## how brightly the paper shines, on the finished picture

var _world: World
var _little: Tiny


func _init(world: World, little: Tiny) -> void:
	_world = world
	_little = little
	light_color = Color(1.0, 0.94, 0.83)
	omni_range = 5.0
	omni_attenuation = 1.4
	light_specular = 0.2
	(Mats.of("inkscroll") as ShaderMaterial).set_shader_parameter("u_strokes", load("res://worlds/inkcloud/strokes.png"))


func _process(_delta: float) -> void:
	var k: float = 1.0 / _world.sky.now.get("exposure", 1.0)
	light_energy = 0.7 * k
	(Mats.of("inkscroll") as ShaderMaterial).set_shader_parameter("u_day", DAY * k)
	_little.tell("u_day", DAY * k)
