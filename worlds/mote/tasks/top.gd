extends "res://worlds/mote/tasks/task.gd"
## Reach a light that hangs high above the land: by stones in the air, by leaps from drum to drum, or in rising air.

const Drum := preload("res://worlds/mote/tasks/drum.gd")

var kind := "stones"
var top := Vector3.ZERO
var drums: Array[Bounce] = []
var steps := PackedVector3Array()

var _light: Node3D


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
		stone(p, 2.3, a)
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
		var d := Drum.new(1.25, 7.0)
		d.position = at + Vector3.UP * (Drum.TALL + 0.02)
		add_child(d)
		drums.append(d)
		steps.append(d.position)
		at += Vector3(cos(turn + i * 1.9) * 5.0, 5.0 if i else 5.2, sin(turn + i * 1.9) * 5.0)
		stone(at, 4.6 if i < 2 else 5.2, turn + i)
	top = at


## A stone out of reach, and air that rises beside it.
func _air(foot: Vector3) -> void:
	top = foot + Vector3.UP * (17.0 + 1.5 * minf(world.depth, 5))
	stone(top, 8.0)
	var side := world.toward(foot, world.place("arrival"))
	var at := foot + Basis(Vector3.UP, side) * Vector3(0, 0, -8.0)
	at.y = world.land.y_at(at.x, at.z)
	world.updraft(at, 3.6, top.y - at.y + 7.0, 9.5)


func goal() -> Dictionary:
	return {text = "mote.goal.top." + kind, at = top + Vector3.UP * 1.0, to = top}


func _physics_process(_delta: float) -> void:
	if not over and reached(top, 3.6 if kind == "air" else 2.4, 1.6) and world.player.is_on_floor():
		_light.visible = false
		Fx.burst("light", _light.global_position, {size = 1.6})
		finish()
