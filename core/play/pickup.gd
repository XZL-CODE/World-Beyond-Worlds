class_name Pickup
extends Node3D
## A thing somebody wants. E takes it into Game.bag; it stays taken (Game.has("item", id)).

signal picked(id: String)

var id := ""
var item := ""                       ## what it counts as in the bag; its name is text "<world>.item.<item>"
var prop := ""
var spot: Spot

var _thing: Node3D
var _gleam: MeshInstance3D


func _init(pickup_id := "", what := "", model := "") -> void:
	id = pickup_id
	item = what
	prop = model


func _ready() -> void:
	if Game.has("item", id):
		queue_free()
		return
	var middle := 0.15
	if prop != "" and PropData.exists(prop):
		var p := Prop.make(prop, false)
		middle = p.data.bounds.get_center().y
		_thing = p
		add_child(p)
	_gleam = Fx.gleam(Color(1.0, 0.80, 0.46, 0.9), 0.75, 0.3)
	_gleam.position.y = middle
	add_child(_gleam)
	spot = Spot.new("ui.use.take", 2.2, _take)
	add_child(spot)


func _take() -> void:
	spot.enabled = false
	var who := World.current.player
	who.figure.play("pick")
	await get_tree().create_timer(0.28, false).timeout
	Sound.play("pickup", global_position)
	Fx.burst("light", _gleam.global_position, {size = 0.8})
	_gleam.hide()
	if _thing:
		_thing.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		var from := _thing.global_position
		var t := create_tween()
		t.tween_method(func(k: float) -> void:
			_thing.global_position = from.lerp(who.figure.point("right"), k) + Vector3.UP * sin(PI * k) * 0.25
			_thing.scale = Vector3.ONE * lerpf(1.0, 0.15, k * k), 0.0, 1.0, 0.35).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
		await t.finished
	Game.take(item)
	Game.note("item", id, global_position, 0)
	Ui.toast("ui.toast.got", {"thing": Text.t(Game.world + ".item." + item)})
	picked.emit(id)
	queue_free()
