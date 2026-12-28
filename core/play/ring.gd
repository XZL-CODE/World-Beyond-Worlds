class_name Rings
extends Node3D
## Rings of light to pass through in order, on foot, by boat or in the air.

signal passed(index: int)
signal finished
signal failed

var time_limit := 0.0                ## seconds for the whole course; 0 for no hurry


## Where each ring hangs and which way it faces (its -z is the way through).
func lay(_rings: Array[Transform3D], _radius := 2.4) -> void:
	pass


func start() -> void:
	pass
