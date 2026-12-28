class_name Spot
extends Node3D
## A place where pressing E does something. The nearest one in front of the traveller shows its prompt.
##   var s := Spot.new("ui.use.talk", 2.6, _on_talk);  folk.add_child(s)
## on_use may be a coroutine; the spot rests until it returns.

static var all: Array[Spot] = []

var label: String                    ## text key of the prompt
var reach := 2.4
var on_use: Callable
var enabled := true
var rank := 0                        ## higher wins when two are close
var busy := false


func _init(text_key := "ui.use.look", radius := 2.4, used := Callable()) -> void:
	label = text_key
	reach = radius
	on_use = used


func _enter_tree() -> void:
	all.append(self)


func _exit_tree() -> void:
	all.erase(self)


func use() -> void:
	if busy or not on_use.is_valid():
		return
	busy = true
	await on_use.call()
	busy = false


## The spot to offer to someone standing here and facing this way, or null.
static func best(from: Vector3, facing: Vector3) -> Spot:
	var out: Spot = null
	var top := -INF
	for s in all:
		if not s.enabled or s.busy or not s.is_visible_in_tree():
			continue
		var d := s.global_position - from
		if absf(d.y) > 3.0:
			continue
		d.y = 0.0
		var far := d.length()
		if far > s.reach:
			continue
		var ahead := facing.dot(d / maxf(far, 0.01)) if far > 0.7 else 1.0
		if ahead < -0.35:
			continue
		var score := s.rank * 10.0 + ahead - far / s.reach
		if score > top:
			top = score
			out = s
	return out
