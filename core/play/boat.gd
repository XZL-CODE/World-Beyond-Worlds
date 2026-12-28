class_name Boat
extends Node3D
## A small boat the traveller can take anywhere there is water. Forward sails, left and right steer, E steps ashore.

signal boarded
signal left_boat(at: Vector3)

var world: World
var manned := false
var speed := 0.0


## Puts it on the water here.
func moor(at: Vector3, yaw := 0.0) -> void:
	position = at
	rotation.y = yaw
