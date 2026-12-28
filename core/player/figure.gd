class_name Figure
extends Node3D
## A small person, made and moved in code: paper-mask face, dot eyes, robe. The traveller and everyone they meet.
## Stands on its origin and faces -z.

const LOOK := {
	robe = 0x2F4550, under = 0xD9CFB8, trim = 0x8A7B5C, skin = 0xF1E8D6, hair = 0x1C1A1A, hat = "",      # hat: "" straw hood scarf bun cap
	size = 1.0, girth = 1.0, age = 0.4, scarf = 0, hold = "", pack = "", beard = false,                 # hold: "" lantern staff fan broom brush basket cup
}

var speed := 0.0                     ## metres per second over the ground: the gait follows it
var climb := 0.0                     ## metres per second upward
var grounded := true
var state := "walk"                  ## walk air glide swim dash fly ride sit sleep kneel row
var lean := Vector2.ZERO             ## x turning, y speeding up: -1..1
var gaze := Vector3.INF              ## a point to look at, or INF


static func traveller() -> Figure:
	return make({robe = 0x33454B, scarf = 0xC8321E, hat = "straw", hold = "lantern", pack = "umbrella"})


static func make(look := {}) -> Figure:
	var f := Figure.new()
	var l := LOOK.duplicate()
	l.merge(look, true)
	f._build(l)
	return f


func _build(l: Dictionary) -> void:
	var m := MeshInstance3D.new()
	var c := CapsuleMesh.new()
	c.radius = 0.28
	c.height = 1.5 * l.size
	m.mesh = c
	m.position.y = 0.75 * l.size
	var s := StandardMaterial3D.new()
	s.albedo_color = Color.hex((int(l.robe) << 8) | 0xFF)
	m.material_override = s
	add_child(m)


## A gesture over whatever the body is doing: pulse charge pick wave bow hurt cheer kindle nod point
func play(_gesture: String) -> void:
	pass


## Lantern lit, umbrella open and so on: "lantern" 0..1, "umbrella" 0..1
func show_thing(_thing: String, _amount: float) -> void:
	pass


## Where a hand is ("left", "right"), or the head ("head"), in the world.
func point(_which: String) -> Vector3:
	return global_position + Vector3(0, 1.0, 0)
