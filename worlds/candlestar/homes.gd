extends Node3D
## The street of homes: a lantern for everyone the traveller has helped, in whatever world, and beside it a quiet copy of them with one line.
## Nothing stands where a light would be missing.

const WHO := {
	isles = ["deng", "zhou", "man", "yan", "heng", "li"], celadon = ["weiniang", "chabo", "aniu", "yisheng", "su"],
	sandfall = ["shasha", "tuoling", "laotuo", "jing", "liu"], clockmoon = ["geng", "xiaohan", "dahan", "lichun", "macaque", "aqiao", "fox"],
	inkcloud = ["diandian", "shiju", "yangui", "liubai"]}
const SIT: Array[String] = ["deng", "yisheng", "tuoling", "geng", "liubai"]      ## the old ones, and those who sit at home, too
const KNEEL: Array[String] = ["yan", "su", "shasha", "liu", "xiaohan"]           ## over something on the ground
const NEAR := 46.0                    ## metres at which they breathe and look up
const SEEN := 150.0

var most := 0

var _world: World
var _all: Array[Home] = []


## Somebody who is at home here. Ui.talk() asks it for its name.
class Home extends Node3D:
	var id := ""
	var world: Named
	var figure: Figure
	var light: Prop
	var height := 1.0


class Named extends RefCounted:
	var id := ""


## Where they stand: along the street, by turns to its left and right. [[place, yaw], ...]
func setup(world: World, places: Array[Transform3D]) -> void:
	_world = world
	name = "Homes"
	var veil := ShaderMaterial.new()
	veil.shader = load("res://shaders/candlestar_story_veil.gdshader")
	for w: String in WHO:
		var book: Dictionary = Game.books.get(w, {}).get("folk", {})
		if book.is_empty():
			continue
		var looks := looks_of(w)
		var of := Named.new()
		of.id = w
		for f: String in WHO[w]:
			if not book.has(f) or _all.size() >= places.size():
				continue
			var look: Dictionary = looks.get(f, {})
			if look.has("beast") and not PropData.exists(look.beast):
				continue
			_all.append(_settle(of, f, look, places[_all.size()], veil))
			await world.breathe()
	most = _all.size()


## The people of another world as it describes them itself; World 1 has no story beside its place.
static func looks_of(w: String) -> Dictionary:
	var path := "res://worlds/%s/%s.gd" % [w, "world" if w == "isles" else "story"]
	var script: GDScript = load(path)
	return script.get_script_constant_map().get("PEOPLE", {}) if script else {}


func _settle(of: Named, who: String, look: Dictionary, at: Transform3D, veil: Material) -> Home:
	var h := Home.new()
	h.id = who
	h.world = of
	h.name = who
	h.transform = at
	h.figure = Figure.make(look)
	h.height = 1.5 * float(look.get("size", 1.0))
	h.add_child(h.figure)
	for m: Node in h.figure.find_children("*", "MeshInstance3D", true, false):
		(m as MeshInstance3D).material_overlay = veil
		(m as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if not look.has("beast"):
		h.figure.state = "sit" if who in SIT else "kneel" if who in KNEEL else "walk"
	h.light = Prop.make("float_lantern", false)
	h.light.position = Vector3(1.15, 0.8, -0.25)
	for g in h.light.glows:
		g.full *= 0.45
	h.light.set_lit(1.0)
	h.add_child(h.light)
	var s := Spot.new("ui.use.talk", 2.6)
	s.on_use = func() -> void: await _speak(h)
	h.add_child(s)
	h.figure.set_process(false)
	add_child(h)
	return h


func _speak(h: Home) -> void:
	var p := _world.player
	p.hold(true)
	p.figure.gaze = h.figure.point("head")
	p.rotation.y = World.toward(p.global_position, h.global_position)
	var way := h.global_position - p.global_position
	way.y = 0.0
	way = way.normalized()
	var side := way.cross(Vector3.UP)
	var to := h.global_position + Vector3.UP * h.height * 0.72
	p.cam.shot(p.cam.global_transform, _world.view(p.global_position - way * 1.3 + side * 1.0 + Vector3.UP * 1.5, to), 1.0, 42.0)
	h.figure.play("nod")
	await Ui.talk(h, ["candlestar.home.%s.%s" % [h.world.id, h.id]] as Array[String])
	if Game.note("home", "%s_%s" % [h.world.id, h.id], h.global_position + Vector3.UP, 5):
		Fx.burst("light", h.light.global_position, {size = 0.8})
	if is_instance_valid(p):
		p.figure.gaze = Vector3.INF
		p.cam.release(1.0)
		p.hold(false)


func _process(_delta: float) -> void:
	var p := _world.player
	if p == null:
		return
	var t := Sky3D.clock
	for i in _all.size():
		var h := _all[i]
		var far := h.global_position.distance_to(p.global_position)
		var is_near := far < NEAR
		h.figure.visible = far < SEEN
		if h.figure.is_processing() != is_near:
			h.figure.set_process(is_near)
		for g in h.light.glows:
			g.visible = far < 34.0
		if far < SEEN:
			h.light.position.y = 0.8 + 0.07 * sin(t * 0.9 + i * 1.3)
			h.light.rotation.y = 0.2 * sin(t * 0.4 + i)
		if is_near:
			h.figure.gaze = p.figure.point("head") if far < 7.0 else Vector3.INF
