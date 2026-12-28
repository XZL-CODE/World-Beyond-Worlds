extends "res://worlds/mote/tasks/task.gd"
## Silence has got in here too: clear its places of shades.

var _ids: Array[String] = []


func lay() -> void:
	var n := 2 if world.depth < 4 else 3
	var spots := world.apart(n, 30.0)
	for i in spots.size():
		var id := "still_%d" % i
		_ids.append(id)
		world.hush.add(id, spots[i], 15.0, 2 + mini(world.depth, 4) - i % 2, world.depth / 2)
	world.hush.cleared.connect(_on_cleared)


func goal() -> Dictionary:
	return {text = "mote.goal.shades", at = _next, have = func() -> int: return _have(), most = _ids.size()}


func _have() -> int:
	return _ids.filter(func(id: String) -> bool: return Game.has("hush", id)).size()


func _next() -> Vector3:
	var best := Vector3.INF
	for id in _ids:
		if not Game.has("hush", id):
			var p := world.shade_in(id)
			if p.is_finite() and (not best.is_finite() or p.distance_to(world.player.global_position) < best.distance_to(world.player.global_position)):
				best = p
	return best


func _on_cleared(_id: String) -> void:
	if _have() == _ids.size():
		await get_tree().create_timer(1.6, false).timeout
		finish()
