extends RefCounted
## What somebody works out alone in a mote world.

static var home := false              ## when all is done: out by the light, not deeper

var _have := 0
var _on := 0                          ## the stone one stands on, 0 for the ground
var _begun := false                   ## stands at the foot of the stair
var _wait := 0.0                      ## how long the lamps have been watched
var _lost := false                    ## stands where no path leads on
var _look_again := 0.0
var _from := Vector3.INF
var _aside := 0.0
var _still := 0                       ## looks without having got anywhere
var _back := false                    ## has run past a ring
var _low := false                     ## in the rising air, and not high enough yet


## Returns true while it is busy with a riddle.
func help(bot: Node, w: World, p: Player, goal: String) -> bool:
	# every ring, every perch is a goal of its own
	var g := w.current_goal()
	if g.has("have") and g.have.call() != _have:
		_have = g.have.call()
		bot._near = INF
		bot._calm = 0.0
		bot._fresh = 0.0
	if goal in ["mote.goal.gather", "mote.goal.bird", "mote.goal.colour", "mote.goal.rings"] and _stranded(bot, w, p, w.goal_end(g)):
		return true
	if goal == "mote.goal.shades" and _stranded(bot, w, p, w.goal_end(g), 10.0):     # they come to meet one
		return true
	if goal.begins_with("mote.goal.top") and _flat(p.global_position, w.place("open")) > 16.0 and _stranded(bot, w, p, w.place("open")):
		return true
	var aloft := p.global_position.y > w.land.y_at(p.global_position.x, p.global_position.z) + 3.0      # on a stone in the air
	if not aloft and not goal.begins_with("mote.goal.top") and goal != "mote.goal.rings.air" and _at_an_edge(bot, w, p):
		return true
	match goal:
		"mote.goal.top.drums":
			_drums(bot, w, p)
			return true
		"mote.goal.top.stones":
			return _stones(bot, w, p)
		"mote.goal.lamps":
			return _lamps(bot, w, p)
		"mote.goal.rings":
			return _path(bot, w, p)
		"mote.goal.on":
			if p.spot and p.spot.label == ("mote.use.out" if home else "ui.use.enter"):
				bot.press("use", 0.05, 0.6)    # nobody looks for another way who is offered what they came for
				return true
			if p.global_position.y > w.land.y_at(p.global_position.x, p.global_position.z) + 3.0:
				_down(bot, w, p)
				return true
			if home and w.way_home.is_finite():
				if not _stranded(bot, w, p, w.way_home):
					bot.go(p, w, w.way_home, 1.0 / 60.0)
				return true
			return _stranded(bot, w, p, w.goal_end(g))
		"mote.goal.top.air":
			return _float(bot, w, p)
		"mote.goal.rings.air":
			return _rings(bot, w, p)
	return false


## Nobody runs at full speed towards a drop: slower there, and round to where the way goes on.
func _at_an_edge(bot: Node, w: World, p: Player) -> bool:
	var v := Vector3(p.velocity.x, 0, p.velocity.z)
	if not bot.mouse and p.is_on_floor() and v.length() < 2.0 and bot._at < bot._path.size():
		# with arrow keys: first look round, then walk on
		var on: Vector3 = (bot._path[bot._at] - p.global_position) * Vector3(1, 0, 1)
		var ahead := p.global_position + Vector3.FORWARD.rotated(Vector3.UP, p.cam.yaw) * 3.0
		if on.length() > 0.5 and absf(angle_difference(p.cam.yaw, atan2(-on.x, -on.z))) > 0.4 and w.way.floor_at(ahead.x, ahead.z) < p.global_position.y - 2.6:
			bot.turn(p, on)
			return true
	if not p.is_on_floor() or v.length() < 2.0 or bot._at >= bot._path.size():
		return false
	var here := p.global_position
	var there := here + v * 0.45
	if w.way.floor_at(there.x, there.z) > here.y - 0.8 - 0.6 * v.length() * 0.45:
		return false
	var to: Vector3 = (bot._path[bot._at] - here) * Vector3(1, 0, 1)
	bot.turn(p, to)
	Keys.bot_move = Vector2(0, 0.5 if to.angle_to(v) < 0.4 else 0.0)
	return true


static func _flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


func _run(bot: Node, p: Player, to: Vector3, aside := 0.0) -> void:
	var d := Vector3(to.x - p.global_position.x, 0, to.z - p.global_position.z)
	var push := clampf(d.length() / 1.2, 0.3, 1.0)
	if d.length() < (aside if bot.mouse else 8.0):
		# the camera turns slowly without a mouse: small steps are made to all sides instead. And whoever turns to a drum
		# at arm's length and runs goes round it for ever, mouse or not
		var side := d.normalized().rotated(Vector3.UP, -p.cam.yaw)
		Keys.bot_move = Vector2(side.x, -side.z) * push
		return
	bot.turn(p, d)
	Keys.bot_move = Vector2(0, push)


