class_name Lamp
extends Node3D
## A stone lantern. The first E kindles it: Light, full flame, a place to wake up, the game is saved. Later E rests there.
## CONTRACT: the class names, fields and functions below are used by worlds. Everything behind them is free.

signal kindled(lamp: Lamp)

const WARM := Color(1.0, 0.62, 0.26)
const COLD := Color(0.72, 0.86, 1.0, 0.8)
const REST: Array[String] = ["ui.rest.up", "ui.rest.map", "ui.rest.hour"]

var id := ""
var world: World
var lit := false
var spot: Spot
var flame: Flame
var prop: Prop

var _gleam: MeshInstance3D
var _guest: Player                    ## who kneels or sits here now
var _pose := ""
var _pace := 0.0


func _init(lamp_id := "") -> void:
	id = lamp_id
	name = "Lamp_" + lamp_id
	process_priority = -10            # a pose held here must reach the figure before it moves


func _ready() -> void:
	var hearth := Vector3(0, 0.925, 0)
	if PropData.exists("stone_lamp"):
		prop = Prop.make("stone_lamp")
		add_child(prop)
		prop.set_lit(1.0 if lit else 0.0)
		hearth = prop.data.marks.get("flame", Transform3D(Basis(), hearth)).origin
	flame = Flame.new(0.2)
	flame.position = hearth
	flame.full = 1.5
	flame.light.omni_range = 11.0
	flame.light.distance_fade_begin = 110.0
	add_child(flame)
	spot = Spot.new("ui.use.rest" if lit else "ui.use.kindle", 2.4, _use)
	add_child(spot)
	set_process(false)
	if lit:
		flame.set_amount(1.0, 0.0)
		_be_seen()
	else:
		_gleam = Fx.gleam(COLD, 0.55, 0.16)
		_gleam.position = hearth + Vector3.UP * 0.1
		add_child(_gleam)


## Lights it. quiet: it was lit before this visit, no fuss and no reward.
func kindle(quiet := false) -> void:
	lit = true
	if spot:
		spot.label = "ui.use.rest"
		flame.set_amount(1.0, 0.0 if quiet else 1.6)
		if prop:
			prop.set_lit(1.0)
		if _gleam:
			_gleam.queue_free()
			_gleam = null
			_be_seen()
	if not quiet:
		_open_light()
		Game.note("lamp", id, global_position)
		Game.lamp = id
		Game.heal(99)
		Game.store()
		kindled.emit(self)


## A lit lamp is a small warm star from far away.
func _be_seen() -> void:
	var star := Fx.gleam(Color(WARM, 0.45), 0.7, 0.0)
	star.position = flame.position
	add_child(star)


## Where someone who rests or wakes here stands: a little in front of it and to the side, facing away.
func seat() -> Transform3D:
	return global_transform.orthonormalized().translated_local(Vector3(0.95, 0, -1.25))


## The moment it catches: a ring of warmth over the ground, a thread of light that can be seen from far.
func _open_light() -> void:
	var at := flame.global_position
	Sound.play("lamp_kindle", at)
	Fx.burst("sparks", at, {amount = 0.6, size = 0.8})
	Fx.ring(global_position, 11.0, WARM, 2.2)
	var beam := Fx.column(Color(1.0, 0.76, 0.42), 0.22, 46.0)
	beam.position = flame.position
	beam.set_instance_shader_parameter("i_on", 0.0)
	add_child(beam)
	await Fx.fade(beam, 0.8, 0.7).finished
	await Fx.fade(beam, 0.0, 6.0).finished
	beam.queue_free()


func _use() -> void:
	if lit:
		await _rest()
	else:
		await _give_light()


## Kneel, and let a spark go over from the lantern.
func _give_light() -> void:
	var who := world.player
	who.hold(true)
	await _turn(who, global_position, 0.35)
	_hold_pose(who, "kneel")
	who.figure.play("kindle")
	await _wait(0.7)
	var spark := Fx.gleam(WARM, 0.35, 0.0)
	add_child(spark)
	var from := who.figure.point("lantern")
	var to := flame.global_position
	var t := create_tween()
	t.tween_method(func(k: float) -> void:
		spark.global_position = from.lerp(to, k) + Vector3.UP * sin(PI * k) * 0.35, 0.0, 1.0, 0.65).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	await t.finished
	spark.queue_free()
	kindle()
	await _wait(1.3)
	_hold_pose(null)
	who.hold(false)


## Sit down for a while: healed, saved, and a few things to do.
func _rest() -> void:
	var who := world.player
	who.hold(true)
	var s := seat()
	if absf(who.global_position.y - s.origin.y) < 1.2 and _is_free(who, s.origin):
		await _walk(who, s.origin)
	await _turn(who, who.global_position + (who.global_position - global_position), 0.4)
	_hold_pose(who, "sit")
	Game.lamp = id
	Game.heal(99)
	Game.store()
	await _wait(0.8)
	var keys := REST.duplicate()
	if not Game.finished():
		keys.pop_back()
	var pick := await Ui.choose(keys)
	while pick == 2 and Game.finished():
		await _choose_hour()
		pick = await Ui.choose(keys)
	_hold_pose(null)
	await _wait(0.4)
	who.hold(false)
	if pick == 1:
		Ui.open("map")


## The traveller's own body is set every physics step; while here it holds this pose instead. null lets go.
func _hold_pose(who: Player, pose := "", pace := 0.0) -> void:
	_guest = who
	_pose = pose
	_pace = pace
	set_process(who != null)


func _process(_delta: float) -> void:
	_guest.figure.state = _pose
	_guest.figure.speed = _pace


func _choose_hour() -> void:
	var hours: Array[String] = []
	for h in world.stages():
		if not hours.has(h):
			hours.append(h)
	if hours.has("sunset"):
		hours.append("night")
	var keys: Array[String] = []
	for h in hours:
		keys.append("ui.hour." + h)
	var pick := await Ui.choose(keys)
	if pick >= 0 and pick < hours.size():
		world.sky.sweep(world.hour(hours[pick]), 7.0)
		await _wait(1.0)


func _walk(who: Player, to: Vector3) -> void:
	var from := who.global_position
	to.y = from.y
	var secs := from.distance_to(to) / 1.8
	if secs < 0.08:
		return
	await _turn(who, to, 0.15)
	_hold_pose(who, "walk", 1.8)
	var t := create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	t.tween_method(func(k: float) -> void:
		var p := from.lerp(to, k)
		p.y = _floor(who, p)
		who.global_position = p, 0.0, 1.0, secs)
	await t.finished
	_hold_pose(null)


## Nothing in the way of a few steps there?
func _is_free(who: Player, to: Vector3) -> bool:
	return not who.test_move(who.global_transform.translated(Vector3.UP * 0.35), Vector3(to.x, 0, to.z) - Vector3(who.global_position.x, 0, who.global_position.z))


func _floor(who: Player, p: Vector3) -> float:
	var q := PhysicsRayQueryParameters3D.create(p + Vector3.UP * 0.9, p + Vector3.DOWN * 1.2, 3, [who.get_rid()])
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	return hit.position.y if hit else p.y


func _turn(who: Player, toward: Vector3, seconds: float) -> void:
	var d := toward - who.global_position
	if Vector2(d.x, d.z).length() < 0.05:
		return
	var yaw := who.rotation.y + wrapf(atan2(-d.x, -d.z) - who.rotation.y, -PI, PI)
	var t := create_tween()
	t.tween_property(who, "rotation:y", yaw, seconds).set_trans(Tween.TRANS_SINE)
	await t.finished


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds, false).timeout
