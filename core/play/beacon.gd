class_name Beacon
extends Node3D
## One of a world's three great fires. Cold until its challenge is met (open()), then E kindles it.

signal kindled(beacon: Beacon)

const WARM := Color(1.0, 0.58, 0.22)
const STAYS := 0.5                    ## how strong the pillar of light is for ever after
const SMOKE := Color(0.10, 0.10, 0.12)

var id := ""
var world: World
var ready_to_kindle := false
var lit := false
var spot: Spot
var flame: Flame
var prop: Prop

var _smoke: MeshInstance3D
var _pillar: MeshInstance3D
var _star: MeshInstance3D             ## the fire as a point of light, for those far away
var _embers: GPUParticles3D


func _init(beacon_id := "") -> void:
	id = beacon_id
	name = "Beacon_" + beacon_id


func _ready() -> void:
	var hearth := Vector3(0, 1.52, 0)
	if PropData.exists("beacon"):
		prop = Prop.make("beacon")
		add_child(prop)
		prop.set_lit(1.0 if lit else 0.0)
		hearth = prop.data.marks.get("flame", Transform3D(Basis(), hearth)).origin
	flame = Flame.new(3.6)
	flame.position = hearth
	add_child(flame)
	spot = Spot.new("ui.use.kindle", 3.4, _use)
	spot.enabled = ready_to_kindle and not lit
	add_child(spot)
	_pillar = Fx.column(Color(1.0, 0.70, 0.36), 2.0, 200.0)
	_pillar.position = hearth + Vector3.UP * 0.8
	_pillar.set_instance_shader_parameter("i_on", 0.0)
	_pillar.visible = false
	add_child(_pillar)
	_star = Fx.gleam(Color(WARM, 0.8), 6.0, 0.0)
	_star.position = hearth + Vector3.UP * 1.2
	_star.visible = false
	add_child(_star)
	if lit:
		_burn(true)
	else:
		_smoke = Fx.column(SMOKE, 1.0, 140.0, 4.0, 1.0)
		_smoke.position = hearth
		add_child(_smoke)
		if ready_to_kindle:
			_stir()


## The challenge is met: embers stir, the prompt appears.
func open() -> void:
	if lit or ready_to_kindle:
		return
	ready_to_kindle = true
	if spot:
		_stir()
		Sound.play("beacon_open", flame.global_position)
		Fx.burst("dust", flame.global_position, {color = Color(0.12, 0.11, 0.11, 0.6), size = 1.6})
		Fx.burst("sparks", flame.global_position, {size = 1.4, speed = 1.3})
		Fx.ring(global_position, 7.0, WARM, 1.6)


## quiet: it was lit before this visit.
func kindle(quiet := false) -> void:
	_burn(quiet)
	if not quiet:
		_tell()


func _stir() -> void:
	spot.enabled = true
	flame.set_amount(0.13, 1.5)
	Fx.fade(_smoke, 0.0, 3.0)
	_embers = Fx.sparks_over(2.2)
	_embers.position = flame.position
	_embers.lifetime = 5.0
	_embers.visibility_range_end = 0.0
	add_child(_embers)
	_embers.emitting = true


func _burn(quiet: bool) -> void:
	lit = true
	ready_to_kindle = false
	if spot == null:
		return
	spot.enabled = false
	_star.visible = true
	if prop:
		prop.set_lit(1.0)
	if _smoke:
		_smoke.queue_free()
		_smoke = null
	if _embers:
		_embers.emitting = false
	if quiet:
		flame.set_amount(1.0, 0.0)
		_pillar.visible = true
		_pillar.set_instance_shader_parameter("i_on", STAYS)
		return
	flame.set_amount(1.0, 2.4)
	Sound.play("beacon_kindle", flame.global_position)
	Fx.burst("sparks", flame.global_position, {size = 2.2, speed = 2.4, radius = 0.5})
	Fx.ring(global_position, 34.0, WARM, 3.0)
	_rise()


## The fire leaps, then the ring of colour goes out over the land. The pillar shoots up, then settles to the light it keeps for ever.
func _rise() -> void:
	get_tree().create_timer(0.6, false).timeout.connect(world.wave.bind(global_position))
	await Fx.fade(_pillar, 1.6, 1.4).finished
	Fx.fade(_pillar, STAYS, 7.0)


