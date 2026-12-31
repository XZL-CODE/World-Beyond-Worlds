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
@export var rooms: Array[Dictionary] = []            ## where one is indoors: {at, size, round}, standing on their origin

var _firm := false


static func of(name: String) -> PropData:
	var d: PropData = load("res://props/%s.res" % name)
	if d and not d._firm:
		# rocks, floes and bridges come as thin shells, some of them inside out: solid from both sides, or one could walk in
		d._firm = true
		for s in d.shapes:
			if s is ConcavePolygonShape3D:
				s.backface_collision = true
	return d


static func exists(name: String) -> bool:
	return ResourceLoader.exists("res://props/%s.res" % name)
