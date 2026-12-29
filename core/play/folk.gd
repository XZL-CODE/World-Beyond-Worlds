class_name Folk
extends Node3D
## Someone who lives here. Turns to the traveller, says a line in passing, talks when asked.
##   var zhou := folk("zhou", {robe = 0x3E5A66, hat = "straw"}, at, yaw)
##   zhou.on_talk = func(): await zhou.say("isles.zhou.hello.")
## Lines: "<world>.<id>.idle." one per talk, in turn; "<world>.<id>.seen." once, when somebody has passed by outside (Passer);
##   "<world>.<id>.pass." one at the side when the traveller goes by.
## What they do all day, over and over:
##   zhou.routine = [{at = a, wait = 12.0, does = "sit", yaw = 1.2}, {at = b, wait = 6.0, does = "work"}]

const NEAR := 6.0                    ## metres at which they look up
const HEARD := 5.5                   ## seconds a line in passing is left alone before somebody else speaks

static var _spoken := -INF           ## when the last one was said, in Game.seconds

var id := ""
var world: World
var figure: Figure
var on_talk: Callable                ## coroutine; without one they say "<world>.<id>.idle." lines in turn
var spot: Spot
var wants := false                   ## a small mark above the head: they need something
var does := "stand"                  ## stand sit sleep kneel row work
var gesture := "pick"                ## what work looks like, see Figure.play
var routine: Array = []              ## places to go round, see above
var talking := false

var _mark: MeshInstance3D
var _shown := 0.0
var _body: AnimatableBody3D
var _goal := Vector3.INF
var _pace := 1.6
var _late := 0.0                     ## seconds a walk may still take
var _home_yaw := 0.0
var _face := NAN                     ## the way to turn, or NAN to leave it
var _leg := -1
var _wait := 0.0
var _work := 0.0
var _greeted := false
var _said := 0
var _told := false                   ## of whoever passed by outside
var _up := 1.75                      ## height of the mark


func _init(folk_id := "", look := {}) -> void:
	id = folk_id
	name = "Folk_" + folk_id
	figure = Figure.make(look)
	add_child(figure)
	_up = 1.5 * float(look.get("size", 1.0)) + 0.42


func _ready() -> void:
	_home_yaw = rotation.y
	_body = AnimatableBody3D.new()
	_body.sync_to_physics = false
	_body.collision_layer = 2
	_body.collision_mask = 0
	var c := CollisionShape3D.new()
	var k := CapsuleShape3D.new()
	k.radius = 0.3
	k.height = maxf(_up - 0.45, 0.7)
	c.shape = k
	c.position.y = k.height * 0.5
	_body.add_child(c)
	add_child(_body)
	spot = Spot.new("ui.use.talk", 2.8, talk)
	spot.rank = 1
	add_child(spot)
	_mark = Quads.show(Quads.cloud(1), "mark", AABB(Vector3(-2, -2, -2), Vector3(4, 4, 4)), 4)
	_mark.position.y = _up
	add_child(_mark)
	_show_mark()


## Says every line whose key starts with prefix, in order.
func say(prefix: String) -> void:
	await Ui.talk(self, Text.keys(prefix))


## The favour is done: Light, a bow, the mark goes.
func thank() -> void:
	wants = false
	figure.play("bow")
	Game.note("folk", id, global_position + Vector3.UP * 1.4)


## Walks there over the land, slowly and in a line. Await it.
func walk_to(at: Vector3, speed := 1.6) -> void:
	_goal = at
	_pace = speed
	_late = global_position.distance_to(at) / maxf(speed, 0.2) * 1.8 + 3.0
	while _goal == at:
		await get_tree().physics_frame