func _tell() -> void:
	Game.note("beacon", id, global_position)
	Game.store()
	kindled.emit(self)


## About five seconds that belong to the fire. The last beacon tells the world only when they are over, because its warden wakes then.
func _use() -> void:
	var who := world.player
	var last := Game.count("beacon") >= 2
	who.hold(true)
	Ui.quiet(true)
	var way := who.global_position - global_position
	way.y = 0.0
	way = way.normalized() if way.length() > 0.1 else global_basis.z
	who.rotation.y = atan2(way.x, way.z)
	who.figure.play("kindle")
	var fire := flame.global_position
	var seen := _views(way, who)
	who.cam.shot(who.cam.global_transform, seen[0], 1.1, 48.0)
	await _wait(0.55)
	var spark := Fx.gleam(WARM, 0.7, 0.0)
	add_child(spark)
	var from := who.figure.point("lantern")
	var t := create_tween()
	t.tween_method(func(k: float) -> void:
		spark.global_position = from.lerp(fire, k) + Vector3.UP * sin(PI * k) * 0.9, 0.0, 1.0, 0.65).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	await t.finished
	spark.queue_free()
	_burn(false)
	if not last:
		_tell()
	who.cam.shake(0.25, 0.7)
	who.cam.shot(seen[0], seen[1], 4.0, 54.0)
	await _wait(4.3)
	who.cam.release(1.4)
	Ui.quiet(false)
	who.hold(false)
	if last:
		_tell()


## Where the camera stands, first near and then farther off: behind whoever kindles, but where no wall or pillar stands before the lens.
func _views(way: Vector3, who: Player) -> Array[Transform3D]:
	var fire := flame.global_position
	var best: Array[Transform3D] = []
	var least := INF
	for turn: float in [0.0, 0.4, -0.4, 0.8, -0.8, 1.2, -1.2, 1.7, -1.7, 2.3, -2.3]:
		for k in 4:
			var back := way.rotated(Vector3.UP, turn)
			var side := back.cross(Vector3.UP) * (1.0 if k % 2 == 0 else -1.0)
			var up := 1.6 if k > 1 else 0.0                    # over a low wall
			var a := world.view(global_position + back * 6.5 + side * 2.6 + Vector3.UP * (2.2 + up), fire)
			var bad := absf(turn) * 0.6 + 0.1 * k + _hidden(a, fire, who)
			if bad >= least:
				continue
			var b := world.view(global_position + back * 19.0 + side * 7.0 + Vector3.UP * (4.5 + up), fire + Vector3.UP * 4.5)
			var out := b.origin - a.origin
			var free := _sight(a.origin, b.origin, who)
			if free < 1.0:
				b = world.view(a.origin + out * maxf(free - 1.5 / out.length(), 0.0), fire + Vector3.UP * lerpf(1.0, 4.5, free))
			bad += 0.5 * _hidden(b, fire, who) + 2.0 * (1.0 - free)
			if bad < least:
				least = bad
				best = [a, b]
		if least < 0.7:
			break
	return best


## How much of a picture is lost to what stands in the way: 0 for a free view.
func _hidden(eye: Transform3D, fire: Vector3, who: Player) -> float:
	var bad := 0.0
	for to: Vector3 in [fire + Vector3.UP * 0.6, who.global_position + Vector3.UP * 1.3, who.global_position + Vector3.UP * 0.6]:
		if (1.0 - _sight(eye.origin, to, who)) * eye.origin.distance_to(to) > 1.7:
			bad += 2.0
	var deep := eye.origin.distance_to(fire) * 0.7
	for x: float in [-0.7, -0.42, -0.14, 0.14, 0.42, 0.7]:
		for y: float in [-0.26, 0.0, 0.26]:
			bad += 0.4 * (1.0 - _sight(eye.origin, eye * (Vector3(x, y, -1.0) * deep), who))
	return bad


## How far one sees from a to b before something solid: 0 to 1.
func _sight(a: Vector3, b: Vector3, who: Player) -> float:
	var hit := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(a, b, 3, [who.get_rid()]))
	return a.distance_to(hit.position) / a.distance_to(b) if hit else 1.0


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds, false).timeout
