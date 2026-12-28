extends RefCounted
## What somebody works out alone in World 5.

var _cloud := 0                      ## the one that is to be reached next
var _road := PackedVector3Array()    ## the way that was last walked on
var _goal := ""
var _seen := Vector3.ZERO
var _back := false                   ## stepping back for a run-up
var _next := Vector3.INF              ## the floating stone that is jumped to


## Returns true while it is busy with a riddle.
func help(bot: Node, w: World, p: Player, goal: String) -> bool:
	if OS.has_environment("DBG") and fmod(bot.clock, 0.5) < 0.017:
		var ahead := ""
		for i in range(bot._at, bot._path.size(), 24): ahead += "%.0v" % bot._path[i]
		print("%.0f %.1v %s C%.1v S%.1v V%.1v path %d/%d goal %.0v" % [bot.clock, p.global_position, Player.STATES[p.mode], w._carry, w._stood, p.velocity, bot._at, bot._path.size(), bot.goal_at], ahead)
	if p.global_position.distance_to(_seen) > 25.0:
		# somewhere else at once: a fall, or the game was opened again
		bot._path = PackedVector3Array()
		bot._fresh = 0.0
		_road = PackedVector3Array()
		_next = Vector3.INF
		_back = false
	_seen = p.global_position
	if goal != _goal:
		_goal = goal
		bot._path = PackedVector3Array()
		bot._fresh = 0.0
	if p.is_on_floor() and _light(bot, w, p):
		return true
	match goal:
		"inkcloud.goal.brush":
			return _rise_to(bot, w, p, w.HAT + Vector3.UP * 0.1, w.at(w.HAT.x + 3.6, w.HAT.z + 2.4))
		"inkcloud.goal.mountain.run":
			return _run(bot, w, p)
		"inkcloud.goal.water.catch":
			var way: Vector3 = w.poem.right_word() - p.global_position
			way.y = 0.0
			if way.length() > 14.0 or not p.is_on_floor() and p.mode != Player.Mode.SWIM:
				return _hop(bot, w, p)
			bot.turn(p, way, 0.3)
			Keys.bot_move = Vector2(0, 1.0)
			return true
		"inkcloud.goal.cloud.climb":
			var here: int = w.climb.under(p.global_position)
			if p.is_on_floor():
				_cloud = here + 1
			elif p.velocity.y < 0.0 and p._gale_wait > 0.0 and p.global_position.y < (w.climb.top_of(mini(_cloud, w.CLOUDS.size() - 1)).y if _cloud < w.CLOUDS.size() else 187.0):
				# not high enough: back to the highest one below
				while _cloud > 0 and w.climb.top_of(mini(_cloud, w.CLOUDS.size() - 1)).y > p.global_position.y - 0.5:
					_cloud -= 1
			var from: Vector3 = w.CLOUD_FOOT if _cloud == 0 else w.climb.top_of(_cloud - 1)
			var to: Vector3 = w.climb.top_of(_cloud) if _cloud < w.CLOUDS.size() else Vector3(-39.0, 187.0, -203.5)
			if not p.is_on_floor() and p._gale_wait > 0.0 and p.velocity.y < 0.0 and p.global_position.y < to.y:
				to = from       # too low: come down where the wind can be called again
			return _rise_to(bot, w, p, to, from)
	if not goal.begins_with("inkcloud.goal.cloud") and p.is_on_floor() and p.global_position.y > 150.0:
		# down from the peak on one's own umbrella
		bot.turn(p, bot.goal_at - p.global_position)
		Keys.bot_move = Vector2(0, 1.0)
		return true
	return _over_gap(bot, w, p) or _hop(bot, w, p) or _on_stroke(bot, w, p) or _on_deck(bot, w, p) or _back_to_road(bot, w, p)


## Stand near, call the wind, open the umbrella and come down on it.
func _rise_to(bot: Node, w: World, p: Player, to: Vector3, from: Vector3) -> bool:
	var d := to - p.global_position
	var flat := Vector3(d.x, 0, d.z)
	if p.spot and p.spot.label == "ui.use.take" and flat.length() < 2.0:
		bot.press("use", 0.05, 0.8)
		return true
	if p.is_on_floor():
		if absf(d.y) < 1.4 and flat.length() < 6.0:
			bot.turn(p, flat)
			Keys.bot_move = Vector2(0, clampf(flat.length(), 0.2, 1.0))
			return true
		var off := from - p.global_position
		if absf(off.y) > 3.0:
			return false
		off.y = 0.0
		if off.length() > 1.2:
			bot.go(p, w, from, 1.0 / 60.0)
			return true
		bot.turn(p, flat)
		if p._gale_wait <= 0.0:
			bot.press("ability", 0.05, 1.0)
		return true
	var pace := Vector2(p.velocity.x, p.velocity.z).length()
	if d.y < (0.4 if flat.length() < 1.5 else -0.2) and flat.length() < (3.0 if p.mode == Player.Mode.AIR else 0.6 + pace * 0.42):
		# over it: fold the umbrella and come to a stop above the middle
		var want := flat.limit_length(1.5) * 2.0 - Vector3(p.velocity.x, 0, p.velocity.z) * 0.5
		bot.turn(p, want, 1.0)
		Keys.bot_move = Vector2(0, clampf(want.length() * 0.5, 0.0, 1.0))
		return true
	bot.hold("jump")
	bot.turn(p, flat, 0.3)
	if p.global_position.y > to.y + 1.2:
		Keys.bot_move = Vector2(0, 1.0)
	elif d.y > -0.2 and p.velocity.y < 0.5 and p._gale_wait <= 0.0 and p.global_position.y > from.y - 6.0:
		bot.press("ability", 0.05, 1.0)
	return true