## On a height that no path leads down from: straight down, with a leap now and then.
func _stranded(bot: Node, w: World, p: Player, to: Vector3, short := 4.0) -> bool:
	if not to.is_finite():
		return false
	if bot.clock > _look_again and (p.is_on_floor() or not _lost or bot.clock > _look_again + 2.0):      # in the middle of a leap one cannot tell
		_look_again = bot.clock + 1.0
		var on := w.way.walk(p.global_position, to)
		_still = _still + 1 if p.global_position.distance_to(_from) < 1.5 else 0
		_lost = p.is_on_floor() and on.size() > 0 and _flat(on[-1], to) > short or _lost and not p.is_on_floor() or _still > 5
		_from = p.global_position
		if _lost:
			_aside = _aside + 0.9 if _still else 0.0
			bot.press("jump", 0.2)
	if _lost:
		if fmod(bot.clock, 1.0) > 0.5 and bot.clock < _look_again:
			bot.press("jump", 0.2)
		var off := w.place("landmark")
		if _flat(off, p.global_position) < 12.0:
			off = to
		_run(bot, p, p.global_position + ((off - p.global_position) * Vector3(1, 0, 1)).normalized().rotated(Vector3.UP, _aside) * 9.0)
	return _lost


## With the umbrella open in the middle of the rising air.
func _rise(bot: Node, p: Player, foot: Vector3) -> void:
	bot.hold("jump")
	var d := Vector3(foot.x - p.global_position.x, 0, foot.z - p.global_position.z)
	if d.length() > 0.4:
		bot.turn(p, d, 0.3)
	if d.length() > 3.0:
		Keys.bot_move = Vector2(0, 0.6)


## Onto the first drum, and from there each leap is steered to the next one.
func _drums(bot: Node, w: World, p: Player) -> void:
	var here := p.global_position
	var drums: Array = w.task.drums
	var next := 0
	for i in drums.size():
		if here.y > drums[i].position.y - 1.2 and (i == 0 or here.y > drums[i].position.y - 0.9):
			next = i
	if p.is_on_floor():
		var to: Vector3 = drums[next].position
		if Vector2(to.x - here.x, to.z - here.z).length() > 5.0:
			bot.go(p, w, w.land.ground(to.x, to.z), 1.0 / 60.0)
			return
		_run(bot, p, to, 2.5)
		if Vector2(to.x - here.x, to.z - here.z).length() < 2.6:
			bot.press("jump", 0.2, 0.5)
		return
	# in the air: towards what lies above, once the throw is high enough for it, and that stays so on the way down
	var to: Vector3 = drums[next].position
	var high := here.y + maxf(p.velocity.y, 0.0) ** 2 / (2.0 * Player.RISE)
	for q: Vector3 in drums.map(func(d: Node3D) -> Vector3: return d.position) + [w.task.top]:
		if q.y < high + 0.2:
			to = q
	_run(bot, p, to, 2.5)


## From stone to stone: to the edge, a leap, and down in the middle of the next.
func _stones(bot: Node, w: World, p: Player) -> bool:
	var steps: PackedVector3Array = w.task.steps
	var here := p.global_position
	if p.spot and p.spot.label == "mote.use.up":
		bot.press("use", 0.05, 0.5)        # after a fall a light leads back up
		return true
	if here.distance_to(steps[1]) > 7.0 and here.y < steps[1].y + 0.5 and not w.near(w.place("open"), 13.0):
		return false
	# from the ground one goes round to where the stair begins
	if p.is_on_floor() and here.y < steps[1].y - 0.2:
		_on = 0
		if _flat(here, steps[0]) > 0.9 and not _begun:
			bot.go(p, w, steps[0], 1.0 / 60.0)
			return true
		_begun = _flat(here, steps[0]) < 2.5
	var k := 0
	for i in range(1, steps.size()):
		if Vector2(steps[i].x - here.x, steps[i].z - here.z).length() < 1.5 and absf(here.y - steps[i].y) < (0.5 if p.is_on_floor() else 0.0):
			k = i
	if p.is_on_floor():
		_on = k
	var to := steps[mini(_on + 1, steps.size() - 1)]
	_run(bot, p, to)
	if p.is_on_floor():
		# stand, turn to the next stone, and only then leap
		var off := absf(angle_difference(p.cam.yaw, atan2(here.x - to.x, here.z - to.z)))
		if off > 0.35 and bot.mouse:
			Keys.bot_move = Vector2.ZERO
		else:
			bot.press("jump", 0.3, 0.1)
	return true


