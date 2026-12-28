class_name Hush
extends Node3D
## The places that have gone silent. Keeps the map g_hush (1 = no colour) and the shades that drift there.

signal cleared(id: String)

const SIZE := 256

var world: World


## A silent place with so many shades in it. Already cleared ones (Game.has("hush", id)) do not come back.
func add(_id: String, _at: Vector3, _radius: float, _shades := 3) -> void:
	pass


## Its colour comes back in a ring from here.
func clear(_id: String, _from := Vector3.INF) -> void:
	pass


## How silent it is here, 0..1.
func at(_p: Vector3) -> float:
	return 0.0
