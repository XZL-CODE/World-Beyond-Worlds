extends Node3D
## The water mill and its four sluices. Each wheel lifts a gate, and the water goes down one terrace further; the last lets it into the
## flume, and the great wheel turns. A sluice with nothing behind it only gurgles.

signal opened(number: int)           ## this many sluices are open, and the water has arrived
signal dry                           ## somebody tried one that has no water yet

const LIFT := 0.72                    ## metres a gate goes up
const FLUMES := 6
const MILL_TURN := 0.62               ## radians a second
const GEARED := 0.5 / 0.17            ## the wheel's pegs against the pinion's staves

var open := 0
var blocked := -1                     ## the sluice somebody lies on
var house: Prop
var wheel: Node3D
var stands: Array[Prop] = []
var spots: Array[Spot] = []

var _gates: Array[Node3D] = []
var _hands: Array[Node3D] = []
var _shut: Array[float] = []
var _stream: MeshInstance3D
var _pace := 0.0
var _splash := 0.0
var _gear: Node3D                    ## the wheel on the axle, indoors, and the stone it drives
var _stone: Node3D
var _hum := 0.0
var _milled := 0.0                   ## seconds of grain left in the funnel
var _world: World


func setup(w: World, already: int) -> void:
	_world = w
	open = already
	house = w.put("mill", w.place("mill"), w.land.places.mill.yaw)
	wheel = _part("mill_wheel", house.at("axle"))
	_fence()
	_works()
	for i in 4:
		var at: Dictionary = w.land.places["sluice_%d" % (i + 1)]
		var s := w.put("sluice", at.p, at.yaw)
		stands.append(s)
		_gates.append(_part("sluice_gate", s.at("gate")))
		_shut.append(_gates[i].position.y)
		_hands.append(_part("sluice_wheel", s.at("wheel")))
		if i < open:
			_gates[i].position.y += LIFT
		var spot := Spot.new("ui.use.turn", 2.4, _turn.bind(i))
		spot.position = s.at("stand").origin
		spot.enabled = i >= open
		add_child(spot)
		spots.append(spot)
	_flume()
	w.fill_terraces(open)
	if open >= 4:
		_pace = MILL_TURN
		_stream.set_instance_shader_parameter("i_run", 1.0)


## Nobody gets between the wheel and the wall.
func _fence() -> void:
	var b := StaticBody3D.new()
	b.collision_layer = 2
	b.collision_mask = 0
	var c := CollisionShape3D.new()
	var k := BoxShape3D.new()
	k.size = Vector3(2.9, 3.4, 6.2)
	c.shape = k
	b.add_child(c)
	b.transform = house.transform * Transform3D(Basis(), Vector3(-2.85, 1.4, 0.0))
	add_child(b)


## Indoors: the axle's wheel turns the stone, and grain poured into the funnel comes out below as flour.
func _works() -> void:
	var room: Room = _world.rooms.get("mill")
	if room == null:
		return
	_gear = _inside(room, "mill_gear", "gear")
	_stone = _inside(room, "mill_stone", "stone")
	room.does("play_gears_1", _pour.bind(room))
	(room.spots.play_gears_1 as Spot).label = "home.mill.pour"


func _inside(room: Room, prop: String, mark: String) -> Node3D:
	var p := Prop.make(prop, false)
	p.transform = room.inner.data.marks[mark]
	p.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	for m in p.meshes:
		m.set_instance_shader_parameter("i_still", 1.0)
	room.inner.add_child(p)
	return p


func _pour(room: Room) -> void:
	var s: Spot = room.spots.play_gears_1
	room._face(_world.player, _stone.global_position)
	_world.player.figure.play("pick")
	Sound.play("step_sand", s.global_position, 2.0)
	if _pace <= 0.0:
		Ui.toast("home.mill.still")
		return
	_milled = 9.0
	_hum = 0.0


## What one hears and sees of it while one is in there.
func _grind(delta: float) -> void:
	_gear.rotate_object_local(Vector3.RIGHT, -_pace * delta)
	_stone.rotate_object_local(Vector3.UP, -_pace * GEARED * delta)
	var room: Room = _world.rooms.mill
	if Room.within != room:
		return
	_hum -= delta
	_milled -= delta
	if _hum > 0.0:
		return
	_hum = 1.5 if _milled > 0.0 else 3.2
	Sound.play("stone_turn", _stone.global_position, -9.0 if _milled > 0.0 else -17.0)
	if _milled > 0.0:
		Fx.burst("mist", room.inner.at("dust").origin, {amount = 0.12, size = 0.12, speed = 0.3})
		Fx.burst("mist", room.inner.at("chute").origin, {amount = 0.2, size = 0.16, speed = 0.3, dir = Vector3.DOWN})


func _part(prop: String, at: Transform3D) -> Node3D:
	var p := Prop.make(prop, false) if PropData.exists(prop) else Prop.stand_in(prop)
	p.transform = at
	p.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF      # turned in _process and by tweens
	add_child(p)
	return p


