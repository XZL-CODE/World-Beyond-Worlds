extends RefCounted
## What somebody works out alone in World 5.

var _calls := 0.0


## Returns true while it is busy with a riddle.
func help(bot: Node, w: World, p: Player, goal: String) -> bool:
	if OS.has_environment("DBG") and fmod(bot.clock, 1.0) < 0.017:
		var ahead := ""
		for i in range(bot._at, bot._path.size(), 24): ahead += "%.0v" % bot._path[i]
		print("%.0f %.1v %s path %d/%d goal %.0v" % [bot.clock, p.global_position, Player.STATES[p.mode], bot._at, bot._path.size(), bot.goal_at], ahead)
	match goal:
		"inkcloud.goal.brush":
			return _rise_to(bot, w, p, w.HAT + Vector3.UP * 0.1, w.at(w.HAT.x + 3.6, w.HAT.z + 2.4))
		"inkcloud.goal.mountain.run":
			return _run(bot, w, p)
		"inkcloud.goal.water.catch":
			bot.go(p, w, p.global_position.move_toward(w.poem.right_word(), 3.0), 1.0 / 60.0)
			return true
		"inkcloud.goal.cloud.climb":
			var k: int = w.climb.next
			if k < w.CLOUDS.size():
				return _rise_to(bot, w, p, w.climb.top_of(k), w.CLOUD_FOOT if k == 0 else w.climb.top_of(k - 1))
			return _rise_to(bot, w, p, w.beacons.cloud.global_position + Vector3(2.0, 0, 2.5), w.climb.top_of(k - 1))
	return _over_gap(bot, w, p)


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
	bot.hold("jump")
	bot.turn(p, flat, 0.3)
	if p.global_position.y > to.y + 1.0:
		Keys.bot_move = Vector2(0, 1.0 if flat.length() > 2.0 else -0.6)
		if flat.length() < 1.6 and d.y < -0.2:
			Input.action_release("jump")
	elif p.velocity.y < 0.5 and p._gale_wait <= 0.0:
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
			if p.global_position.distance_to(from) < 1.8 and p.global_position.distance_to(to) > 8.0:
				bot.turn(p, d, 1.0)
				if p._gale_wait <= 0.0:
					bot.press("ability", 0.05, 1.0)
				return true
		elif p.global_position.distance_to(from) < 34.0 and d.length() < 34.0 and (p.global_position - from).dot(to - from) > -4.0 and p.global_position.y > to.y - 2.0:
			if d.length() < 1.3:
				return true
			bot.hold("jump")
			bot.turn(p, d, 0.3)
			Keys.bot_move = Vector2(0, 1.0 if d.length() > 3.0 else 0.2)
			return true
	return false
