class_name PropData
extends Resource
## A finished model: what tools/bake/kit.py made, packed by tools/pack_mesh.gd.

@export var levels: Array[ArrayMesh] = []            ## finest first
@export var from := PackedFloat32Array()             ## metres at which each level takes over
@export var kinds: Array[PackedStringArray] = []     ## material of each surface, per level
@export var shapes: Array[Shape3D] = []
@export var shape_at: Array[Transform3D] = []
@export var lamps: Array[Dictionary] = []            ## {kind, at, color, energy, reach}
@export var marks: Dictionary = {}                   ## name -> Transform3D
@export var bounds := AABB()


static func of(name: String) -> PropData:
	return load("res://props/%s.res" % name)


static func exists(name: String) -> bool:
	return ResourceLoader.exists("res://props/%s.res" % name)
