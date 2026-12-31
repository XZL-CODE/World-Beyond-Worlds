class_name Prop
extends Node3D
## A finished model standing in the world: its levels of detail, its solid parts, its lights, its marks.
##   var house := Prop.make("house_a");  add_child(house);  house.at("door")

class Glow extends OmniLight3D:
	## A lantern's light. The sky tells all of them how far the evening has come.
	var full := 1.0
	var lit := 1.0
	var by_day := 0.08                   ## what is left of it in broad daylight
	var daylight := false                ## it is the day itself, that comes in at a window
	func _ready() -> void:
		evening(World.evening)
	func evening(k: float) -> void:
		light_energy = full * (1.0 - 0.93 * k) if daylight else full * lit * maxf(by_day, lerpf(0.08, 1.0, k) * smoothstep(0.0, 0.1, k))
		visible = light_energy > 0.01

const SHARED := 2.6                  ## metres within which the windows of a house share one light

var data: PropData
var meshes: Array[MeshInstance3D] = []
var body: StaticBody3D
var glows: Array[Glow] = []


static func make(prop: String, solid := true, shadows := true) -> Prop:
	var p := Prop.new()
	p.name = prop
	p.data = PropData.of(prop)
	for i in p.data.levels.size():
		var m := MeshInstance3D.new()
		m.mesh = Mats.dress(p.data, i)
		if i > 0:
			m.visibility_range_begin = p.data.from[i]
			m.visibility_range_begin_margin = 1.0
		if i + 1 < p.data.levels.size():
			m.visibility_range_end = p.data.from[i + 1]
			m.visibility_range_end_margin = 1.0
		if not shadows:
			m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		p.add_child(m)
		p.meshes.append(m)
	if solid and not p.data.shapes.is_empty():
		p.body = StaticBody3D.new()
		p.body.collision_layer = 2
		p.body.collision_mask = 0
		for i in p.data.shapes.size():
			var c := CollisionShape3D.new()
			c.shape = p.data.shapes[i]
			c.transform = p.data.shape_at[i]
			p.body.add_child(c)
		p.add_child(p.body)
	for l in _lamps(p.data):
		var g := Glow.new()
		g.by_day = 1.0 if l.kind == "always" else 0.0      # nobody would see it, and it costs as much as at night
		g.daylight = l.kind == "day"
		g.position = l.at
		g.light_color = l.color
		g.omni_range = l.reach * (1.0 if l.kind != "window" else 0.85 if l.at.y < 4.0 else 0.65)      # from up there none falls on the ground
		g.full = l.energy
		g.omni_attenuation = 1.4
		g.shadow_enabled = false
		g.light_specular = 0.4
		g.distance_fade_enabled = true
		g.distance_fade_begin = 60.0
		g.distance_fade_length = 20.0
		g.add_to_group("evening")
		p.add_child(g)
		p.glows.append(g)
	return p


## The lamps of a model, but windows right beside or above each other share one light, the lowest of them, whose light lies on the ground.
## A light costs as much of the graphics chip's time as it covers of the picture, and one house can have fourteen windows.
static func _lamps(d: PropData) -> Array[Dictionary]:
	var row := d.lamps.duplicate()
	row.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.at.y < b.at.y)
	var out: Array[Dictionary] = []
	for l: Dictionary in row:
		var near := out.filter(func(o: Dictionary) -> bool: return o.kind == "window" and l.kind == "window" and o.at.distance_to(l.at) < SHARED)
		if near.is_empty():
			out.append(l.duplicate())
		else:
			near[0].energy += l.energy * 0.25
	return out


## A grey box for a model that is still being made; every mark is where it stands.
static func stand_in(prop: String) -> Prop:
	var p := Prop.new()
	p.name = prop
	p.data = PropData.new()
	p.data.bounds = AABB(Vector3(-0.5, 0, -0.5), Vector3.ONE)
	var box := BoxMesh.new()
	box.size = Vector3.ONE
	var m := MeshInstance3D.new()
	m.mesh = box
	m.position.y = 0.5
	p.add_child(m)
	p.meshes.append(m)
	missing[prop] = missing.get(prop, 0) + 1
	return p


static var missing: Dictionary = {}          ## names of models that did not exist when they were wanted


## Where a mark of the model is in the world.
func at(mark: String) -> Transform3D:
	return global_transform * data.marks.get(mark, Transform3D())


func has_mark(mark: String) -> bool:
	return data.marks.has(mark)


## Dark until kindled: 0 out, 1 burning. Works on every PAPER and GLOW part and every light of the model.
func set_lit(k: float) -> void:
	for m in meshes:
		m.set_instance_shader_parameter("i_lit", k)
	for g in glows:
		g.lit = k
		g.evening(World.evening)


func set_tint(c: Color) -> void:
	for m in meshes:
		m.set_instance_shader_parameter("i_tint", c)
