class_name Peak
extends Node3D
## A high place worth the climb: a cairn, and a pole with a pennant that can be seen from far below. It is pale until somebody has stood
## there; from then on it flies the traveller's own colour. The name is text "<world>.peak.<id>", what one thinks up there "….line".

const NEAR := 2.6                     ## metres from the cairn at which one is there

var id := ""
var world: World
var size := 1.0

func _init(peak_id := "", size_ := 1.0) -> void:
	id = peak_id
	size = size_
	name = "Peak_" + peak_id
