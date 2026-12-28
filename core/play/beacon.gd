class_name Beacon
extends Node3D
## One of a world's three great fires. Cold until its challenge is met (open()), then E kindles it.

signal kindled(beacon: Beacon)

var id := ""
var world: World
var ready_to_kindle := false
var lit := false
var spot: Spot


func _init(beacon_id := "") -> void:
	id = beacon_id
	name = "Beacon_" + beacon_id


## The challenge is met: embers stir, the prompt appears.
func open() -> void:
	ready_to_kindle = true


## quiet: it was lit before this visit.
func kindle(quiet := false) -> void:
	lit = true
	ready_to_kindle = false
	if not quiet:
		Game.note("beacon", id, global_position)
		kindled.emit(self)
