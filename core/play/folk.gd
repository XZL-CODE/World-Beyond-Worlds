class_name Folk
extends Node3D
## Someone who lives here. Turns to the traveller, says a line in passing, talks when asked.
##   var zhou := folk("zhou", {robe = 0x3E5A66, hat = "straw"}, at, yaw)
##   zhou.on_talk = func(): await zhou.say("isles.zhou.hello.")

var id := ""
var world: World
var figure: Figure
var on_talk: Callable                ## coroutine; without one they say "<world>.<id>.idle." lines in turn
var spot: Spot
var wants := false                   ## a small mark above the head: they need something


func _init(folk_id := "", look := {}) -> void:
	id = folk_id
	name = "Folk_" + folk_id
	figure = Figure.make(look)
	add_child(figure)


## Says every line whose key starts with prefix, in order.
func say(prefix: String) -> void:
	await Ui.talk(self, Text.keys(prefix))


## The favour is done: Light, a bow, the mark goes.
func thank() -> void:
	wants = false
	Game.note("folk", id, global_position)


func walk_to(_at: Vector3, _speed := 1.6) -> void:
	pass
