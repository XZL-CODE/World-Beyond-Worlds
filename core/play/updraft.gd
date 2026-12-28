class_name Updraft
extends Node3D
## A column of rising air: an open umbrella is lifted in it.

var radius := 3.0
var height := 24.0
var strength := 9.0                  ## metres per second at the bottom
var on := true


func _init(r := 3.0, h := 24.0, s := 9.0) -> void:
	radius = r
	height = h
	strength = s
