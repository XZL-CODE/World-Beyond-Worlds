class_name Keepsake
extends Node3D
## A bottle, shell or teacup with a small world inside. E steps into it.

var id := ""
var world: World
var prop := "bottle"
var depth := 1


func _init(keep_id := "", model := "bottle", how_deep := 1) -> void:
	id = keep_id
	prop = model
	depth = how_deep
