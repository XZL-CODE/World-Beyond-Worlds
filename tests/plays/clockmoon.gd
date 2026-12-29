extends RefCounted
## What somebody works out alone on Clockmoon Ridge: that ice wants a long light, how one gets over roofs, and how one rides the works.

const MELT: Array[String] = ["door", "lake.first", "lake.order", "gears.ice"]

var _i := 0                           ## the bend of the rabbit's way one is making for
var _leg := -1
var _next := 0                        ## the wheel one has leapt for
var _held_up := 0.0                   ## seconds one has pushed against something
var _wedged := 0.0                    ## seconds one has hung between two things without falling
var _aside := 0.0                     ## seconds one still steps aside for it, and which way
var _side := 1.0


## Returns true while it is busy with a riddle.
func help(bot: Node, w: World, p: Player, goal: String) -> bool:
	var g := goal.trim_prefix("clockmoon.goal.")
	_look_ahead(bot, w, p)
	if g in MELT:
		var at: Vector3 = bot.goal_at
		if flat(at - p.global_position).length() < 4.2 and absf(at.y - p.global_position.y) < 4.0:
			bot.press("pulse", 0.95, 0.5)
			return true
		var step: int = w.works.step_of(p.global_position)
		return g == "gears.ice" and step in [1, 3] and _cross(bot, w, p, step)
	elif g.begins_with("gears.out"):
		return _lifted(bot, w, p)
	elif g.begins_with("gears.back") and p.mode != Player.Mode.WALK:
		return false
	elif g == "gears.back.2":
		return _cross(bot, w, p, 3)
	elif g.begins_with("lantern.catch"):
		return _chase(bot, w, p)
	elif not g.begins_with("gears") and p.global_position.x > 250.0:
		if p.is_on_floor() and p.global_position.y < 115.0 and Engine.get_physics_frames() % 900 < 450:
			return false                    # held up by something: the path, for a while
		_hop(bot, w, p, Vector3(105, 14, 20))   # off the mountain, with the umbrella
		return true
	elif g == "gears.lever":
		if flat(bot.goal_at - p.global_position).length() > 2.2 and p.global_position.y > bot.goal_at.y - 3.0:
			_hop(bot, w, p, Vector3(bot.goal_at.x, p.global_position.y, bot.goal_at.z))
			return true
	elif g.begins_with("gears.ride"):
		return _ride(bot, w, p, clampi(w._step, 0, 5))
	return false


## People look where they are going, not at their feet: of the way ahead, the furthest place that lies open to them.
func _look_ahead(bot: Node, w: World, p: Player) -> void:
	if bot.clumsy <= 0.0 or p.mode != Player.Mode.WALK or Engine.get_physics_frames() % 6:
		return
	var here := p.global_position
	var path: PackedVector3Array = bot._path
	var best: int = bot._at
	for k in range(best + 1, mini(path.size(), best + 24)):
		if flat(path[k] - here).length() > 7.0 or not _open(w, here, path[k]):
			break
		best = k
	bot._at = best


## Nothing in the way there, and ground under it.
func _open(w: World, a: Vector3, b: Vector3) -> bool:
	var space := w.get_world_3d().direct_space_state
	var side := flat(b - a).normalized().cross(Vector3.UP) * 0.35
	for s: Vector3 in [side, -side]:
		for up: float in [0.6, 1.3]:
			if not space.intersect_ray(PhysicsRayQueryParameters3D.create(a + s + Vector3.UP * up, b + s + Vector3.UP * up, 3)).is_empty():
				return false
	var mid := (a + b) * 0.5
	return not space.intersect_ray(PhysicsRayQueryParameters3D.create(mid + Vector3.UP * 0.6, mid + Vector3.DOWN * 1.0, 3)).is_empty()


static func flat(v: Vector3) -> Vector3:
	return Vector3(v.x, 0, v.z)


