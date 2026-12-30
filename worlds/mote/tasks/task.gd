extends Node3D
## What there is to do in a mote world. One of the files beside this one, chosen by the seed.
##   lay()     puts its things down, before the ways are surveyed
##   begin()   the traveller has arrived
##   goal()    what World.goals() wants to know: text, at, and to have most where they apply

signal met

const Mote := preload("res://worlds/mote/world.gd")
const WARM := Color(1.0, 0.72, 0.38)

var world: Mote
var over := false
var _meant: Variant = null            ## which of the things that are left the goal points to


func lay() -> void:
	pass


func begin() -> void:
	pass


func goal() -> Dictionary:
	return {}


func done() -> bool:
	return over


## Everything has been done.
func finish() -> void:
	if not over:
		over = true
		met.emit()


## Where the goal points to: one of the places that are left, {which: where}. A climb counts three times.
func next_of(left: Dictionary) -> Vector3:
	var far := {}
	for k: Variant in left:
		far[k] = ((left[k] - world.player.global_position) * Vector3(1, 3, 1)).length()
	_meant = World.stay(_meant, far)
	return left[_meant]


## The traveller's feet are this near, on about the same height.
func reached(at: Vector3, metres: float, tall := 2.6) -> bool:
	var p := world.player
	if p == null or p.held:
		return false
	var d := p.global_position - at
	return absf(d.y) < tall and Vector2(d.x, d.z).length() < metres


## A small light one can walk into, with a thread above it so that it is seen from far.
func glow(at: Vector3, color := WARM, wide := 0.7, thread := 5.0) -> Node3D:
	var n := Node3D.new()
	n.position = at
	add_child(n)
	n.add_child(Fx.gleam(Color(color, 0.9), wide, 0.3))
	if thread > 0.0:
		var c := Fx.column(Color(color, 0.7), 0.35, thread)
		c.set_instance_shader_parameter("i_on", 0.5)
		n.add_child(c)
	return n


## A stone that hangs in the air, flat on top; at is the middle of its upper side.
func stone(at: Vector3, wide: float, turn := 0.0) -> Prop:
	var size := wide / 4.8
	var p := world.put("inkcloud_step_%d" % (hash(at) % 3), at, turn, size)
	if p:
		for m in p.meshes:
			m.material_override = Mats.of(world.stone())
	return p
