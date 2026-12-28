class_name Pickup
extends Node3D
## A thing somebody wants. E takes it into Game.bag; it stays taken (Game.has("item", id)).

signal picked(id: String)

var id := ""
var item := ""                       ## what it counts as in the bag; its name is text "<world>.item.<item>"
var prop := ""


func _init(pickup_id := "", what := "", model := "") -> void:
	id = pickup_id
	item = what
	prop = model
