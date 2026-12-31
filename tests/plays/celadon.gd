extends RefCounted
## What takes thought or nimble feet in World 2: leaping from stone to stone and from cushion to cushion, and answering the bells.

const Cloud := preload("res://worlds/celadon/cloud.gd")
const Wings := preload("res://tests/plays/candlestar.gd")

var _wings := Wings.new()
var _been := Vector3.INF
var _here_since := 0.0
var _wind := 0.0                      ## when it last tried a jump against something


## Returns true while it is busy with a riddle.
func help(bot: Node, w: World, p: Player, goal: String) -> bool:
	if p.mode == Player.Mode.RIDE:
		return true
	if _round_the_mill(bot, w, p):
		return true
	match goal:
		"celadon.goal.cloud.fly":
			_wings.fly(bot, w, p, w.place("cloud_top"))
			return true
		"celadon.goal.temple.way", "celadon.goal.mill.way":
			return _off_the_top(bot, w, p)
		"celadon.goal.leap":
			return _stones(bot, p)
		"celadon.goal.cloud.foot", "celadon.goal.cloud.climb", "celadon.goal.cloud.wind", "celadon.goal.cloud.ride", "celadon.goal.cloud.last":
			return _cushions(bot, w, p)
		"celadon.goal.cloud.caught":
			return _caught(bot, p)
		"celadon.goal.cloud.way":
			return _off_the_wall(bot, w, p)
		"celadon.goal.cloud.back":
			return _shove(bot, p) or _off_the_wall(bot, w, p) or _ride_up(bot, w, p)
		"celadon.goal.temple.play":
			return _bells(bot, w, p)
	return false


## The mill stands between the terraces and its own quay: off the doorstep, and round the corner of the house.
func _round_the_mill(bot: Node, w: World, p: Player) -> bool:
	var house: Prop = w.mill.house
	var sill := house.global_transform.affine_inverse() * p.global_position
	if absf(sill.y) > 4.0 or not p.is_on_floor() and sill.y > 2.0:
		return false
	var to := Vector3.INF
	if bot.goal.begins_with("celadon.goal.mill.") and not bot.goal.ends_with("kindle") and absf(sill.x) < 14.0 and sill.z > -14.0 and sill.z < 7.0 and sill.x > -8.0:
		to = Vector3(sill.x, 0, -8.5) if sill.x < 3.0 and sill.z > -6.0 and sill.z < 0.0 else (Vector3(10.5, 0, -7.5) if sill.x < 9.0 and sill.z < -3.0 else Vector3(10.5, 0, 9.0))
	elif absf(sill.x) < 3.0 and sill.z > -5.5 and sill.z < -1.0:
		to = Vector3(sill.x, 0, -9)
	elif sill.z > 1.0 and sill.z < 6.0 and sill.x > -2.0 and sill.x < 7.5:
		to = Vector3(9.5, 0, 4.0)
	elif sill.x > 7.0 and sill.x < 11.0 and sill.z > -4.0 and sill.z < 6.0 and bot.goal.ends_with("kindle"):
		to = Vector3(9.5, 0, -6.0)
	if not to.is_finite():
		return false
	bot.turn(p, (house.global_transform * to - p.global_position) * Vector3(1, 0, 1), 0.3)
	Keys.bot_move = Vector2(0, 1)
	if bot.clock - _wind > 2.5:
		_wind = bot.clock
		bot.press("jump", 0.4, 0.05)
	return true


func _stones(bot: Node, p: Player) -> bool:
	var here := p.global_position
	if absf(here.z - 318.0) > 3.0 or here.x > 84.0 or here.y < 0.6 and p.is_on_floor():
		return false
	for x: float in [78.4, 69.6, 61.4, 51.4]:
		if x < here.x - 1.4:
			_leap(bot, p, Vector3(x, 1.3, 318.0), 0.75)
			return true
	return false