## A whole conversation: both turn, the camera comes close, on_talk or an idle line, then everything as it was.
func talk() -> void:
	var p := world.player
	if talking or p == null:
		return
	talking = true
	_greeted = true
	p.hold(true)
	p.velocity = Vector3.ZERO
	p.cam.shot(p.cam.global_transform, _over_shoulder(p), 1.1, 42.0)
	await get_tree().create_timer(0.35, false).timeout
	if on_talk.is_valid():
		await on_talk.call()
	else:
		await chat()
	talking = false
	if is_instance_valid(p):
		p.figure.gaze = Vector3.INF
		p.cam.release(1.2)
		p.hold(false)


## Small talk: "<world>.<id>.idle.1" and so on, one line a time, in turn. Whoever has nothing to say nods.
## Whom they have seen pass by outside comes first, but nobody tells of it before it has happened.
func chat() -> void:
	var lines := Text.keys("%s.%s.idle." % [world.id, id])
	var news := Text.keys("%s.%s.seen." % [world.id, id])
	if not news.is_empty() and not _told and Game.has("story", "passed"):
		_told = true
		await Ui.talk(self, news)
	elif lines.is_empty():
		figure.play("nod")
		await get_tree().create_timer(0.8, false).timeout
	else:
		_said += 1
		await Ui.talk(self, [lines[(_said - 1) % lines.size()]] as Array[String])


func _over_shoulder(p: Player) -> Transform3D:
	var a := p.global_position
	var b := global_position
	var way := b - a
	way.y = 0.0
	way = way.normalized() if way.length() > 0.05 else p.facing()
	var side := way.cross(Vector3.UP)
	var head := b + Vector3.UP * (_up - 0.62)
	var to := a.lerp(b, 0.72) + Vector3.UP * (_up - 0.72)
	var best := Transform3D()
	var least := INF
	for back: float in [1.55, 1.0, 0.5]:   # nearer where a wall stands behind, over the other shoulder where one stands beside
		for s: float in [1.0, -1.0]:
			var eye := a - way * back + side * s * 0.95 + Vector3.UP * 1.62
			eye.y = maxf(eye.y, world.land.y_at(eye.x, eye.z) + 0.6)
			var v := Transform3D(Basis(), eye).looking_at(to)
			var bad := (1.55 - back) * 0.3 + (0.05 if s < 0.0 else 0.0) + (0.0 if _open(eye, head, p) else 3.0)
			for x: float in [-0.7, -0.45, -0.2, 0.2, 0.45, 0.7]:
				bad += 0.0 if _open(eye, v * Vector3(x * 2.4, 0.0, -2.4), p) else 0.25
			if bad < least:
				least = bad
				best = v
		if least < 0.2:
			break
	return best


func _open(a: Vector3, b: Vector3, p: Player) -> bool:
	var ask := PhysicsRayQueryParameters3D.create(a, b, 3, [_body.get_rid(), p.get_rid()])
	ask.hit_from_inside = true
	return get_world_3d().direct_space_state.intersect_ray(ask).is_empty()


func _process(delta: float) -> void:
	var to := 1.0 if wants and not talking else 0.0
	if _shown != to:
		_shown = move_toward(_shown, to, delta * 2.5)
		_show_mark()


func _show_mark() -> void:
	_mark.visible = _shown > 0.0
	_mark.set_instance_shader_parameter("i_show", _shown)


func _physics_process(delta: float) -> void:
	var p := world.player
	var off := p.global_position - global_position if p else Vector3.INF
	var far := off.length() if p else INF
	_go_round(delta, far)
	var step := _walk(delta, far) if _goal.is_finite() else 0.0
	figure.speed = lerpf(figure.speed, step, minf(1.0, delta * 8.0))
	var busy := does if does != "stand" and does != "work" and step == 0.0 else "walk"
	figure.state = "sit" if busy == "sleep" and talking else busy
	if far > 90.0:
		return
	_attend(p, off, far, step)
	if not is_nan(_face):
		rotation.y = lerp_angle(rotation.y, _face, minf(1.0, delta * 3.6))
	if talking:
		var back := atan2(off.x, off.z)
		p.rotation.y = lerp_angle(p.rotation.y, back, minf(1.0, delta * 5.0))
		p.figure.gaze = figure.point("head")
	elif does == "work" and step == 0.0 and far > NEAR * 0.6:
		_work -= delta
		if _work < 0.0:
			_work = randf_range(2.2, 4.5)
			figure.play(gesture)


