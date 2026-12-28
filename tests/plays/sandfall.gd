extends RefCounted
## What somebody works out, or does with quick hands, in World 3.

var _to := Vector3.ZERO              ## the slab it is jumping to
var _up := false                      ## the key is held since the leap


## Returns true while it is busy with a riddle.
func help(bot: Node, w: World, p: Player, goal: String) -> bool:
	if w.sundial.turning and p.mode == Player.Mode.RIDE:
		var off: float = w.sundial.off()
		if absf(off) > 0.1:
			Keys.bot_move = Vector2(signf(off), 0)
		return true
	if goal == "sandfall.goal.ember.run":
		return _hide(bot, w, p)
	return _cross(bot, w, p)


## Behind a stone when the wall comes; out again when it has passed.
func _hide(bot: Node, w: World, p: Player) -> bool:
	var here := p.global_position
	var secs: float = w.ember.comes_in(here)
	if secs > 1.8 and secs < 7.9:
		return false
	var lee: Vector3 = w.ember.lee_near(here)
	if here.distance_to(lee) > 24.0:
		return false
	if here.distance_to(lee) > 1.0:
		bot.go(p, w, lee, 1.0 / 60.0)
	return true


## From slab to slab: run, jump at the edge, dash over the long ones, and open the umbrella for the rest.
func _cross(bot: Node, w: World, p: Player) -> bool:
	var i: int = w.canyon.stream_at(p.global_position)
	if i < 0 or p.mode == Player.Mode.RIDE:
		return false
	var s: PackedVector3Array = w.canyon.steps(i)
	if bot.goal_at.distance_to(s[s.size() - 1]) > bot.goal_at.distance_to(s[0]):
		s.reverse()
	bot._path.clear()                 # the way begins anew on the other bank
	var here := p.global_position
	if p.is_on_floor():
		var at := 0
		for k in s.size():
			if _flat(s[k] - here).length() < _flat(s[at] - here).length():
				at = k
		if at == s.size() - 1:
			return false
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


static func _flat(v: Vector3) -> Vector3:
	return Vector3(v.x, 0, v.z)
