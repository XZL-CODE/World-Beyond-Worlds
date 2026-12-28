extends "res://worlds/mote/tasks/task.gd"
## A course of rings: along the way on foot, or through the air for those who have an umbrella to open.

const APART := 13.0

var rings := Rings.new()
var flown := false
var foot := Vector3.ZERO              ## of the rising air a flight begins in

var _most := 0


func lay() -> void:
	add_child(rings)
	var way: String = world.asked("rings", "air" if Game.can("glide") and world.rng.randf() < 0.6 else "way")
	flown = way == "air" and _through_the_air()
	if not flown:
		_along_the_way()


func begin() -> void:
	rings.passed.connect(func(_i: int) -> void: world.show_goal())
	rings.failed.connect(func() -> void: Ui.toast("mote.toast.rings"))
	rings.finished.connect(finish)
	rings.start()


func goal() -> Dictionary:
	return {text = "mote.goal.rings.air" if flown else "mote.goal.rings", at = _next, have = func() -> int: return rings.next, most = _most}


func _next() -> Vector3:
	return rings._at[mini(rings.next, _most - 1)].origin if _most else Vector3.INF


func _along_the_way() -> void:
	var line: PackedVector3Array = world.land.lines.way_0
	var at: Array[Transform3D] = []
	var gone := 0.0
	var long := 0.0
	for i in range(1, line.size() - 3):
		gone += line[i].distance_to(line[i - 1])
		if gone >= (8.0 if at.is_empty() else APART) and at.size() < 11:
			long += gone
			gone = 0.0
			at.append(world.view(line[i] + Vector3.UP * 1.35, line[i + 1] + Vector3.UP * 1.35))
	rings.lay(at, 2.3)
	rings.time_limit = long / 4.6 + 10.0
	_most = at.size()


## Up in rising air, then down in a wide bow over the land, never lower than the trees. False when the land is too high for that.
## The bow goes down as the traveller's own umbrella does, so that one has only to steer; what one gains by it is for a turn too wide.
func _through_the_air() -> bool:
	var sinks := Game.sink_speed() / Game.glide_speed()
	var step := minf(APART * sinks * 1.1, 2.6)
	var spots := world.spots.duplicate()
	spots.push_front(world.place("open"))
	var turn := 1.0 if world.rng.randf() < 0.5 else -1.0
	for s: Vector3 in spots.slice(0, 7):
		var out := Vector3(s.x, 0, s.z)
		if out.length() < 24.0 or out.length() > 62.0:
			continue
		var points: Array[Vector3] = []
		for i in 7:
			points.append(out.rotated(Vector3.UP, turn * (i * APART + 9.0) / out.length()))
		var high := s.y + 13.0
		# no rock may stand under a ring, nor between two of them, nor between the rising air and the first
		for i in 7:
			for k in range(1, 7):
				var p := (points[i - 1] if i else out).lerp(points[i], k / 6.0)
				for side: float in [-2.0, 0.0, 2.0]:
					var q := p + p.normalized() * side
					high = maxf(high, world.land.y_at(q.x, q.z) + 6.0 + maxf(i - 1 + k / 6.0, 0.0) * step)
		if high - s.y > 34.0:
			continue
		var at: Array[Transform3D] = []
		for i in 7:
			points[i].y = high - i * step
		for i in 7:
			var to := points[i + 1] - points[i] if i < 6 else points[6] - points[5]
			at.append(Transform3D(Basis.looking_at(to), points[i]))
		foot = s
		# it lifts to 0.965 of its height: a little above the first ring, at the height one loses on the way there
		world.updraft(foot, 4.0, (high - s.y + 0.8 + 9.0 * sinks) / 0.965, 9.5)
		rings.lay(at, 3.2)
		rings.time_limit = 34.0
		_most = at.size()
		return true
	return false
