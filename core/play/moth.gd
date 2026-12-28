class_name Moth
extends Node3D
## The white moth of light that is left when a shade opens. Circles upward and fades.

const LIVES := 4.2

var _t := 0.0
var _from := Vector3.ZERO
var _turn := 0.0
var _look: MeshInstance3D


static func rise(parent: Node, at: Vector3) -> void:
	var m := Moth.new()
	m._from = at
	m._turn = randf() * TAU
	parent.add_child(m)


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_look = Quads.show(Quads.cloud(2), "moth", AABB(Vector3(-0.4, -0.4, -0.4), Vector3(0.8, 0.8, 0.8)), 3)
	add_child(_look)
	_process(0.0)


func _process(delta: float) -> void:
	_t += delta
	var k := _t / LIVES
	if k >= 1.0:
		queue_free()
		return
	var a := _turn + _t * 2.3
	var r := 0.9 * smoothstep(0.0, 0.5, k)
	var at := _from + Vector3(cos(a) * r, 5.2 * k * k + 1.1 * k + 0.12 * sin(_t * 9.0), sin(a) * r)
	global_position = at
	rotation = Vector3(0.75, -a - PI, 0.2 * sin(_t * 5.0))
	_look.set_instance_shader_parameter("i_show", smoothstep(0.0, 0.08, k) * smoothstep(1.0, 0.7, k))
