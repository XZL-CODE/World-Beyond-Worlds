extends RefCounted
## What somebody works out alone in World 1.

var _out := false                     ## under the arch with wings, on the way out from under it


## Returns true while it is busy with a riddle.
func help(bot: Node, w: World, p: Player, goal: String) -> bool:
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
		"isles.goal.arch.wind":
			return _round_the_arch(bot, w, p)
		"isles.goal.arch.boat":
			if not w.boat.manned:
				if p.spot and p.spot.label == "ui.use.board":
					bot.press("use", 0.05, 1.0)
					return true
	return false


## Nobody flies up through the rock: out from under it to the south, and then over it.
func _round_the_arch(bot: Node, w: World, p: Player) -> bool:
	if not Game.can("fly"):
		return false
	var here := p.global_position
	var crown: Vector3 = w.beacons.arch.global_position
	var under := Vector2(here.x - crown.x, here.z - crown.z).length() < 12.0 and here.y < crown.y - 1.5
	if under and here.y > 8.0:
		_out = true
	if here.y > crown.y + 6.0 or p.is_on_floor():
		_out = false
	if _out:
		var clear := here.z > crown.z + 16.0
		bot._fly_to(p, Vector3(crown.x if clear else here.x, crown.y + 12.0 if clear else here.y, crown.z + 40.0))
	return _out
