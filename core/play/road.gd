class_name Road
extends RefCounted
## Where the traveller is bound for when it is not simply the next step of the story: marks of their own on the map, one after another,
## or something picked there; and what people still wait for. Also knows the way there, for the maps to draw.
##   world.road.head_for("home", "lighthouse")     world.road.add_mark(at)     world.road.line

const THERE := 7.0                    ## metres at which one has arrived
const MOST := 12                      ## marks at once
const STALE := 2.5                    ## seconds after which the way is looked for anew while one walks
const STALE_ALOFT := 9.0               ## in the air and on water no path is followed anyway
const OFF := 14.0                     ## and metres beside it at which one has left it
const NEARBY := 150.0                 ## what somebody asks for comes next only when it is no further away than this

var world: World
var pick := {}                        ## {kind, id}: folk home vista peak lamp
var line := PackedVector3Array()      ## the way from here over all that lies on it

var _waits := ""                      ## the one of those who wait to whom the goal points
var _took := {}                       ## whose request has been followed already, so that nobody is called back to it for ever
var _legs := {}                       ## [mark, mark] -> the way between them
var _ends := PackedVector3Array()     ## what line was made for
var _age := INF


func _init(w: World) -> void:
	world = w


## ---- marks of one's own

func marks() -> Array:
	return Game.marks.get(world.id, [])


static func spot(m: Array) -> Vector3:
	return Vector3(m[0], m[1], m[2])


func add_mark(at: Vector3) -> bool:
	if world.id == "mote" or marks().size() >= MOST:
		return false
	(Game.marks.get_or_add(world.id, []) as Array).append([snappedf(at.x, 0.1), snappedf(at.y, 0.1), snappedf(at.z, 0.1)])
	pick = {}
	_age = INF
	return true


func drop_mark(i: int) -> void:
	marks().remove_at(i)
	_age = INF


func drop_all() -> void:
	Game.marks.erase(world.id)
	pick = {}
	_age = INF


## ---- something picked on the map

func head_for(kind: String, which: String) -> void:
	Game.marks.erase(world.id)
	var story := kind == "beacon" and not Game.has("beacon", which, world.id) and world.past_first_steps()     # all there is to do for it, not just the way there
	world.chosen = which if story else ""
	pick = {} if story else {kind = kind, id = which, helped = kind == "folk" and Game.has("folk", which, world.id)}
	_age = INF


## Back to what the story asks for.
func let_go() -> void:
	pick = {}
	world.chosen = ""
	_age = INF


func bound_to(kind: String, which: String) -> bool:
	return pick.get("kind") == kind and pick.get("id") == which or kind == "beacon" and world.chosen == which and pick.is_empty() and marks().is_empty()


func _node(kind: String, which: String) -> Node3D:
	return {folk = world.people, home = world.rooms, vista = world.vistas, peak = world.peaks, lamp = world.lamps, beacon = world.beacons}[kind].get(which)


## Where it is entered or looked at, not its middle.
func place_of(kind: String, which: String) -> Vector3:
	var n := _node(kind, which)
	if n == null:
		return Vector3.INF
	if kind == "home":
		var r := n as Room
		if r.doors.size():
			return r.door_step()
	return n.global_position


## What it is called, in the language that is spoken now.
static func name_of(w: World, kind: String, which: String) -> String:
	var key := "%s.%s.%s" % [w.id, kind, which]
	match kind:
		"home": key = (w.rooms[which] as Room)._words("name")
		"folk": key = "%s.%s.name" % [w.id, which]
		"vista": key = ""                # of these there is only what one thought there
	return Text.t(key).get_slice(" · ", 1) if kind == "peak" else Text.t(key if Text.has(key) else "ui.map." + kind)


## ---- people who wait

## Those whose request has not been met yet.
func owed() -> Array[String]:
	var out: Array[String] = []
	for k: String in world.people:
		if not Game.has("folk", k, world.id):
			out.append(k)
	return out


## What there is to do for this one now: what the world says, or else to go and talk.
func request(who: String) -> Dictionary:
	var g := world.request(who)
	if g.is_empty():
		g = {text = "ui.goal.folk", args = {name = "@%s.%s.name" % [world.id, who]}, at = world.people[who].global_position + Vector3.UP * 0.6}
	return g


## For the nearest of those who wait, and then for that one until it is done.
func _next_request() -> Dictionary:
	var left := owed()
	if left.is_empty():
		return {}
	if not left.has(_waits):
		var far := {}
		for k in left:
			far[k] = world.player.global_position.distance_to(world.goal_place(request(k)))
		_waits = World.stay("", far)
	var g := request(_waits)
	if not g.has("have"):
		g.merge({have = func() -> int: return world.people.size() - owed().size(), most = world.people.size()})
	return g