func _lamps(bot: Node, w: World, p: Player) -> bool:
	if not w.near(w.place("open"), 10.0):
		return false
	_wait += 1.0 / 60.0
	if _wait < 5.0:
		return true
	var s: Spot = w.task.right()
	if p.spot == s:
		bot.press("use", 0.05, 0.5)
	else:
		var middle: Vector3 = w.place("open")
		_run(bot, p, s.global_position + (middle - s.global_position).normalized() * 0.8)
	return true


## Straight through a ring that hangs over the path, and back to before it when it was missed.
func _path(bot: Node, w: World, p: Player) -> bool:
	var ring: Transform3D = w.rings._at[w.rings.next]
	if p.global_position.distance_to(ring.origin) > 6.0 or not p.is_on_floor():
		_back = false
		return false
	var z := (ring.affine_inverse() * p.global_position).z
	_back = z < 1.5 if _back else z < -1.0
	bot.hold("sprint")
	_run(bot, p, ring.origin + ring.basis.z * (2.4 if _back else -2.0))
	return true


## Off whatever hangs in the air, and down.
func _down(bot: Node, w: World, p: Player) -> void:
	bot._fresh = 0.0
	var to := w.place("landmark")
	if _flat(to, p.global_position) < 12.0:
		to = w.goal_end(w.current_goal())
	_run(bot, p, p.global_position + (to - p.global_position) * Vector3(1, 0, 1))
	if not p.is_on_floor() and Game.can("glide") and _flat(to, p.global_position) > 6.0:      # under the umbrella one sails past what lies below
		bot.hold("jump")


## Up in the rising air until the stone lies below, over to it, and the umbrella shut above its middle.
func _float(bot: Node, w: World, p: Player) -> bool:
	var top: Vector3 = w.task.top
	var foot: Vector3 = w.way.lift_to(top)[0]
	var here := p.global_position
	var flat := Vector2(foot.x - here.x, foot.z - here.z).length()
	if p.is_on_floor() and here.y < top.y - 2.0:
		_low = true
		if flat > 1.0:
			bot.go(p, w, foot, 1.0 / 60.0)
		else:
			bot.press("jump", 0.3, 0.2)
		return true
	var far := Vector2(top.x - here.x, top.z - here.z).length()
	if _low and flat > 7.0:
		bot.go(p, w, foot, 1.0 / 60.0)
		return true
	if _low and here.y < top.y + 2.5:
		_rise(bot, p, foot)
		return true
	_low = false
	_run(bot, p, top)
	if flat > 4.8 and far < 13.0:
		Keys.bot_move = Vector2(0, -1)         # leans back to brake
	if far > 3.4 + 0.25 * Vector2(p.velocity.x, p.velocity.z).length():
		bot.hold("jump")
	return true


func _rings(bot: Node, w: World, p: Player) -> bool:
	var ring: Vector3 = w.rings._at[w.rings.next].origin
	var foot: Vector3 = w.task.foot
	var here := p.global_position
	var flat := Vector2(foot.x - here.x, foot.z - here.z).length()
	if p.is_on_floor():
		_low = true
		if _stranded(bot, w, p, foot):
			return true
		if flat > 1.2:
			bot.go(p, w, foot, 1.0 / 60.0)
		else:
			bot.press("jump", 0.3, 0.2)
		_low = true
		return true
	if _low and flat > 8.0:                # only a leap on the way there
		bot.go(p, w, foot, 1.0 / 60.0)
		return true
	if _low or here.y < ring.y + 4.0:      # rising air may have carried it too high: let go
		bot.hold("jump")
	var highest := here.y > foot.y + 10.0 and absf(p.velocity.y) < 0.3      # it carries no further: the ring comes down to whoever flies towards it
	if _low and here.y < ring.y + 1.0 and not highest:
		_rise(bot, p, foot)
		return true
	_low = false
	# towards the first ring that lies ahead; one that was missed is left for the next flight
	var to := Vector3.INF
	for i in range(w.rings.next, w.rings._at.size()):
		var by: Transform3D = w.rings._at[i]
		var off := by.affine_inverse() * here
		if off.z > 2.0 and absf(off.x) < off.z * 1.6 + 3.0:
			to = by.origin - by.basis.z * 2.0
			break
	if to == Vector3.INF:
		# all that are left hang the other way round: straight to the one that is marked, or first up again in the rising air
		if here.y < ring.y - 6.0:
			_low = true
			return true
		to = ring + (ring - here).normalized() * 2.0
	bot.turn(p, Vector3(to.x - here.x, 0, to.z - here.z), 0.5)
	Keys.bot_move = Vector2(0, 1.0)
	return true
