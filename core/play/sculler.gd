class_name Sculler
extends Node3D
## The long oar over the stern of Weiniang's ferry, and how she goes with it: from side to side about its pin, the blade turning over at
## each end, her hands never leaving it. World 2's ferry has one, and so has the giant one that rows past outside World 1.

const LOOK := {robe = 0x4B6A5A, under = 0xDDD6C2, trim = 0x8FA58E, hat = "wide", hat_col = 0xB59F6C, hair = 0x3A3633, age = 0.6, cut = "short", legs = 0x3C4A48, sash = 0x7A6244, eyes = "narrow", brows = "soft"}
const SWING := 0.12                   ## radians the oar goes to either side
const FEATHER := 0.55                 ## and turns over
const TOWARDS := -0.75                ## how far she is turned from the bow to the oar

var push := 0.0                       ## -1..1: to which side she leans on it just now, for the boat to feel it

var _stand: Vector3
var _hold: Array[Vector3] = []        # the left hand, the right hand
var _loom: Vector3


## boat: the ferry's own data. drawn: the oar as something to look at.
func _init(boat: PropData, drawn: Node3D) -> void:
	var marks: Dictionary = PropData.of("ferry_oar").marks
	name = "Oar"
	position = boat.marks.pin.origin
	_stand = boat.marks.stand.origin
	_hold.assign([marks.hold.origin, marks.hold2.origin])
	_loom = -_hold[0].normalized()
	add_child(drawn)


## A moment of a stroke, 0..1, there and back. on: 0 lies still, 1 rows. Returns where she stands on the boat, and how.
func go(stroke: float, on := 1.0) -> Transform3D:
	push = sin(stroke * TAU) * on
	basis = Basis(Vector3.UP, -push * SWING) * Basis(_loom, cos(stroke * TAU) * FEATHER * on)
	return Transform3D(Basis(Vector3.UP, TOWARDS - push * 0.12), _stand + Vector3(push * 0.10, 0.0, 0.0))


## Where her hands have hold of it when she stands like this, as she herself sees it: for Figure.holds.
func grips(her: Transform3D) -> Array[Vector3]:
	var see := her.affine_inverse() * transform
	return [see * _hold[0], see * _hold[1]]
