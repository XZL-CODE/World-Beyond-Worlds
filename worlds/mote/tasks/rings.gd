extends "res://worlds/mote/tasks/task.gd"
## A course of rings: along the way on foot, or through the air for those who have an umbrella to open.
## A ring once passed stays passed, and one that was missed waits after the last.
## In the air the ring whose turn it is comes down, or up a little, to the height of whoever flies towards it: one has only to steer.

const APART := 13.0
const COMES_DOWN := 14.0              ## metres a ring leaves its place for a traveller who is lower, or higher
const COMES_UP := 4.0
const CLEAR := 5.0                    ## metres it keeps above the land

var rings := Rings.new()
var flown := false
var foot := Vector3.ZERO              ## of the rising air a flight begins in

var _most := 0
var _got := 0
var _clock := 0.0                     ## seconds for the whole course
var _was := Vector3.INF
var _hang: Array[float] = []          ## how high each ring hangs by itself
var _bow: Array[Transform3D] = []     ## where the rings of a flight hang at first
var _down := 0.0                      ## seconds on the ground since the last ring of a flight


func lay() -> void:
	add_child(rings)
	var way: String = world.asked("rings", "air" if Game.can("glide") and world.rng.randf() < 0.6 else "way")
	flown = way == "air" and _through_the_air()
	if not flown:
		_along_the_way()


func begin() -> void:
	rings.passed.connect(_on_passed)
	rings.failed.connect(_on_failed)
	rings.finished.connect(finish)
	rings.start()
	_got = 0


func _on_passed(i: int) -> void:
	_got = i + 1
	if _clock > 0.0 and rings.time_limit <= 0.0:
		rings.time_limit = _clock * (_most - _got) / _most + 8.0
		rings.time_left = rings.time_limit
	world.show_goal()


## Out of time: the clock rests until the next ring is passed.
func _on_failed() -> void:
	rings.next = _got
	for i in _got:
		rings._burst[i] = 1.0
	rings.time_limit = 0.0
	Ui.toast("mote.toast.rings")


func _physics_process(delta: float) -> void:
	var p := world.player
	if over or p == null or not rings.running:
		return
	var now := p.global_position + Vector3.UP * 0.8
	if _was.is_finite() and _was.distance_to(now) < 6.0:
		for i in range(rings.next + 1, _most):
			if rings._through(rings._at[i], _was, now):
				_set_aside(i)
				break
	_was = now
	if not flown:
		return
	if p.mode in [Player.Mode.GLIDE, Player.Mode.FLY]:
		_meet(rings.next, now.y, delta)
	var before := _down
	_down = _down + delta if p.is_on_floor() else 0.0
	if _down >= 0.7 and before < 0.7:
		_hang_again()
		world.show_goal()
		if _got > 0:
			Ui.toast("mote.toast.rings.air")
	elif _down == 0.0 and before >= 0.7:
		world.show_goal()


func _meet(i: int, high: float, delta: float) -> void:
	var at := rings._at[i].origin
	if Vector2(at.x - _was.x, at.z - _was.z).length() > 45.0:
		return
	var least := maxf(_hang[i] - COMES_DOWN, world.land.y_at(at.x, at.z) + CLEAR)
	if Vector2(_was.x - foot.x, _was.z - foot.z).length() < 5.0:
		high = _hang[i]                    # still on the way up: that is as high as one should go
	at.y = move_toward(at.y, clampf(high, minf(least, _hang[i]), _hang[i] + COMES_UP), 5.0 * delta)
	rings._at[i].origin = at
	rings._looks[i].position = at


## Whoever comes through a later ring first: those before it go to the end of the row.
func _set_aside(i: int) -> void:
	for n in i - rings.next:
		var at: Transform3D = rings._at.pop_at(rings.next)
		var look: MeshInstance3D = rings._looks.pop_at(rings.next)
		if flown:
			_hang.remove_at(rings.next)
			at = _behind_the_last()
			look.transform = at
			_hang.append(at.origin.y)
		rings._at.append(at)
		rings._looks.append(look)


## Whoever has come down begins again at the rising air, and behind the last ring may be farther than an umbrella carries from there:
## so what is left hangs from the beginning of the bow again.
func _hang_again() -> void:
	for k in _most - rings.next:
		var i := rings.next + k
		rings._at[i] = _bow[k]
		rings._looks[i].transform = _bow[k]
		_hang[i] = _bow[k].origin.y


## In the air a missed ring hangs where the bow would go on, so that one flies on instead of back.
func _behind_the_last() -> Transform3D:
	var last := rings._at[-1]
	var turn := signf(last.origin.cross(-last.basis.z).y)
	var by := turn * APART / Vector2(last.origin.x, last.origin.z).length()
	var p := last.origin.rotated(Vector3.UP, by)
	p.y = _hang[-1] - APART * Game.sink_speed() / Game.glide_speed()
	for k in 5:
		var q := last.origin.lerp(p, k / 4.0)
		p.y = maxf(p.y, world.land.y_at(q.x, q.z) + CLEAR)
	return Transform3D(last.basis.rotated(Vector3.UP, by), p)


func goal() -> Dictionary:
	return {text = "mote.goal.rings.air" if flown else "mote.goal.rings", at = _next, have = func() -> int: return rings.next, most = _most}


## The next ring, or for a flight that has yet to begin the foot of the rising air.
func _next() -> Vector3:
	if flown and world.player and world.player.is_on_floor():
		return foot + Vector3.UP * 1.5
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
	_clock = long / 4.2 + 14.0
	rings.time_limit = _clock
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
			_hang.append(points[i].y)
		foot = s
		# it lifts to 0.965 of its height: a little above the first ring, at the height one loses on the way there
		world.updraft(foot, 4.0, (high - s.y + 0.8 + 9.0 * sinks) / 0.965, 9.5)
		rings.lay(at, 3.6)
		_bow = at
		_most = at.size()
		return true
	return false