func _run(bot: Node, w: World, p: Player) -> bool:
	var s: InkStroke = null
	for q: InkStroke in w.strokes:
		if q.state == InkStroke.Is.WET:
			s = q
	if s == null:
		return false
	var here := s._along(p.global_position)
	var way := s.point(here + 2.5) - p.global_position
	way.y = 0.0
	bot.turn(p, way, 0.35)
	Keys.bot_move = Vector2(0, 1.0)
	if p.velocity.dot(way.normalized()) > 3.5:
		bot.hold("sprint")
	var lift := s.to_lift(p.global_position)
	if lift < 0.9:
		bot.press("jump", 0.3, 0.4)
	return true


## Between two chains of floating stones: call the wind at the last one and sail over.
func _over_gap(bot: Node, w: World, p: Player) -> bool:
	for pair: Array in [["steps_water_a", "steps_water_b"], ["steps_bend_a", "steps_bend_b"], ["steps_bend_b", "steps_gate"], ["steps_south_a", "steps_south_b"]]:
		var a: PackedVector3Array = w.land.lines[pair[0]]
		var b: PackedVector3Array = w.land.lines[pair[1]]
		var from := a[a.size() - 1]
		var to := b[0]
		if bot._path.size() == 0:
			continue
		var end: Vector3 = bot._path[-1]
		if to.distance_to(end) > from.distance_to(end):
			var t := from
			from = to
			to = t
		var d := to - p.global_position
		d.y = 0.0
		if p.is_on_floor():
			var off := from - p.global_position
			if off.length() < 3.0 and d.length() > 8.0:
				off.y = 0.0
				_next = Vector3.INF
				bot.turn(p, d if off.length() < 0.8 else off, 1.0)
				var ahead := p.facing().dot(d.normalized()) > 0.9
				Keys.bot_move = Vector2(0, 0.0 if off.length() < 0.8 and ahead else 0.4)
				if not ahead:
					return true
				if p._gale_wait <= 0.0:
					bot.press("ability", 0.05, 1.0)
				return true
		elif p.global_position.distance_to(from) < 34.0 and d.length() < 34.0 and (p.global_position - from).dot((to - from).normalized()) > -9.0 and _next == Vector3.INF and p.global_position.y > to.y - 2.0:
			return _rise_to(bot, w, p, to, from)
	return false


## From one floating stone to the next, with a leap at the edge.
func _hop(bot: Node, w: World, p: Player) -> bool:
	if p.mode in [Player.Mode.RIDE, Player.Mode.SWIM]:
		return false
	if not p.is_on_floor():
		if _next == Vector3.INF or p.global_position.y < _next.y - 3.0:
			_next = Vector3.INF
			return false
		var d := _next - p.global_position
		d.y = 0.0
		bot.turn(p, d, 0.4)
		Keys.bot_move = Vector2(0, clampf(d.length() * 0.8, 0.0, 1.0))
		return true
	_next = Vector3.INF
	if bot._path.is_empty():
		return false
	for k: String in w.land.lines:
		if not k.begins_with("steps"):
			continue
		var l: PackedVector3Array = w.land.lines[k]
		for i in l.size():
			if Vector2(l[i].x - p.global_position.x, l[i].z - p.global_position.z).length() > (4.6 if i in [0, l.size() - 1] else 2.4) or absf(l[i].y - p.global_position.y) > 2.4:
				continue
			var near := 0
			for n: int in bot._path.size():
				if bot._path[n].distance_squared_to(l[i]) < bot._path[near].distance_squared_to(l[i]):
					near = n
			bot._at = near
			var far: Vector3 = bot._path[mini(near + 40, bot._path.size() - 1)]
			var to := Vector3.INF
			for j: int in [i - 1, i + 1]:
				if j >= 0 and j < l.size() and l[j].distance_to(far) < minf(l[i].distance_to(far), to.distance_to(far) if to.is_finite() else INF):
					to = l[j]
			if to == Vector3.INF:
				return false
			var d := to - p.global_position
			d.y = 0.0
			var past := (p.global_position - l[i]).dot(d.normalized())
			if past > 0.2 and Vector2(p.velocity.x, p.velocity.z).length() < 2.5:
				_back = true        # no run-up from here
			elif past < -0.5:
				_back = false
			if _back:
				d = l[i] - d.normalized() * 0.8 - p.global_position
				d.y = 0.0
			bot.turn(p, d, 0.5)
			Keys.bot_move = Vector2(0, 1.0)
			if past > 0.9 and not _back:
				_next = to
				bot.press("jump", 0.3, 0.2)
			return true
	return false