## Runs there in a line, leaps where the ground ends or the way is up, and opens the umbrella over a long way down.
func _hop(bot: Node, w: World, p: Player, to: Vector3) -> void:
	var d := flat(to - p.global_position)
	bot.turn(p, d, 0.3)
	Keys.bot_move = Vector2(0, clampf(d.length() / 0.8, 0.25, 1.0))
	if bot.clumsy > 0.0 and _by_hand(bot, p, d, to):
		return
	if p.is_on_floor():
		if bot.clumsy > 0.0 and d.length() < 6.0 and absf(angle_difference(p.cam.yaw, atan2(-d.x, -d.z))) > 0.8:
			Keys.bot_move = Vector2.ZERO        # first turn, then walk
			return
		if d.length() > 6.0 and not (bot.clumsy > 0.0 and here_is_narrow(p)):
			bot.hold("sprint")
		var ahead := p.global_position + d.normalized() * 0.9 + Vector3.UP * 0.6
		var ask := PhysicsRayQueryParameters3D.create(ahead, ahead + Vector3.DOWN * 2.2, 3)
		var hole := w.get_world_3d().direct_space_state.intersect_ray(ask).is_empty()
		if (hole and d.length() > 1.5) or (to.y > p.global_position.y + 0.5 and d.length() < 4.6):
			bot.press("jump", 0.34, 0.06)
	elif p.velocity.y < 1.5 and to.y > p.global_position.y - 1.0 and not p._leapt:
		bot.press("jump", 0.34, 0.06)
	elif d.length() > 1.2 and p.velocity.y < 0.0 and p._leapt or d.length() > 9.0:
		bot.hold("jump")


## On the ledges of the works nobody runs.
static func here_is_narrow(p: Player) -> bool:
	return p.global_position.x > 200.0 and p.global_position.y > 30.0


## What slow hands do besides: step aside where something stands in the way, slow down under the umbrella to turn, and close it over the place.
func _by_hand(bot: Node, p: Player, d: Vector3, to: Vector3) -> bool:
	var above := p.global_position.y > to.y + 1.0
	if p.mode == Player.Mode.GLIDE:
		var off := absf(angle_difference(p.cam.yaw, atan2(-d.x, -d.z)))
		var high := p.velocity.y < -1.0 and p.global_position.y - to.y > d.length() * 0.22 + 1.5      # out of the steam, and it will do even slowly
		Keys.bot_move = Vector2(0, 1.0 if off < 0.7 and d.length() > 9.0 and not (high and d.length() < 15.0) else (-1.0 if high else -0.6))
		if not above or d.length() > (2.0 + flat(p.velocity).length() * 0.35 if high else 3.0):      # one flies on a little after closing it
			bot.hold("jump")
		return true
	if _aside > 0.0:
		_aside -= 1.0 / 60.0
		Keys.bot_move = Vector2(_side, -0.3)
		return true
	if not p.is_on_floor():
		if p.velocity.length() < 0.5:       # wedged in between two things: out again backwards
			_wedged += 1.0 / 60.0
			if _wedged > 0.7:
				_wedged = 0.0
				_aside = 0.9
				_side = 1.0 if randf() < 0.5 else -1.0
		else:
			_wedged = 0.0
		return above and d.length() < 6.0 and p.velocity.y < 1.5      # it is right below: let oneself fall
	_held_up = _held_up + 1.0 / 60.0 if p.velocity.length() < 1.0 and d.length() > 1.5 else maxf(0.0, _held_up - 1.0 / 30.0)
	if _held_up > 0.7:
		_held_up = 0.0
		_aside = 0.7
		_side = 1.0 if randf() < 0.5 else -1.0
	return false


