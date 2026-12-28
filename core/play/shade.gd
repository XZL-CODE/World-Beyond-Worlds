class_name Shade
extends CharacterBody3D
## An ink blot with two pale eyes. Drifts, notices, follows, lunges; comes apart in the traveller's light.

signal gone(shade: Shade)

var world: World
var home := Vector3.ZERO
var roam := 9.0
var life := 2


## The traveller's light reached it.
func struck(_power: int, _from: Vector3) -> void:
	pass
