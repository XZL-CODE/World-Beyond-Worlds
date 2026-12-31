extends Node
## Does the wisp's way lead everywhere? From the place of arrival to every beacon, lamp, person, thing to use and rising air, back again,
## and from each to the next: it has to come near, take no step that nobody can take, and go through no wall. And from wherever one may
## have fallen, hollows and ledges too, back to where one arrived. And from a few steps beside each of them, straight over there and not
## the long way round. And from the edge of a bridge or the ground below it, on from there and not first down or up to what the map takes
## for the floor. Exit code 1 when it does not.
##   godot --headless --path . --fixed-fps 60 res://tests/ways.tscn -- sandfall

const NEAR := 5.0                     ## metres from the goal at which the way may end
const STEP := 1.3                     ## metres straight up that can still be jumped
const BESIDE := 3.5                   ## metres from start and goal within which things may stand in the way: they are what one goes to
const ASIDE := 1.0                    ## what can be passed this far beside the way is nobody's trouble

var world: World
var bad := 0
var told := {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_run.call_deferred()


func _run() -> void:
	var a := OS.get_cmdline_user_args()
	OS.set_environment("WBW_STAY", "1")
	Keys.bot = true
	Game.as_if(a[0])
	var main := Main.new()
	main.name = "Main"
	get_tree().root.add_child(main)
	await main.open(a[0])
	world = main.world
	while not world.way.ready:
		await get_tree().process_frame
	for i in 240:
		await get_tree().process_frame          # by then it knows the great rocks as well
	var from := main.player.global_position
	var to := []
	for k: String in world.beacons: to.append(["beacon " + k, world.beacons[k].global_position])
	for k: String in world.lamps: to.append(["lamp " + k, world.lamps[k].global_position])
	for k: String in world.people: to.append(["person " + k, world.people[k].global_position])
	for s: Spot in world.find_children("*", "Spot", true, false):
		if s.rank >= 0 and not (s.get_parent() is Room and s in s.get_parent().spots.values()):      # what is in a house has a test of its own, rooms.gd
			to.append(["spot " + s.label, s.global_position])
	for l: Array in world.way._lifts: to.append(["rising air", l[0]])
	var there := 0
	var last := from
	for t: Array in to:
		var at: Vector3 = t[1]
		var k := "%s (%.0f, %.0f, %.0f)" % [t[0], at.x, at.y, at.z]
		var up := at.y - world.way.floor_at(at.x, at.z) > Way.HIGH
		if up and world.way.lift_to(at).is_empty() and not world.way._climbs.any(func(c: PackedVector3Array) -> bool: return c[-1].distance_to(at) < 9.0):
			print("  up high, not looked at: ", k)
			continue
		if t[0] == "rising air" and world.way.walk(from, at)[-1].distance_to(at) > NEAR:
			there += 1                          # it helps those up who fell into a hole
			continue
		var out := _look(k, from, at)
		var feet_at := _stand(at + Vector3.UP * 0.5)
		var back := _look(k + ", back", at if feet_at == Vector3.INF else feet_at, from) if not up else true
		var on := _look(k + ", from %.0v" % last, last, at) if not up else true
		var feet := world.way.walk(from, at)
		if not up and feet.size() and feet[-1].distance_to(at) < NEAR + 3.0:
			last = at                           # the next one is looked for from here, unless one gets here through the air
		if out and back and on:
			there += 1
		else:
			bad += 1
	print("%s: %d places, %d can be walked to and back, %d cannot" % [a[0], to.size(), there, bad])
	bad += _from_beside(to) + _from_decks(from)
	var shut := _from_anywhere(from) if world.way.lowest == -INF else 0          # islands over a sea of clouds have ways of their own
	Main.leave(get_tree(), 1 if bad or shut else 0)


## Places at random where one can stand: how many of them the wisp cannot lead home from, or only up a wall. And up a wall to a beacon.
func _from_anywhere(home: Vector3) -> int:
	seed(7)
	var shut := 0
	var n := 0
	var fires := world.beacons.values()
	while n < 250:
		var out := Vector2.from_angle(randf() * TAU) * (world.way.reach - 80.0) * sqrt(randf())
		var p := world.land.ground(out.x, out.y)
		if (world.has_sea() and p.y < -0.5) or world.land.normal_at(p.x, p.z).y < 0.72:
			continue
		n += 1
		var w := world.way.find(p, home)
		if w.is_empty() or w[-1].distance_to(home) > NEAR + 1.0:
			shut += 1
			print("  from %.0v nobody is led home: ends at %.0v" % [p, w[-1] if w.size() else p])
			continue
		for way: PackedVector3Array in [w, world.way.find(p, fires[n % fires.size()].global_position)]:
			for i in range(1, way.size()):
				if _too_high(way, i, 2.5):      # a lump in the scree is no wall
					shut += 1
					print("  from %.0v one is led up a wall: %.1f m at %.0v" % [p, way[i].y - way[i - 1].y, way[i]])
					break
	print("%s: from %d of %d places at random the way home is not found" % [world.id, shut, n])
	return shut


## From a few steps away, where one sees the goal and could go straight to it: how often the wisp goes somewhere else all the same.
func _from_beside(to: Array) -> int:
	var astray := 0
	var n := 0
	for t: Array in to:
		var at: Vector3 = t[1]
		if t[0] == "rising air":
			continue
		for i in 32:
			var a := _stand(at + Vector3.FORWARD.rotated(Vector3.UP, i * TAU / 8.0) * [4.0, 8.0, 14.0, 22.0][i / 8] + Vector3.UP * 2.0)
			if a == Vector3.INF or not _straight(a, at):
				continue
			n += 1
			var w := world.way.find(a, at)
			var long := 0.0
			for k in range(1, w.size()):
				long += w[k].distance_to(w[k - 1])
			if w.is_empty() or long > a.distance_to(at) * 2.0 + 18.0:
				astray += 1
				_tell("%s, seen from %.0v" % [t[0], a], "a way of %.0f m instead of %.0f at %.0v" % [long, a.distance_to(at), at])
	print("%s: from %d of %d places beside a goal the wisp does not go straight there" % [world.id, astray, n])
	return astray


## From the edges of bridges, stones and floors, and from the ground below them, where the map has another floor in mind.
func _from_decks(home: Vector3) -> int:
	seed(11)
	var astray := 0
	var n := 0
	var cells: Array = world.way._deck.keys()
	var deep := 40.0 if world.way.lowest == -INF else 5.0      # down to the floor of a canyon, not to a ledge over an abyss
	cells.sort()
	for i in mini(1500, cells.size() * 20):
		var c: Vector2i = cells[randi() % cells.size()]
		var m := world.way._spot(c) + Vector2.from_angle(randf() * TAU) * randf_range(0.0, 2.4)
		var a := _stand(Vector3(m.x, world.way._deck[c] + (1.0 if i % 2 else -2.0), m.y), deep)
		if n >= 200 or a == Vector3.INF or absf(a.y - world.way.floor_at(a.x, a.z)) < 3.0:
			continue
		n += 1
		var w := world.way.find(a, home)
		for p in w:
			var flat := Vector2(p.x - a.x, p.z - a.z).length()
			if flat < 3.0 and absf(p.y - a.y) > 7.0 + 1.2 * flat:      # up to the bridge right above one is still the right hint
				astray += 1
				_tell("from the edge of a bridge or below one, %.1v" % a, "the way begins %.1f m off, at %.1v" % [p.y - a.y, p])
				break
	print("%s: from %d of %d places at the edge of a bridge or below one the way does not begin underfoot" % [world.id, astray, n])
	return astray


## Where one stands when one is let down here, or INF.
func _stand(from: Vector3, down := 5.0) -> Vector3:
	var hit := world.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN * down, 3))
	return hit.position if hit and hit.normal.y > 0.75 and not (world.has_sea() and hit.position.y < 0.2) else Vector3.INF


