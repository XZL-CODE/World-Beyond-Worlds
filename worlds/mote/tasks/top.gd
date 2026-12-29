extends "res://worlds/mote/tasks/task.gd"
## Reach a light that hangs high above the land: by stones in the air, by leaps from drum to drum, or in rising air.

const Drum := preload("res://worlds/mote/tasks/drum.gd")

var kind := "stones"
var top := Vector3.ZERO
var drums: Array[Bounce] = []
var steps := PackedVector3Array()

var _light: Node3D
var _on := 0                          ## the highest stone of the stair one has stood on
var _fell := false
var _up: Node3D                       ## the light that takes one back to it after a fall


func lay() -> void:
	var foot := world.place("open")
	var kinds: Array[String] = ["stones", "drums"]
	if Game.can("glide"):
		kinds.append("air")
	kind = world.asked("top", kinds[world.rng.randi() % kinds.size()])
	match kind:
		"stones": _stones(foot)
		"drums": _drums(foot)
		"air": _air(foot)
	_light = glow(top + Vector3.UP * 1.1, WARM, 1.1, 9.0)


## A stair of single stones that winds up round nothing.
func _stones(foot: Vector3) -> void:
	var n := 13 + mini(world.depth, 5)
	var turn := world.rng.randf() * TAU
	var way := 1.0 if world.rng.randf() < 0.5 else -1.0
	for i in n:
		var k := i / (n - 1.0)
		var r := lerpf(5.7, 3.7, smoothstep(0.82, 1.0, k))
		var a := turn + way * i * 0.49
		var p := foot + Vector3(cos(a) * r, 0.55 + i * 0.92, sin(a) * r)
		stone(p, 2.6, a)
		steps.append(p)
	top = foot + Vector3.UP * (0.55 + n * 0.92)
	stone(top, 4.4)
	var first := foot + (steps[0] - foot) * 1.45
	steps.insert(0, world.land.ground(first.x, first.z))
	steps.append(top)
	world.way.climb(steps)


## Three drums, each on a higher stone.
func _drums(foot: Vector3) -> void:
	var turn := world.rng.randf() * TAU
	var at := foot
	for i in 3:
		var d := Drum.new(1.35, 8.0)
		d.position = at + Vector3.UP * (Drum.TALL + 0.02)
		add_child(d)
		drums.append(d)
		steps.append(d.position)
		at += Vector3(cos(turn + i * 1.9) * 5.0, 5.0 if i else 5.2, sin(turn + i * 1.9) * 5.0)
		stone(at, 5.4, turn + i)
	top = at


## A stone out of reach, and air that rises beside it.
func _air(foot: Vector3) -> void:
	top = foot + Vector3.UP * (17.0 + 1.5 * minf(world.depth, 5))
	stone(top, 10.0)
	var side := world.toward(foot, world.place("arrival"))
	var at := foot + Basis(Vector3.UP, side) * Vector3(0, 0, -9.2)
	at.y = world.land.y_at(at.x, at.z)
	world.updraft(at, 3.6, top.y - at.y + 7.0, 9.5)


func goal() -> Dictionary:
	return {text = "mote.goal.top." + kind, at = top + Vector3.UP * 1.0, to = top}


## Whoever falls off the stair need not climb it again: where they land a light leads back up, to the stone after the highest one they
## stood on. So every fall brings one a stone farther, and nobody climbs for ever.
func _mind_falls() -> void:
	var p := world.player
	if p == null or p.held:
		return
	var here := p.global_position
	_fell = _fell or here.y > steps[2].y + 0.7
	if not p.is_on_floor():
		return
	for i in range(_on + 1, steps.size()):
		if absf(here.y - steps[i].y) < 0.5 and Vector2(here.x - steps[i].x, here.z - steps[i].z).length() < 1.6:
			_on = i
	if _fell and _on > 2 and here.y < steps[1].y + 1.0 and world.near(world.place("open"), 16.0):
		_fell = false
		if _up:
			_up.queue_free()
		_up = glow(here, WARM, 0.8, 4.0)
		_up.add_child(Spot.new("mote.use.up", 2.6, _back_up))


func _back_up() -> void:
	var p := world.player
	_up.queue_free()
	_up = null
	p.hold(true)
	await Main.it.cover(0.4)
	if is_instance_valid(p) and not Main.it.travelling:
		_on = mini(_on + 1, steps.size() - 2)
		var to := steps[_on]
		p.warp(to + Vector3.UP * 0.1, World.toward(to, steps[mini(_on + 1, steps.size() - 1)]))
		p.hold(false)
	await Main.it.uncover(0.6)


func _physics_process(_delta: float) -> void:
	if kind == "stones" and not over:
		_mind_falls()
	if not over and reached(top, 4.8 if kind == "air" else 2.4, 1.6) and world.player.is_on_floor():
		_light.visible = false
		Fx.burst("light", _light.global_position, {size = 1.6})
		if _up:
			_up.queue_free()
			_up = null
		finish()
