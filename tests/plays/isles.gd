extends RefCounted
## What somebody works out alone in World 1.

const AHEAD := 4.5                    ## metres along the way at which a walker looks

var _lost := 0.0                      ## seconds for which it goes by its eyes alone


## Returns true while it is busy with a riddle.
func help(bot: Node, w: World, p: Player, goal: String) -> bool:
	if bot.clumsy > 0.0 and p.mode in [Player.Mode.WALK, Player.Mode.AIR]:
		_look_ahead(bot, w, p)
		if _by_eye(bot, p):
			return true
	elif bot.clumsy > 0.0 and p.mode == Player.Mode.RIDE and w.boat:
		_look_over_the_bow(bot, w.boat.global_position)
	match goal:
		"isles.goal.obs.mirrors", "isles.goal.obs.way":
			for i in 3:
				if w.mirrors.off(i) != 0:
					var at: Vector3 = w.mirrors._at[i + 1]
					if p.global_position.distance_to(at) < 2.2 and p.spot == w.mirrors._spots[i]:
						bot.press("use", 0.05, 0.75)
					else:
						bot.go(p, w, at + (p.global_position - at).normalized() * 0.9, 1.0 / 60.0)
					return true
		"isles.goal.arch.boat":
			if not w.boat.manned:
				if p.spot and p.spot.label == "ui.use.board":
					bot.press("use", 0.05, 1.0)
					return true
	return false


## Nobody turns back for a bend of the way they have overshot: they look some steps ahead and go there. On a stair they keep closer to it.
func _look_ahead(bot: Node, w: World, p: Player) -> void:
	var way: PackedVector3Array = bot._path
	if way.size() < 3:
		return
	var here := p.global_position
	var nearest: int = bot._at
	for i in range(bot._at, mini(bot._at + 12, way.size())):
		if way[i].distance_to(here) < way[nearest].distance_to(here):
			nearest = i
	var far := 1.6 if here.y - w.land.y_at(here.x, here.z) > 1.0 else AHEAD
	while nearest < way.size() - 1 and _flat(way[nearest] - here).length() < far and way[nearest].y - here.y < 3.0:
		nearest += 1
	bot._at = nearest


## At the helm the eyes are further ahead still: a boat needs room to turn.
func _look_over_the_bow(bot: Node, here: Vector3) -> void:
	var way: PackedVector3Array = bot._path
	while bot._at < way.size() - 1 and _flat(way[bot._at] - here).length() < 14.0:
		bot._at += 1


## Where the known way ends among rocks, far from the goal: straight at it for a while, hopping, as anyone would.
func _by_eye(bot: Node, p: Player) -> bool:
	var way: PackedVector3Array = bot._path
	var to: Vector3 = bot.goal_at
	_lost -= 1.0 / 60.0
	if _lost <= 0.0 and to.is_finite() and way.size() and _flat(way[way.size() - 1] - p.global_position).length() < 2.0 and _flat(to - p.global_position).length() > 12.0:
		_lost = 3.0
	if _lost <= 0.0:
		return false
	bot._walk_towards(p, to, 1.0 / 60.0)
	bot.press("jump", 0.25, 0.6)
	return true


static func _flat(v: Vector3) -> Vector3:
	return Vector3(v.x, 0, v.z)
