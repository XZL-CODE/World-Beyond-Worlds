class_name Mats
extends RefCounted
## One material per kind, shared by everything made of it. A world may put its own in with Mats.set_kind().

static var _made: Dictionary = {}


static func of(kind: String) -> Material:
	if not _made.has(kind):
		var m := ShaderMaterial.new()
		m.shader = load("res://shaders/solid/%s.gdshader" % kind)
		_made[kind] = m
	return _made[kind]


static func set_kind(kind: String, m: Material) -> void:
	_made[kind] = m


## The mesh of a prop level with its materials in place. Leaves of the finest level let the lens look through them.
static func dress(data: PropData, level := 0) -> ArrayMesh:
	var mesh := data.levels[level]
	if mesh.get_surface_count() > 0 and mesh.surface_get_material(0) == null:
		for i in mesh.get_surface_count():
			mesh.surface_set_material(i, of(near(data.kinds[level][i], level)))
	return mesh


## The kind of material that a surface wears close by.
static func near(kind: String, level: int) -> String:
	return kind + "_near" if level == 0 and kind in ["leaf", "clockmoon_leaf", "inkleaf"] else kind
