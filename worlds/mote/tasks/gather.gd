extends "res://worlds/mote/tasks/task.gd"
## Gather a trail of lights before the candle burns down. When it goes out it burns again and the lights come back.

const Candle := preload("res://worlds/mote/tasks/candle.gd")

var candle: Candle
var secs := 60.0                      ## how long it burns

var _at: Array[Vector3] = []
var _lights: Array[Node3D] = []
var _taken: Array[bool] = []
var _have := 0
var _t := 0.0
var _dark := 0.0


func lay() -> void:
	candle = Candle.new()
	candle.position = world.place("open")
	add_child(candle)
	_at = world.trail(clampi(6 + world.depth, 7, 10))
	var long := 0.0
	var from := world.place("arrival")
	for p in _at:
		long += from.distance_to(p)
		from = p
		_lights.append(glow(p + Vector3.UP * 1.05))
		_taken.append(false)
	secs = long * 1.45 / 5.4 + 14.0


func goal() -> Dictionary:
	return {text = "mote.goal.gather", at = _next, have = func() -> int: return _have, most = _at.size()}


## The nearest light that is left.
func _next() -> Vector3:
	var best := _at[0]
	var near := INF
	for i in _at.size():
		var d := _at[i].distance_to(world.player.global_position)
		if not _taken[i] and d < near:
			near = d
			best = _at[i]
	return best


func _physics_process(delta: float) -> void:
	if over or world.player == null:
		return
	if _dark > 0.0:
		_dark -= delta
		if _dark <= 0.0:
			_again()
		return
	for i in _at.size():
		if not _taken[i] and reached(_at[i], 1.9):
			_take(i)
	if _have > 0 and not over:
		_t += delta
		candle.left = 1.0 - _t / secs
		if _t >= secs:
			_dark = 2.0
			candle.burn(false)
			Sound.play("ui_back", candle.global_position)
			Ui.toast("mote.toast.candle")


func _take(i: int) -> void:
	_taken[i] = true
	_have += 1
	_lights[i].visible = false
	Fx.burst("light", _lights[i].global_position)
	Sound.note("n_glass", _have, _lights[i].global_position)
	if _have == _at.size():
		finish()


## Nothing is lost: the candle burns anew, a little longer.
func _again() -> void:
	_t = 0.0
	_have = 0
	secs *= 1.4
	candle.left = 1.0
	candle.burn(true)
	for i in _at.size():
		_taken[i] = false
		_lights[i].visible = true