func _chase(bot: Node, w: World, p: Player) -> bool:
	var r: Node3D = w.rabbit
	if r.times >= 3 or not r.running:
		return true
	if _leg != r.times:
		_leg = r.times
		_i = 0
	var line: PackedVector3Array = r.way[_leg]
	var here := p.global_position
	if _leg == 2 and r.out_of_breath():
		if here.y < 27.0 and here.distance_to(r.global_position) > 8.0:
			return false
		_hop(bot, w, p, r.global_position)  # it sits in the square, and one sees it from the roofs
		return true
	if _leg == 1 and _i > 8 and here.y < 39.0 and p.is_on_floor():
		_i = 6                              # fell off: up the snow again
	if _leg == 1 and (_i in [6, 7] or _i == 8 and here.z < 253.2) and here.y < 39.0 and here.z < 255.0 and here.x > -44.0:
		_hop(bot, w, p, Vector3(-46, here.y, 257))     # between the wall and the snow: out by the end one came in at
		return true
	if _leg == 2 and bot.clumsy > 0.0 and here.y > 30.0 and here.y < 42.0 and here.z > 244.0 and p.mode != Player.Mode.GLIDE:
		return false                        # behind the house on the terrace: round it, by the path
	if _leg == 2 and here.y < 27.0 and p.is_on_floor():
		return false                        # down in the street: that is where it ends up as well
	while _i < line.size() - 1 and flat(line[_i] - here).length() < ((0.5 if bot.clumsy <= 0.0 else 0.9) if _leg == 1 and _i in [7, 8] else 1.5) and absf(line[_i].y - here.y) < 2.5:
		_i += 1
	var until: int = r.rests[_leg][mini(r._at, r.rests[_leg].size() - 1)]
	var to := line[mini(_i, until)]
	if r.out_of_breath() and here.distance_to(r.global_position) < 8.0:
		to = r.global_position
	_hop(bot, w, p, to)
	return true


## For the log, when nothing goes on.
func about(w: World, p: Player) -> String:
	var out := "floor %s, speed %.1v, boons %s" % [p.is_on_floor(), p.velocity, Game.boons]
	for i in 6 if w.id == "clockmoon" else 0:
		for x: Node3D in w.works._wheels[i]:
			var d: Vector3 = p.global_position - x.position
			if flat(d).length() < x.r + 1.5 and absf(d.y) < 4.0:
				out += "; wheel of step %d: from its middle %.1v, up %.1f of %.1f, turning %.1f" % [i + 1, d, x.up, x.rise, x.turning]
	return out


func _ride(bot: Node, w: World, p: Player, i: int) -> bool:
	if i < 0 or i > 5:
		return false
	var k: Node3D = w.works
	var here := p.global_position
	var up: Vector3 = k.landing(i)
	var from: Vector3 = k.step_at(i)
	var wheels: Array = k._wheels[i] if i != 3 else []
	if bot.clumsy > 0.0 and p.is_on_floor():
		if i == 3 and k.by_steam(here) and here.y < k._step_y[3] - 1.0 and flat(here - k.steam_foot()).length() > 3.0:
			_hop(bot, w, p, k.steam_foot())
			return true
		if k.helped(i) and i != 3 and here.y > k._step_y[i] + 2.0 and here.y < k._step_y[i + 1] - 1.0:
			_hop(bot, w, p, from)           # landed halfway: back to the steam
			return true
	# on something that moves, or in the air above it
	if i == 3 or k.helped(i):
		var s: Vector3 = k.foot(i)
		if flat(here - s).length() < 3.6 and here.y < k._step_y[5 if i == 3 else i + 1] + (10.0 if i == 3 else 4.0):
			if p.is_on_floor():
				bot.press("jump", 0.3, 0.1)
			else:
				bot.hold("jump")
				bot.turn(p, flat(s - here), 0.1)
				Keys.bot_move = Vector2(0, 0.5 if flat(here - s).length() > 1.0 else 0.0)
			return true
		if k.helped(i) and here.y > k._step_y[i] + 2.0:
			_hop(bot, w, p, up)
			return true
	elif i == 5:
		var bottom: Vector3 = k._board_home(0)
		if bot.clumsy > 0.0 and p.is_on_floor() and here.y < k._step_y[5] + 0.7 and flat(here - bottom).length() < 9.0:
			# stand before it, and step on as soon as a board has come to rest
			var before := bottom + flat(from - bottom).normalized() * 3.2
			var still: bool = k.resting() and fmod(k._tick, 1.0) < 0.8
			if still or flat(here - bottom).length() < 1.2:
				if flat(here - bottom).length() > 0.8:
					_hop(bot, w, p, Vector3(bottom.x, here.y, bottom.z))
			elif flat(here - before).length() > 1.0:
				_hop(bot, w, p, Vector3(before.x, here.y, before.z))
			return true
		if here.y > k._step_y[5] + 1.2:
			if here.y > k._step_y[6] - 0.8 and k.resting() or here.y > k._step_y[6] + 0.8 or flat(here - bottom).dot(flat(up - bottom).normalized()) > 2.6:
				_hop(bot, w, p, up)
			return true
		if p.is_on_floor() and not k.resting() and here.y > k._step_y[5] + 0.7:
			return true                     # on a board that has begun to rise
		if flat(here - from).length() < 9.0:
			if k.resting() or flat(here - bottom).length() < 1.4:
				_hop(bot, w, p, bottom)
			return true
	else:
		var on := -1
		for n in wheels.size():
			var d: Vector3 = here - wheels[n].position
			if flat(d).length() < wheels[n].r + 0.1 and d.y > -0.3 and d.y < 2.6:
				on = n
		if on >= 0:
			var x: Node3D = wheels[on]
			_next = on
			if x.rise > 0.0 and x.up < x.rise - 0.35:
				if flat(here - x.position).length() > 1.4:
					_hop(bot, w, p, x.position + Vector3.UP * 0.3)
				return true
			_next = on + 1
			_hop(bot, w, p, wheels[on + 1].position + Vector3.UP * 0.3 if on + 1 < wheels.size() else up)
			return true
	if not p.is_on_floor() and here.y > k._step_y[i] + 2.0:
		var on_to: Vector3 = wheels[_next].position + Vector3.UP * 0.3 if _next < wheels.size() else up
		_hop(bot, w, p, on_to if here.y > on_to.y - 3.0 else from)      # not from below, against the wheel
		return true
	if _cross(bot, w, p, i):
		return true
	if here.y < k._step_y[i] - 2.0:
		_i = 0                              # down in the cutting
	if here.y > k._step_y[i] - 1.2 and here.y < k._step_y[i] + 2.2:
		if flat(here - from).length() < 2.0 or _i != i + 100 and flat(here - from).length() > 8.0 and here.x > from.x:
			_i = i + 100
		_hop(bot, w, p, k.foot(i) if _i == i + 100 else from)
		return true
	return false


