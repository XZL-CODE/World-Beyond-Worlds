extends Node
## A single cloud that comes to meet whoever is about to land beside it, with all that lies on it.

const Climb := preload("res://worlds/inkcloud/climb.gd")

var cloud: Node3D
var load_: Array[Node3D] = []         ## what goes with it

var _at := Vector3.ZERO
var _off := Vector3.ZERO


func _init(what: Node3D) -> void:
	cloud = what
	_at = cloud.position


func carry(what: Node3D) -> void:
	load_.append(what)


func _physics_process(delta: float) -> void:
	var p := World.current.player if World.current else null
	if p == null or p.global_position.distance_squared_to(_at) > 2500.0:
		return
	var to := Climb.to_meet(_at, p)
	var step := _off.move_toward(to, delta * (Climb.HURRIES if to != Vector3.ZERO else Climb.STROLLS)) - _off
	if step == Vector3.ZERO:
		return
	_off += step
	cloud.position += step
	for i in range(load_.size() - 1, -1, -1):
		if is_instance_valid(load_[i]):
			load_[i].position += step
		else:
			load_.remove_at(i)
	if p.is_on_floor() and Climb.on(cloud.position, p.global_position):
		p.global_position += step