## On an arch the ground is far below, and still one walks on.
func _on_deck(bot: Node, w: World, p: Player) -> bool:
	var here := p.global_position
	if not p.is_on_floor() or here.y - maxf(w.land.y_at(here.x, here.z), 0.0) < 3.0 or bot._path.is_empty():
		return false
	for b: Array in w.way._open:
		if Geometry3D.get_closest_point_to_segment(here, b[0], b[1]).distance_to(here) < 3.0:
			bot._at = 0
			while bot._at < bot._path.size() - 1 and bot._path[bot._at].distance_to(here) > 2.5:
				bot._at += 1
			bot._at = mini(bot._at + 7, bot._path.size() - 1)
			var to: Vector3 = bot._path[bot._at]
			var mid := Geometry3D.get_closest_point_to_segment(to, b[0], b[1])
			bot._walk_towards(p, mid if mid.distance_to(to) < 2.5 else to, 1.0 / 60.0)
			return true
	return false


## Stepped off an edge: open the umbrella and come down on the way again, not straight for the goal.
func _back_to_road(bot: Node, w: World, p: Player) -> bool:
	var here := p.global_position
	if p.is_on_floor():
		if bot._path.size() > 20 and w.land.y_at(here.x, here.z) > 0.0:
			_road = bot._path
		return false
	if p.mode == Player.Mode.RIDE or w.land.y_at(here.x, here.z) > 0.0 or here.y > 150.0:
		return false
	var best := Vector3.INF
	for i in range(0, _road.size(), 3):
		var q := _road[i]
		if q.y > 5.0 and here.y > q.y + 0.4 + here.distance_to(q) * 0.13 and here.distance_to(q) < minf(60.0, here.distance_to(best) if best.is_finite() else 60.0):
			best = q
	if best == Vector3.INF:
		return false
	bot._fresh = 0.0
	bot.hold("jump")
	bot.turn(p, best - here, 0.4)
	Keys.bot_move = Vector2(0, 1.0)
	return true


## Along the middle of a stroke that stays.
func _on_stroke(bot: Node, w: World, p: Player) -> bool:
	if not p.is_on_floor() or bot._path.size() < 40:
		return false
	var here := p.global_position
	for i in w.strokes.size():
		var q: InkStroke = w.strokes[i]
		if q.state != InkStroke.Is.SET:
			continue
		var s := _place_on(q, here)
		if q.point(s).distance_to(here) > 2.9 or s > q.long - 0.4 and i < w.strokes.size() - 1 and w.strokes[i + 1].state == InkStroke.Is.SET:
			continue
		var near := 0
		for n: int in bot._path.size():
			if bot._path[n].distance_squared_to(here) < bot._path[near].distance_squared_to(here):
				near = n
		bot._at = near
		var on := 1.0 if _place_on(q, bot._path[mini(near + 16, bot._path.size() - 1)]) >= s else -1.0
		var to := q.point(s + 2.0 * on)
		if s + 2.0 * on > q.long:
			if i + 1 >= w.strokes.size():
				return false
			to = w.strokes[i + 1].point(3.5)
		elif s + 2.0 * on < 0.0:
			if i == 0:
				return false
			to = w.strokes[i - 1].point(w.strokes[i - 1].long - 3.5)
		var way := to - here
		way.y = 0.0
		bot.turn(p, way, 0.5)
		Keys.bot_move = Vector2(0, 1.0)
		return true
	return false


func _place_on(q: InkStroke, at: Vector3) -> float:
	var best := 0.0
	var s := 0.0
	while s < q.long:
		if q.point(s).distance_squared_to(at) < q.point(best).distance_squared_to(at):
			best = s
		s += 0.5
	return best


## Nobody walks past a lamp that is out.
func _light(bot: Node, w: World, p: Player) -> bool:
	for id: String in w.lamps:
		var at: Vector3 = w.lamps[id].global_position
		if Game.has("lamp", id) or at.distance_to(p.global_position) > 9.0 or absf(at.y - p.global_position.y) > 2.0:
			continue
		if p.spot and p.spot.global_position.distance_to(at) < 2.0:
			bot.press("use", 0.05, 0.6)
		else:
			var way := at - p.global_position
			way.y = 0.0
			bot.turn(p, way, 0.3)
			Keys.bot_move = Vector2(0, 0.7)
		return true
	return false
