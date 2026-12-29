extends RefCounted
## What takes a pair of wings in World 6.

const FLIES: Array[String] = ["candlestar.goal.stray", "candlestar.goal.home", "candlestar.goal.wick", "candlestar.goal.look", "candlestar.goal.kun",
	"candlestar.goal.whale.up", "candlestar.goal.whale.join", "candlestar.goal.whale.dive", "candlestar.goal.whale.kindle",
	"candlestar.goal.crane.up", "candlestar.goal.crane.join", "candlestar.goal.crane.kindle",
	"candlestar.goal.dragon.up", "candlestar.goal.dragon.join", "candlestar.goal.dragon.pearl", "candlestar.goal.dragon.kindle"]

var _late: Array[Array] = []           ## [when, pitch]: where clumsy hands have been told to look and do not look yet


## Returns true while it is busy with a riddle.
func help(bot: Node, w: World, p: Player, goal: String) -> bool:
	if not Game.can("fly") or p.mode == Player.Mode.RIDE or not bot.goal_at.is_finite():
		return false
	var to: Vector3 = bot.goal_at
	if not (goal in FLIES):
		# far away, or up in the air: fly there; the last steps are walked
		var high := p.global_position.y - maxf(w.land.y_at(p.global_position.x, p.global_position.z), 0.0)
		if high < 3.5 and Vector2(to.x - p.global_position.x, to.z - p.global_position.z).length() < 40.0:
			return false
		fly(bot, w, p, to)
		return true
	var stands: bool = goal.ends_with("kindle") or goal.ends_with("look") or goal.ends_with("wick") or goal.ends_with("kun")
	if p.spot and p.spot.global_position.distance_to(to) < 6.0 and stands:
		bot.press("use", 0.05, 0.8)
		return true
	fly(bot, w, p, to + Vector3.UP * (0.5 if stands else -0.8))
	return true


## Up and down as bot.gd looks about: clumsy hands come late, have a pace of their own and never rest quite on the mark.
func look(bot: Node, p: Player, pitch: float) -> void:
	if bot.clumsy <= 0.0:
		p.cam.pitch = lerpf(p.cam.pitch, pitch, 0.3)
		return
	_late.append([bot.clock + bot.clumsy, pitch])
	while _late.size() > 1 and _late[1][0] <= bot.clock:
		_late.pop_front()
	if _late[0][0] > bot.clock:
		return
	var off: float = _late[0][1] + 0.04 * sin(bot.clock * 1.3) + 0.03 * sin(bot.clock * 3.7) - p.cam.pitch
	if bot.mouse:
		p.cam.pitch += clampf(off * 6.0, -4.0, 4.0) / 60.0
	elif absf(off) > 0.1:
		p.cam.pitch += signf(off) * 2.2 / 60.0


## The end of a flight to something that stands on the ground: on the same ground already it is a walk; close by one stops first.
func _lands(bot: Node, w: World, p: Player, to: Vector3, flat: float) -> bool:
	var ground := w.land.y_at(to.x, to.z)
	if flat > 14.0 or to.y > ground + 4.0:
		return false
	if p.is_on_floor() and p.global_position.y > ground - 1.5:
		Keys.bot_move = Vector2(0, clampf(flat / 3.0, 0.3, 1.0))
		return true
	if p.mode == Player.Mode.FLY and Vector2(p.velocity.x, p.velocity.z).length() > 9.0:
		bot.hold("jump")
		return true
	return false


## Looks at the place and holds the key; over the ground it first gains some height. Things in the way are flown over.
func fly(bot: Node, w: World, p: Player, to: Vector3) -> void:
	var off := to - p.global_position
	var flat := Vector2(off.x, off.z).length()
	bot.turn(p, off, 0.25)
	if bot.clumsy > 0.0 and _lands(bot, w, p, to, flat):
		return
	if bot.clumsy > 0.0 and flat < 30.0 and flat > absf(off.y) and p.mode == Player.Mode.FLY and absf(angle_difference(p.cam.yaw, atan2(-off.x, -off.z))) > 1.2:
		bot.hold("jump")               # past it: stop, and look round for it first
		return
	if flat < 1.6 and absf(off.y) < 2.5 and p.is_on_floor():
		Keys.bot_move = Vector2(0, 0.4)
		return
	var up := atan2(off.y, maxf(flat, 0.5))
	if flat < 4.0 and off.y < 0.0 and off.y > -4.0:
		return                         # let go and drop the last bit
	if flat < 3.0 and off.y < -1.0:
		up = -1.3
	for i in range(1, 6):
		var q := p.global_position + Vector3(off.x, 0, off.z).normalized() * i * 7.0
		if i * 7.0 < flat - 4.0 and w.land.y_at(q.x, q.z) + 3.0 > p.global_position.y + tan(up) * i * 7.0:
			up = maxf(up, atan2(w.land.y_at(q.x, q.z) + 5.0 - p.global_position.y, i * 7.0))
	look(bot, p, clampf(up - 0.12, -1.25, 0.95))
	Keys.bot_move = Vector2(0, 1.0 if flat > 6.0 or absf(off.y) > 3.0 else 0.45)
	if p.is_on_floor():
		bot.press("jump", 0.5, 0.1)
	else:
		bot.hold("jump")