## Somebody has just said what they need: unless it is far off or the traveller has chosen otherwise, that comes next.
func heard(who: String) -> void:
	if Game.has("folk", who, world.id):
		if bound_to("folk", who):
			pick = {}
		return
	if Game.homing or _took.has(who) or not pick.is_empty() or not marks().is_empty() or world.chosen != "" or not world.past_first_steps():
		return
	var g := world.request(who)
	if not g.is_empty() and world.goal_place(g).distance_to(world.player.global_position) < NEARBY:
		_took[who] = true
		pick = {kind = "folk", id = who, helped = false}
		_age = INF


## ---- the goal

## What the traveller has chosen, {} when nothing.
func goal() -> Dictionary:
	var m := marks()
	if m.size():
		return {text = "ui.goal.mark" if m.size() == 1 else "ui.goal.marks", args = {n = m.size()}, at = spot(m[0])}
	if pick.is_empty():
		return {}
	if pick.kind == "folk" and not Game.has("folk", pick.id, world.id):
		return request(pick.id)
	return {text = "ui.goal.there", args = {name = name_of(world, pick.kind, pick.id)}, at = place_of(pick.kind, pick.id)}


func waiting_goal() -> Dictionary:
	return _next_request()


## Four times a second.
func mind(seconds: float) -> void:
	_age += seconds
	var here := world.player.global_position
	var m := marks()
	if m.size():
		if _there(here, spot(m[0]), 30.0):
			m.remove_at(0)
			_age = INF
			Sound.play("pickup", here, -6.0)
			if m.is_empty():
				Game.marks.erase(world.id)
				Ui.toast("ui.toast.there")
	elif pick and pick.kind == "folk" and not pick.helped and Game.has("folk", pick.id, world.id):
		pick = {}                        # helped, and not always by a talk
		_age = INF
	elif pick and not (pick.kind == "folk" and not Game.has("folk", pick.id, world.id)) and _there(here, place_of(pick.kind, pick.id), 5.0):
		pick = {}
		_age = INF
		Ui.toast("ui.toast.there")


static func _there(here: Vector3, at: Vector3, high: float) -> bool:
	return Vector2(here.x - at.x, here.z - at.z).length() < THERE and absf(here.y - at.y) < high


## ---- the way, for the maps

## Through all that lies on it, from where the traveller is. Looked for only when something has changed, or they have left it.
func way() -> PackedVector3Array:
	if world.player == null or world.way == null or not world.way.ready:
		return PackedVector3Array()
	var ends := PackedVector3Array()
	for m: Array in marks():
		ends.append(spot(m))
	if ends.is_empty():
		var g := world.current_goal()
		var at := world.goal_end(g) if not g.is_empty() else Vector3.INF
		if at.is_finite():
			ends.append(at)
	var here := world.player.global_position
	var moved := ends.size() != _ends.size()
	for i in ends.size() if not moved else 0:
		moved = moved or ends[i].distance_to(_ends[i]) > 6.0
	var aloft := world.player.mode in [Player.Mode.RIDE, Player.Mode.GLIDE, Player.Mode.FLY, Player.Mode.SWIM]
	if not moved and (_age < (STALE_ALOFT if aloft else STALE) or _beside(here) < OFF):
		return line
	if moved and _age < (STALE if aloft else 1.0):
		return line
	_ends = ends
	_age = 0.0
	line = PackedVector3Array()
	var legs := {}
	for i in ends.size():
		var to := ends[i]
		# only the first part begins where the traveller is: from mark to mark the way stays what it was
		var part: PackedVector3Array = _legs.get([here, to], PackedVector3Array()) if i > 0 else PackedVector3Array()
		if part.is_empty():
			part = world.way.find(here, to)
			if part.size() < 2:
				part = PackedVector3Array([here, to])
		if i > 0:
			legs[[here, to]] = part
		line.append_array(part)
		here = to
	_legs = legs
	return line


func _beside(p: Vector3) -> float:
	var best := INF
	var q := Vector2(p.x, p.z)
	for i in range(1, line.size()):
		var a := Vector2(line[i - 1].x, line[i - 1].z)
		var b := Vector2(line[i].x, line[i].z)
		best = minf(best, Geometry2D.get_closest_point_to_segment(q, a, b).distance_to(q))
	return best