## From where one stands to a place, with the second leap at the top of the first and the eyes on the landing.
func _leap(bot: Node, p: Player, to: Vector3, brink: float) -> void:
	var d := to - p.global_position
	var flat := Vector3(d.x, 0, d.z)
	bot.turn(p, flat, 0.35)
	if p.is_on_floor():
		if flat.length() < 2.0 and d.y > 0.5 and d.y < 3.0:
			bot.press("jump", 0.4, 0.05)    # right above one's head: up through the needles
			return
		if not _seen(p, to):
			return                          # look first, then run
		Keys.bot_move = Vector2(0, 1)
		bot.hold("sprint")
		if d.y > 0.9 and flat.length() < 3.6 and not _edge(p, flat.normalized(), brink):
			bot.turn(p, -flat, 0.5)
			return
		if d.y > 0.9 and flat.length() < 5.0:
			bot.press("jump", 0.4, 0.05)
			return
		var ahead := absf(angle_difference(p.cam.yaw, atan2(-flat.x, -flat.z))) < 0.15
		if ahead and _edge(p, flat.normalized(), brink):
			bot.press("jump", 0.4, 0.05)
		return
	var left := flat.length()
	var root := p.velocity.y * p.velocity.y - 2.0 * 26.0 * d.y
	var fall := maxf(0.15, (p.velocity.y + sqrt(maxf(0.0, root))) / 26.0)
	if p._leaps < Game.leaps() and p.velocity.y < 1.5 and (root <= 4.0 or left - 1.2 > 8.0 * fall):
		bot.press("jump", 0.4, 0.05)
	var v := Vector3(p.velocity.x, 0, p.velocity.z).length()
	Keys.bot_move = Vector2(0, clampf((left / fall - v) * 0.8 + 0.4, -1.0, 1.0)) if _seen(p, to) else Vector2.ZERO
	if left > 3.0:
		bot.hold("sprint")


## Straight ahead on the screen, or nearly.
func _seen(p: Player, to: Vector3) -> bool:
	var d := to - p.global_position
	return absf(angle_difference(p.cam.yaw, atan2(-d.x, -d.z))) < 0.35


## Is there nothing to stand on this far ahead?
func _edge(p: Player, way: Vector3, brink: float) -> bool:
	var from := p.global_position + way * brink + Vector3.UP * 0.5
	var ask := PhysicsRayQueryParameters3D.create(from, from - Vector3.UP * 1.4, 3, [p.get_rid()])
	return p.get_world_3d().direct_space_state.intersect_ray(ask).is_empty()


func _cushions(bot: Node, w: World, p: Player) -> bool:
	var c: Node = w.cloud
	var k: int = c.next()
	var here := p.global_position
	var to: Vector3 = c.at[k]
	var far := Vector2(here.x - to.x, here.z - to.z).length()
	if c.reached < 0 and far > 9.0 or far > 25.0 and p.is_on_floor():
		return false                   # no leap: on foot, or down under the umbrella
	var now: int = c.reached
	if not p.is_on_floor() and p.mode == Player.Mode.AIR and p._off_ground > 0.5 and p.velocity.y < -6.0 and _drop(bot, p, to):
		return true
	if now >= 0 and Cloud.STEPS[now][3] == Cloud.MIST and not p.is_on_floor():
		return _rise(bot, p, c.at[now], to)
	if Cloud.STEPS[k][3] == Cloud.MIST and far < 3.0 and here.y > to.y - 1.0:
		return _rise(bot, p, to, Vector3.INF)
	if Cloud.STEPS[k][3] == Cloud.ROCK and p.is_on_floor() and absf(here.y - to.y) < 5.0:
		return false
	if now >= 0 and Cloud.STEPS[now][3] == Cloud.THROW and not p.is_on_floor():
		if p.velocity.y > -2.0:
			bot.hold("sprint")
			bot.turn(p, to - here, 0.3)
			Keys.bot_move = Vector2(0, 1.0 if _seen(p, to) else 0.0)
			return true
	_leap(bot, p, to, 0.55)
	return true


## The mist does it all: into the air, and hold on.
func _caught(bot: Node, p: Player) -> bool:
	if p.is_on_floor():
		bot.press("jump", 0.4, 0.3)
	else:
		bot.hold("jump")
	return true


## Under the umbrella in the mist, and out of it towards the next place once it lies below.
func _rise(bot: Node, p: Player, foot: Vector3, to: Vector3) -> bool:
	if p.is_on_floor():
		bot.press("jump", 0.4, 0.2)
		return true
	if to != Vector3.INF and _drop(bot, p, to):
		return true
	bot.hold("jump")
	var d := foot - p.global_position
	if to != Vector3.INF and p.global_position.y > to.y + 5.0:
		d = to - p.global_position
		d.y = 0.0
		bot.turn(p, d, 0.15)
		Keys.bot_move = Vector2(0, 1.0 if d.length() > 7.0 else -0.6)
		return true
	d.y = 0.0
	if d.length() > 2.2:
		bot.turn(p, d, 0.2)
		Keys.bot_move = Vector2(0, -0.6)
	return true


