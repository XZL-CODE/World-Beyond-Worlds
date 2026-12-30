class_name Mats
extends RefCounted
## One material per kind, shared by everything made of it. A world may put its own in with Mats.set_kind().

## Kinds that share one program, and the number that tells it which of them it draws: for most those of shaders/lib/solid.gdshaderinc.
## On a first start the graphics chip's compiler takes seconds for each program, so there should be few. crowd_: thousands of copies.
enum {WOOD, STONE, ROCK, PLASTER, TILE, METAL, ROPE, PAINT, GLOW, BARK, CLOTH, PAPER, GROUNDED, SNOW}     ## as in shaders/lib/solid.gdshaderinc
const SHARED := {
	"wood": ["built", WOOD], "stone": ["built", STONE], "rock": ["built", ROCK], "plaster": ["built", PLASTER], "tile": ["built", TILE],
	"metal": ["built", METAL], "rope": ["built", ROPE], "paint": ["built", PAINT], "glow": ["built", GLOW], "bark": ["built", BARK],
	"cloth": ["sheets", CLOTH], "paper": ["sheets", PAPER],
	"clockmoon_bark": ["many", BARK], "clockmoon_rock": ["many", ROCK], "clockmoon_snow": ["many", SNOW],
	"clockmoon_leaf": ["leaf_many"], "clockmoon_leaf_near": ["leaf_many_near"],
	"inkbrush": ["inkbrush", 0], "cinnabar": ["inkbrush", 1], "sandfall_earth": ["sandfall_built", 0], "sandfall_ruin": ["sandfall_built", 1],
	"crowd_bark": ["many", BARK], "crowd_rock": ["many", GROUNDED], "crowd_leaf": ["leaf_many"], "crowd_leaf_near": ["leaf_many_near"],
}

static var _made: Dictionary = {}


static func of(kind: String) -> Material:
	if not _made.has(kind):
		var m := ShaderMaterial.new()
		var by: Array = SHARED.get(kind, [kind])
		m.shader = load("res://shaders/solid/%s.gdshader" % by[0])
		if by.size() > 1:
			m.set_shader_parameter("u_kind", by[1])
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