## Looks up at the traveller, turns the body too when they come close, and waves once.
func _attend(p: Player, off: Vector3, far: float, step: float) -> void:
	_face = NAN
	if does == "sleep" and not talking:
		figure.gaze = Vector3.INF
		return
	if far < NEAR or talking:
		figure.gaze = p.figure.point("head")
		var ahead := absf(wrapf(atan2(-off.x, -off.z) - rotation.y, -PI, PI))
		var turns := does == "stand" or does == "work"
		if step == 0.0 and turns and (talking or far < NEAR * 0.55 or ahead > 1.1):
			_face = atan2(-off.x, -off.z)
		if not _greeted and not talking and step == 0.0 and far < NEAR * 0.8 and absf(Game.seconds - _spoken) > HEARD:
			_greeted = true
			figure.play("wave")
			var lines := Text.keys("%s.%s.pass." % [world.id, id])
			if not lines.is_empty():
				_spoken = Game.seconds
				Ui.toast(lines.pick_random())
	else:
		figure.gaze = Vector3.INF
		if step == 0.0 and far > NEAR * 1.4:
			_face = _home_yaw
	if _goal.is_finite() and not talking:
		var way := _goal - global_position
		_face = atan2(-way.x, -way.z)


func _go_round(delta: float, far: float) -> void:
	if routine.is_empty() or talking or _goal.is_finite():
		return
	_wait -= delta
	if _wait > 0.0 or (far < NEAR and _leg >= 0):
		return
	_leg = (_leg + 1) % routine.size()
	does = "stand"
	await walk_to(routine[_leg].at, routine[_leg].get("speed", 1.3))
	var leg: Dictionary = routine[_leg]
	does = leg.get("does", "stand")
	_home_yaw = leg.get("yaw", rotation.y)
	_wait = leg.get("wait", 5.0)


## One step of a walk. Returns how fast it went.
func _walk(delta: float, far: float) -> float:
	var way := _goal - global_position
	way.y = 0.0
	var left := way.length()
	_late -= delta
	if left < 0.12 or _late < 0.0:
		_goal = Vector3.INF
		return 0.0
	if talking or (far < 1.3 and world.player and way.dot(world.player.global_position - global_position) > 0.0):
		_late += delta
		return 0.0
	var dir := way / left
	var space := get_world_3d().direct_space_state
	if far < 90.0:
		dir = _round_things(space, dir, minf(left, 1.1))
	var step := minf(_pace, left / maxf(delta, 0.001))
	var at := global_position + dir * step * delta
	at.y = world.land.y_at(at.x, at.z)
	if far < 90.0:
		var ask := PhysicsRayQueryParameters3D.create(Vector3(at.x, global_position.y + 0.9, at.z), Vector3(at.x, global_position.y - 1.4, at.z), 3, [_body.get_rid()])
		var hit := space.intersect_ray(ask)
		if hit:
			at.y = maxf(at.y, hit.position.y)
	at.y = lerpf(global_position.y, at.y, minf(1.0, delta * 12.0))
	global_position = at
	return step


## Bends the way a little when something stands in it.
func _round_things(space: PhysicsDirectSpaceState3D, dir: Vector3, ahead: float) -> Vector3:
	for turn: float in [0.0, 0.7, -0.7, 1.4, -1.4]:
		var d := dir.rotated(Vector3.UP, turn)
		var from := global_position + Vector3.UP * 0.7
		var ask := PhysicsRayQueryParameters3D.create(from, from + d * ahead, 2, [_body.get_rid()])
		if space.intersect_ray(ask).is_empty():
			return d
	return dir