## A wooden channel from the lowest terrace to the top of the great wheel, and the water in it.
func _flume() -> void:
	var end := house.at("flume")
	var back := end.basis.z.normalized()
	var points := PackedVector3Array()
	for i in FLUMES:
		var from := end.origin + back * 6.0 * (i + 1.0) + Vector3.UP * 0.36 * (i + 1.0)
		_world.put("flume", from, house.rotation.y)
		points.append(from)
	points.reverse()
	points.append(end.origin)
	points.append(end.origin - back * 1.5 - Vector3.UP * 0.05)
	_stream = MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(0.62, points[0].distance_to(points[-1]))
	plane.subdivide_depth = 8
	_stream.mesh = plane
	_stream.material_override = Quads.mat("celadon_story_race", 1)
	_stream.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_stream)
	_stream.look_at_from_position((points[0] + points[-1]) * 0.5 + Vector3.UP * 0.26, points[-1] + Vector3.UP * 0.26)
	_stream.set_instance_shader_parameter("i_run", 0.0)
	_stream.set_instance_shader_parameter("i_long", plane.size.y)


## The place at a sluice where one stands to turn its wheel.
func stand(i: int) -> Vector3:
	return stands[i].at("stand").origin


func _turn(i: int) -> void:
	var who := _world.player
	if i == blocked:
		dry.emit()
		return
	who.figure.play("pick")
	Sound.play("lever", stand(i))
	var t := create_tween()
	if i != open:
		# a turn and back again
		t.tween_property(_hands[i], "rotation:z", _hands[i].rotation.z + 0.5, 0.35).set_trans(Tween.TRANS_SINE)
		t.tween_property(_hands[i], "rotation:z", _hands[i].rotation.z, 0.5).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
		Fx.burst("splash", stands[i].at("water").origin, {amount = 0.2, size = 0.5})
		dry.emit()
		return
	open += 1
	spots[i].enabled = false
	t.tween_property(_hands[i], "rotation:z", _hands[i].rotation.z + TAU * 1.25, 1.5).set_trans(Tween.TRANS_SINE)
	t.parallel().tween_property(_gates[i], "position:y", _shut[i] + LIFT, 1.5).set_trans(Tween.TRANS_SINE)
	Sound.play("stone_turn", stand(i))
	Sound.play("sluice", stands[i].global_position, 2.0)
	who.hold(true)
	Ui.quiet(true)
	await get_tree().create_timer(0.8, false).timeout
	Fx.burst("splash", stands[i].at("water").origin, {size = 1.6})
	Fx.burst("mist", stands[i].at("water").origin, {amount = 0.5})
	await _watch(i)
	await who.cam.release(1.3)
	Ui.quiet(false)
	who.hold(false)
	opened.emit(open)


## The picture of the water arriving: from above the sluice down the hill, or along the flume to the wheel.
func _watch(i: int) -> void:
	var cam := _world.player.cam
	var from := stands[i].global_position
	var run := create_tween()
	run.tween_method(_world.fill_terraces, float(i), i + 1.0, 3.4).set_trans(Tween.TRANS_SINE)
	if i < 3:
		var next := _world.place("terrace_%d" % (i + 2))
		var down := (next - from) * Vector3(1, 0, 1)
		down = down.normalized()
		var side := down.cross(Vector3.UP)
		var a := _world.view(from - down * 9.0 + side * 5.0 + Vector3.UP * 8.0, next + down * 10.0)
		var b := _world.view(from + down * 2.0 + side * 9.0 + Vector3.UP * 12.0, next + down * 16.0 - Vector3.UP * 3.0)
		cam.shot(a, a, 0.0, 56.0)
		await cam.shot(a, b, 4.2, 56.0)
		return
	var axle := house.at("axle").origin
	var ahead := -house.global_basis.z.normalized()
	var out := -house.global_basis.x.normalized()
	var far := _world.view(axle + out * 15.0 - ahead * 26.0 + Vector3.UP * 7.0, axle - ahead * 9.0)
	var near := _world.view(axle + out * 12.0 + ahead * 9.0 + Vector3.UP * 1.6, axle + Vector3.UP * 0.2)
	cam.shot(far, far, 0.0, 52.0)
	_run()
	await cam.shot(far, near, 5.6, 48.0)
	await get_tree().create_timer(0.6, false).timeout


## Water comes along the flume, and then the wheel takes the weight.
func _run() -> void:
	var t := create_tween()
	t.tween_method(func(k: float) -> void: _stream.set_instance_shader_parameter("i_run", k), 0.0, 1.0, 2.4)
	t.tween_callback(func() -> void:
		Fx.burst("splash", house.at("splash").origin, {size = 2.4})
		Sound.play("gears", house.at("axle").origin))
	t.tween_property(self, "_pace", MILL_TURN, 4.0).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)


func _exit_tree() -> void:
	Sound.loop("river", 0.0, self)


func _process(delta: float) -> void:
	if _pace <= 0.0:
		return
	wheel.rotate_object_local(Vector3.RIGHT, -_pace * delta)
	if _gear:
		_grind(delta)
	var eye := get_viewport().get_camera_3d()
	if eye == null:
		return
	var foot := house.at("splash").origin
	var far := eye.global_position.distance_to(foot)
	_splash -= delta
	if far < 60.0 and _splash < 0.0:
		_splash = 0.45
		Fx.burst("splash", foot, {amount = 0.4 * _pace / MILL_TURN, size = 1.1})
