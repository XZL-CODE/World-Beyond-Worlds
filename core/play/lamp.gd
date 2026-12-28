class_name Lamp
extends Node3D
## A stone lantern. The first E kindles it: Light, full flame, a place to wake up, the game is saved. Later E rests there.
## CONTRACT: the class names, fields and functions below are used by worlds. Everything behind them is free.

signal kindled(lamp: Lamp)

var id := ""
var world: World
var lit := false
var spot: Spot


func _init(lamp_id := "") -> void:
	id = lamp_id
	name = "Lamp_" + lamp_id


## Lights it. quiet: it was lit before this visit, no fuss and no reward.
func kindle(quiet := false) -> void:
	lit = true
	if not quiet:
		Game.note("lamp", id, global_position)
		Game.lamp = id
		Game.heal(99)
		Game.store()
		kindled.emit(self)


## Where someone who rests or wakes here stands: a little in front of it, facing away.
func seat() -> Transform3D:
	return global_transform.translated_local(Vector3(0, 0, 1.5))
