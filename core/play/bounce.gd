class_name Bounce
extends Node3D
## Something soft that throws you up: a drum, a mushroom, a cloud pad.

var radius := 1.2
var height := 6.0                    ## how high it throws
var prop := ""                       ## model to show; empty for one the world has placed itself


func _init(r := 1.2, h := 6.0, model := "") -> void:
	radius = r
	height = h
	prop = model
