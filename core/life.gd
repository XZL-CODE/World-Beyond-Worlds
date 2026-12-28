class_name Life
extends Node3D
## The small lives and weather around the traveller: birds, butterflies, fish, fireflies, drifting leaves, rain, snow, dust.
## A world says what it has in life(): {gulls = 14, butterflies = 20, leaves = 0.3, fireflies = 60 ...}; the hour decides what is out.

var world: World


func setup(_w: World, _what: Dictionary) -> void:
	pass
