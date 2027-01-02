extends RefCounted
## What somebody works out, or does with quick hands, in World 3.

var _to := Vector3.ZERO              ## the slab it is jumping to
var _at := -1                         ## the stream it crosses, and which way
var _down := false
var _past := false                    ## its way does not lead over it
var _up := false                      ## the key is held since the leap


## Returns true while it is busy with a riddle.
func help(bot: Node, w: World, p: Player, goal: String) -> bool:
	if w.sundial.turning and p.mode == Player.Mode.RIDE:
		var off: float = w.sundial.off()
		if absf(off) > 0.1:
			Keys.bot_move = Vector2(signf(off), 0)
		return true
	if goal.begins_with("sandfall.goal.devil"):
		return _devil(bot, w, p)
	if goal == "sandfall.goal.ember.way" and Game.can("fly") and _flat(bot.goal_at - p.global_position).length() > 120.0:
		return _soar(bot, w, p)
	if goal == "sandfall.goal.ember.run" and _hide(bot, w, p):
		return true
	return _cross(bot, w, p)


## Behind a stone when the wall comes; out again when it has passed.
func _hide(bot: Node, w: World, p: Player) -> bool:
	var here := p.global_position
	var secs: float = w.ember.comes_in(here)
	var lee: Vector3 = w.ember.lee_near(here)
	var far := here.distance_to(lee)
	if far > 11.0 or secs > 5.0 or (far > 3.0 and secs > 2.6):
		return false
	if far > 1.0:
		bot.go(p, w, lee, 1.0 / 60.0)
	return true


## From slab to slab: run, jump at the edge, dash over the long ones, and open the umbrella for the rest.
func _cross(bot: Node, w: World, p: Player) -> bool:
	var i: int = w.canyon.stream_at(p.global_position)
	if p.mode == Player.Mode.RIDE:
		return false                  # the sand has it, and that changes no plans
	if i < 0:
		_at = -1
		return false
	var s: PackedVector3Array = w.canyon.steps(i)
	if i != _at:
		_at = i
		var way: PackedVector3Array = w.way.find(p.global_position, bot.goal_at)
		var near := [0, 0]
		for k in way.size():
			for e in 2:
				if way[k].distance_to(s[(s.size() - 1) * e]) < way[near[e]].distance_to(s[(s.size() - 1) * e]):
					near[e] = k
		_down = near[1] < near[0]
		_past = way.is_empty() or maxf(way[near[0]].distance_to(s[0]), way[near[1]].distance_to(s[s.size() - 1])) > 9.0
	if _past:
		return false
	if _down:
		# down the canyon the sand does the walking
		bot._path.clear()
		if p.mode == Player.Mode.CLIMB:
			bot.press("use", 0.05, 0.6)            # pushed against a wall and took hold of it: off again
			Keys.bot_move = Vector2.ZERO
			return true
		var low := 0
		for k in s.size():
			if _flat(s[k] - p.global_position).length() < _flat(s[low] - p.global_position).length():
				low = k
		bot.turn(p, _flat(s[maxi(low - 1, 0)] - p.global_position), 0.5)      # from bend to bend, not straight at the wall
		Keys.bot_move = Vector2(0, 1)
		_past = p.global_position.distance_to(s[0]) < 3.0 or _flat(s[1] - s[0]).dot(p.global_position - s[0]) < 0.0      # out of it below
		return not _past
	bot._path.clear()                 # the way begins anew on the other bank
	if Game.can("fly"):
		return _over(bot, p, s)
	var here := p.global_position
	if p.is_on_floor():
		var at := 0
		for k in s.size():
			if _flat(s[k] - here).length() < _flat(s[at] - here).length():
				at = k
		if at == s.size() - 1:
			# across: away from the edge before it runs again
			bot.turn(p, _flat(w.canyon.bank(i + 1) - here), 0.5)
			Keys.bot_move = Vector2(0, 1)
			return true
		var way := _flat(s[at + 1] - s[at])
		var past := _flat(here - s[at]).dot(way.normalized())
		_to = s[at + 1] if past > -1.0 else s[at]
		if past < -4.0 or Input.is_action_pressed("sprint"):
			bot.hold("sprint")
		if past > (0.7 if at > 0 else -0.4):
			_to = s[at + 1]
			bot.hold("jump")
			_up = true
	var d := _flat(_to - here)
	bot.turn(p, d, 0.5)
	Keys.bot_move = Vector2(0, 1)
	if not p.is_on_floor():
		if d.length() < 1.0:
			Keys.bot_move = Vector2(0, -0.2)
		if d.length() > 5.0 and p.velocity.y < 2.0 and p.mode == Player.Mode.AIR:
			bot.press("sprint", 0.1, 0.5)
		_up = _up and d.length() > 1.4
		if _up:
			bot.hold("jump")
	return true


## In a later round: over the slabs on wings, along the bends.
func _over(bot: Node, p: Player, s: PackedVector3Array) -> bool:
	var here := p.global_position
	var at := 0
	for k in s.size():
		if _flat(s[k] - here).length() < _flat(s[at] - here).length():
			at = k
	if at == s.size() - 1:
		return false
	var d := s[at + 1] + Vector3.UP * 2.5 - here
	bot.turn(p, _flat(d), 0.5)
	p.cam.pitch = clampf(atan2(d.y, _flat(d).length()), -0.6, 0.6)
	Keys.bot_move = Vector2(0, 1)
	if p.is_on_floor():
		bot.press("jump", 0.6, 0.1)
	else:
		bot.hold("jump")
	return true


static func _flat(v: Vector3) -> Vector3:
	return Vector3(v.x, 0, v.z)


## With wings nobody walks half the desert: up, and straight over it, higher than what lies ahead.
func _soar(bot: Node, w: World, p: Player) -> bool:
	var here := p.global_position
	var ahead := _flat(bot.goal_at - here).normalized()
	var top := 0.0
	for k in 7:
		top = maxf(top, w.land.y_at(here.x + ahead.x * k * 10.0, here.z + ahead.z * k * 10.0))
	bot._fly_to(p, Vector3(here.x + ahead.x * 24.0, top + 14.0, here.z + ahead.z * 24.0))
	return true


## Into the dust devil, and hold on; from its top towards the next.
func _devil(bot: Node, w: World, p: Player) -> bool:
	var d: Updraft = w.devils[w._borne]
	var off := _flat(d.global_position - p.global_position)
	if off.length() > (3.0 if p.is_on_floor() else 9.0) and w._borne == 0:
		return false                        # the way there is like any other
	if p.is_on_floor():
		if off.length() > 2.5:
			return false
		bot.press("jump", 0.4, 0.2)
		return true
	bot.hold("jump")
	if off.length() > d.radius * 0.7:
		bot.turn(p, off, 0.12)
		Keys.bot_move = Vector2(0, 1.0)
	return true