## Steam has come to where one lies: up in it, and over onto the step.
func _lifted(bot: Node, w: World, p: Player) -> bool:
	var k: Node3D = w.works
	var here := p.global_position
	var step := k.step_at(clampi(w._step, 1, 5)) as Vector3
	var foot: Vector3 = k.out.global_position
	if here.y > step.y + 2.0 and (flat(here - foot).length() > 3.0 or here.y > step.y + 5.0):
		_hop(bot, w, p, step)
	elif flat(here - foot).length() > 2.0:
		_hop(bot, w, p, foot)
	elif p.is_on_floor():
		bot.press("jump", 0.3, 0.1)
	else:
		bot.hold("jump")
	return true


## On a step, from its western half over the cutting to its eastern one, by the wheel that lies there.
func _cross(bot: Node, w: World, p: Player, i: int) -> bool:
	var k: Node3D = w.works
	var here := p.global_position
	var from: Vector3 = k.step_at(i)
	var b: Vector3 = k._bridges[i].position
	if i == 3 and here.y < from.y - 0.7:
		var to: Vector3 = k.way_back(3, here)
		if flat(here - to).length() > 14.0 or here.y < to.y - 4.0:
			return false
		if bot.clumsy > 0.0 and p.is_on_floor() and flat(here - to).length() < 2.4 and here.y > to.y - 0.4:
			return true                     # it rises, and one lets it
		if flat(here - to).length() > 1.2 or not p.is_on_floor():
			_hop(bot, w, p, to + Vector3.UP * 0.4)
		return true
	if i == 3 and here.x > from.x + 3.0 and here.x < k.landing(3).x - 4.0 and here.y > from.y - 1.0:
		_hop(bot, w, p, from)               # brought up behind the step
		return true
	if i == 0 or absf(here.y - k._step_y[i]) > 0.7 or here.x > b.x + 1.0:
		return false
	_hop(bot, w, p, b + Vector3(1.5, 0.3, 0) if flat(here - b).length() > 1.6 else from)
	return true