## Close enough above a place to shut the umbrella and come down on it.
func _drop(bot: Node, p: Player, to: Vector3) -> bool:
	var d := to - p.global_position
	var flat := Vector3(d.x, 0, d.z)
	if d.y > -0.5 or d.y < -16.0:
		return false
	var secs := sqrt(-2.0 * d.y / 26.0)
	if flat.length() > maxf(7.0, Vector3(p.velocity.x, 0, p.velocity.z).length()) * secs + 0.6:
		return false
	bot.turn(p, flat, 0.4)
	var v := Vector3(p.velocity.x, 0, p.velocity.z).length()
	Keys.bot_move = Vector2(0, clampf((flat.length() / secs - v) * 0.8 + 0.3, -1.0, 1.0))
	return true


## From the Cloud Terrace straight on under the umbrella.
func _off_the_top(bot: Node, w: World, p: Player) -> bool:
	var out := p.global_position - w.place("cloud_top")
	out.y = 0.0
	if p.global_position.y < 80.0 or p.mode == Player.Mode.GLIDE or out.length() > 90.0:
		return false
	var ahead: Vector3 = bot.goal_at - p.global_position
	ahead.y = 0.0
	bot.turn(p, ahead if out.length() < 14.0 else ahead.normalized() + out.normalized(), 0.2)
	Keys.bot_move = Vector2(0, 1)
	if p.is_on_floor():
		bot.press("jump", 0.4, 0.1)
	else:
		bot.press("jump", 0.9, 0.1)
	return true


## Hung up on the steep foot of the pinnacle after a fall: away from it and down, now more to the left, now more to the right.
func _off_the_wall(bot: Node, w: World, p: Player) -> bool:
	var out := p.global_position - w.place("cloud_top")
	out.y = 0.0
	var mist: Vector3 = w.cloud.foot(p.global_position) - p.global_position
	var wide := 75.0 if p.global_position.y > 26.0 else (50.0 if p.is_on_floor() else 62.0)
	if out.length() > wide or p.global_position.y < 16.0 or p.global_position.y > 84.0 or Vector2(mist.x, mist.z).length() < 7.0:
		return false
	bot.turn(p, out.rotated(Vector3.UP, [0.0, 0.9, -0.9, 1.8, -1.8][int(bot.clock / 2.5) % 5]), 0.5)
	Keys.bot_move = Vector2(0, 1)
	bot.press("jump", 0.3, 0.3)
	return true


## Eight seconds in the same place: off in any other direction, a new one every two and a half.
func _shove(bot: Node, p: Player) -> bool:
	if p.global_position.distance_to(_been) > 4.0:
		_been = p.global_position
		_here_since = bot.clock
	if bot.clock - _here_since < 8.0:
		return false
	bot.turn(p, Vector3.FORWARD.rotated(Vector3.UP, int(bot.clock / 2.5) * TAU * 0.382), 0.5)
	Keys.bot_move = Vector2(0, 1)
	bot.press("jump", 0.25, 0.3)
	return true


func _ride_up(bot: Node, w: World, p: Player) -> bool:
	var foot: Vector3 = w.cloud.foot(p.global_position)
	var d := foot - p.global_position
	if Vector2(d.x, d.z).length() > 3.2 and p.is_on_floor():
		bot.go(p, w, foot, 1.0 / 60.0)
		return true
	return _rise(bot, p, foot, w.cloud.at[Cloud.WEST])


func _bells(bot: Node, w: World, p: Player) -> bool:
	var want: int = w.bells.wanted()
	if want < 0 or p.spot == w.bells._spots[want] or p.global_position.distance_to(_been) > 0.5:
		_been = p.global_position
		_here_since = bot.clock
	if want < 0:
		return p.global_position.distance_to(w.temple.global_position) < 8.0
	var at: Vector3 = w.bells.stand(want)
	if p.spot == w.bells._spots[want]:
		bot.press("use", 0.05, 0.7)
	else:
		var d := at - p.global_position
		if d.length() > 9.0:
			return false
		var way := Vector3(d.x, 0, d.z)
		var monk: Vector3 = (w.people.yisheng.global_position - p.global_position) * Vector3(1, 0, 1)
		var beside := way.normalized().cross(monk).y
		if absf(beside) < 0.9 and monk.length() < way.length() and monk.dot(way) > 0.0:
			way = way.rotated(Vector3.UP, 0.9 if beside < 0.0 else -0.9)      # he sits in the middle of them: round him
		if bot.clock - _here_since > 1.5:       # up on something, or against it: off, another way every time
			way = Vector3.FORWARD.rotated(Vector3.UP, int(bot.clock / 1.2) * TAU * 0.382)
			bot.press("jump", 0.25, 0.3)
		bot.turn(p, way, 0.3)
		Keys.bot_move = Vector2(0, 0.7)
	return true
