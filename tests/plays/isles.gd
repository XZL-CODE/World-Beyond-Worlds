extends RefCounted
## What somebody works out alone in World 1.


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
		"isles.goal.arch.boat":
			if not w.boat.manned:
				if p.spot and p.spot.label == "ui.use.board":
					bot.press("use", 0.05, 1.0)
					return true
	return false