## Whether one can simply walk from a to b: nothing between them, and ground all the way.
func _straight(a: Vector3, b: Vector3) -> bool:
	var n := ceili(a.distance_to(b) - 2.0)
	var on := a
	for i in range(1, n + 1):
		var q := a.lerp(b, i / float(n + 2))
		var next := _stand(Vector3(q.x, on.y + 1.2, q.z))
		if next == Vector3.INF or absf(next.y - on.y) > 0.8 or _wall(world.get_world_3d().direct_space_state, on, next, 0.0):
			return false
		on = next
	return absf(on.y - b.y) < 2.5


## Follows the way with the eyes only.
func _look(what: String, a: Vector3, b: Vector3) -> bool:
	var p := world.way.find(a, b)
	if p.is_empty():
		return _tell(what, "no way at all from %.0v to %.0v" % [a, b])
	var end := p[p.size() - 1]
	var good := true
	if b.y - end.y > 30.0 and Vector2(end.x - b.x, end.z - b.z).length() < 75.0:
		return true                             # to the foot of a mountain that is climbed in a way of its own
	if Vector2(end.x - b.x, end.z - b.z).length() > NEAR:
		good = _tell(what, "ends at %.0v, %.0f m from %.0v" % [end, end.distance_to(b), b])
	var space := world.get_world_3d().direct_space_state
	for i in range(1, p.size()):
		var flat := Vector2(p[i].x - p[i - 1].x, p[i].z - p[i - 1].z).length()
		if _too_high(p, i):
			good = _tell(what, "a step of %.1f m up at %.0v" % [p[i].y - p[i - 1].y, p[i]])
		if minf(p[i].distance_to(a), p[i].distance_to(b)) > BESIDE and flat < 4.0:
			var hit := _wall(space, p[i - 1], p[i], 0.0)
			if hit and _wall(space, p[i - 1], p[i], ASIDE) and _wall(space, p[i - 1], p[i], -ASIDE):
				var n: Node = hit.collider
				while n and n != world and not n is Prop:
					n = n.get_parent()
				good = _tell(what, "runs into %s at %.0v" % [n.data.resource_path.get_file().get_basename() if n is Prop else "a rock" if n == null or n == world else n.name, hit.position])
	return good


## Whether nobody can take this step of a way: up a wall, and no stair is there.
func _too_high(p: PackedVector3Array, i: int, step := STEP) -> bool:
	return p[i].y - p[i - 1].y > step + 1.2 * Vector2(p[i].x - p[i - 1].x, p[i].z - p[i - 1].z).length() and p[i].y - world.way.floor_at(p[i].x, p[i].z) < Way.HIGH \
			and not world.way._climbs.any(func(c: PackedVector3Array) -> bool: return c.has(p[i]))


## What stands in the way from a to b, this far beside it.
func _wall(space: PhysicsDirectSpaceState3D, a: Vector3, b: Vector3, aside: float) -> Dictionary:
	var on := (b - a).normalized()
	var off := on.cross(Vector3.UP).normalized() * aside + Vector3.UP
	var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(a - on * 0.5 + off, b + on * 0.5 + off, 2))
	return hit if hit and hit.normal.y < 0.5 and not hit.collider is AnimatableBody3D else {}


func _tell(what: String, wrong: String) -> bool:
	var at := wrong.get_slice(" at ", 1)
	told[at] = told.get(at, 0) + 1
	if told[at] == 1:
		print("  %s: %s" % [what, wrong])
	return false
