class_name Vista
extends Node3D
## A place to stand and look. Stepping onto it for the first time shows two lines of a poem (text "<world>.vista.<id>.1", ".2").

var id := ""
var world: World
var toward := Vector3.ZERO           ## what there is to see


func _init(vista_id := "") -> void:
	id = vista_id
	name = "Vista_" + vista_id
