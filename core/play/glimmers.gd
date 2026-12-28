class_name Glimmers
extends Node3D
## All the glimmers of a world, drawn as one. Each is a mote of light that drifts, comes when the traveller is near and
## sings one note higher than the last when it is taken.

signal taken(id: String, at: Vector3)

var world: World


## One glimmer. The id must stay the same between visits.
func add(_id: String, _at: Vector3) -> void:
	pass


## A trail of them: count glimmers along the points, height metres above the ground (or on the points if ground is false).
func trail(_id: String, _points: PackedVector3Array, _count: int, _height := 0.8, _ground := true) -> void:
	pass


## How many are left within reach of a place.
func left(_at: Vector3, _radius: float) -> int:
	return 0
