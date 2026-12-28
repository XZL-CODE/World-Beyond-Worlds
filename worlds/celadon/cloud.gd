extends Node3D
## The way up the Cloud Terrace: cushions of pine that hang in the air, some that throw, and mist that rises. It goes once round the
## pinnacle, with a shoulder of rock to rest on after each part. Every cushion sinks a little under the feet and sings one note higher.
## Whoever falls opens the umbrella: from the west shoulder on there is mist at the foot of the wall, west and north, that brings them back up.
## Whoever falls twice finds broader cushions, and whoever falls four times finds that mist, too.

signal shoulder(number: int)         ## a shoulder of the pinnacle has been reached: 1 west, 2 east
signal top
signal helped(how: String)          ## "spread": the cushions are broader; "mist": the way to the west shoulder is open

enum {STAND, THROW, MIST, ROCK}

const WIDE := 1.45                    ## how much larger a cushion is here than the model
const ROUND := 1.36 * WIDE            ## and the radius that carries
const SPREAD := 1.35                  ## how much broader they become for those who keep falling
## x, y, z, what it is, and how high a THROW throws or a MIST carries.
const STEPS: Array = [
	[74.0, 11.1, -46.0, STAND], [66.0, 13.8, -48.5, STAND], [58.0, 16.3, -51.0, STAND], [50.5, 18.6, -52.0, STAND], [43.0, 20.9, -53.0, STAND],
	[34.5, 22.6, -55.0, MIST, 50.0],
	[20.0, 58.0, -69.0, STAND], [13.4, 59.2, -74.2, THROW, 11.5], [5.6, 65.6, -81.6, STAND], [-0.4, 67.3, -88.4, THROW, 12.0],
	[-7.4, 74.6, -97.2, THROW, 13.5], [-12.0, 84.0, -106.0, STAND], [-10.0, 86.6, -113.8, STAND],
	[-5.0, INF, -124.0, ROCK],
	[-1.5, 88.6, -142.5, STAND], [5.5, 91.0, -149.5, STAND], [14.5, 93.2, -154.5, STAND], [24.0, 95.4, -159.5, STAND], [34.0, 97.6, -163.5, STAND],
	[44.0, 99.8, -166.0, STAND], [54.0, 102.2, -165.0, STAND], [62.0, 104.6, -162.0, STAND],
	[69.5, INF, -150.0, ROCK],
	[75.0, INF, -141.0, MIST, 62.0],
	[44.0, INF, -112.0, ROCK],
]
const WEST := 13                      ## the shoulders and the summit in STEPS
const EAST := 22
const SUMMIT := 24
const BACK: Array[Vector2] = [Vector2(-24, -92), Vector2(-3, -158), Vector2(25, -178)]      ## where that mist rises: wherever one lands, one of them is near

var at: Array[Vector3] = []
var reached := -1                     ## the last step somebody stood on
var pads: Array[Node3D] = []          ## the picture of each step, null where it is rock
var returning: Array[Updraft] = []
var falls := 0

var _dip := PackedFloat32Array()      ## how deep each cushion is pressed
var _pull := PackedFloat32Array()
var _bodies: Array[AnimatableBody3D] = []
var _throws: Array[Bounce] = []
var _round := ROUND
var _gleam: MeshInstance3D            ## lies on the step that comes next
var _stood := -1
var _slow := 0.0


func setup(w: World) -> void:
	for i in STEPS.size():
		var s: Array = STEPS[i]
		var p := Vector3(s[0], s[1] if is_finite(s[1]) else w.land.y_at(s[0], s[2]), s[2])
		at.append(p)
		pads.append(null)
		_bodies.append(null)
		_dip.append(0.0)
		_pull.append(0.0)
		if s[3] == ROCK:
			continue
		if s[3] == MIST:
			var u := Updraft.new(5.0, s[4], 13.0)
			u.position = p
			add_child(u)
			if not is_finite(s[1]):
				continue
		_pad(i, p)
		if s[3] == THROW:
			var b := Bounce.new(ROUND, s[4])
			b.squash = pads[i]
			b.position = p
			b.threw.connect(_on_threw.bind(i))
			add_child(b)
			_throws.append(b)
	for b in BACK:
		var foot := w.at(b.x, b.y)
		var u := Updraft.new(4.2, 102.0 - foot.y, 13.0)
		u.on = Game.has("story", "celadon.cloud.1") or Game.has("story", "celadon.cloud.mist")
		u.position = foot
		add_child(u)
		returning.append(u)
	_gleam = Fx.gleam(Color(1.0, 0.80, 0.48, 0.8), 3.6, 0.5, true)
	_gleam.visible = false
	add_child(_gleam)
	w.way.climb(PackedVector3Array(at))


func _pad(i: int, p: Vector3) -> void:
	var look := Prop.make("cloud_pad", false) if PropData.exists("cloud_pad") else Prop.stand_in("cloud_pad")
	look.scale = Vector3.ONE * WIDE
	look.rotation.y = i * 2.1
	look.position = p
	add_child(look)
	pads[i] = look
	var b := AnimatableBody3D.new()
	b.sync_to_physics = false
	b.collision_layer = 2
	b.collision_mask = 0
	var c := CollisionShape3D.new()
	var k := CylinderShape3D.new()
	k.radius = ROUND
	k.height = 0.5
	c.shape = k
	c.position.y = -0.27
	b.add_child(c)
	b.position = p
	add_child(b)
	_bodies[i] = b


## The step to go for now: the one after the last that was reached. Rising mist counts as reached once one floats in it.
func next() -> int:
	return clampi(reached + 1, 0, STEPS.size() - 1)


## Is there a way back up to the west shoulder?
func rises() -> bool:
	return returning[0].on


## The foot of the nearest mist that leads there.
func foot(p: Vector3) -> Vector3:
	var best := returning[0].global_position
	for u in returning:
		if p.distance_squared_to(u.global_position) < p.distance_squared_to(best):
			best = u.global_position
	return best


func _rise() -> void:
	for u in returning:
		u.on = true


func _on_threw(i: int) -> void:
	_stand(i)
	Fx.burst("leaves", at[i], {amount = 0.4, color = Color(0.32, 0.42, 0.24)})


func _physics_process(delta: float) -> void:
	var p := World.current.player if World.current else null
	if p == null:
		return
	var feet := p.global_position
	var here := Vector2(feet.x - at[EAST].x, feet.z - at[EAST].z).length() < 160.0
	visible = here or get_viewport().get_camera_3d() != null and get_viewport().get_camera_3d().global_position.distance_to(at[SUMMIT]) < 420.0
	if not here:
		reached = -1
		_gleam.visible = false
		return
	var on := -1
	for i in STEPS.size():
		var flat := Vector2(feet.x - at[i].x, feet.z - at[i].z).length()
		var kind: int = STEPS[i][3]
		if kind == ROCK:
			if flat < 12.0 and absf(feet.y - at[i].y) < 6.0 and p.is_on_floor():
				on = i
		elif kind == MIST and flat < 5.0 and feet.y > at[i].y + 1.5 and feet.y < at[i].y + STEPS[i][4] and p.mode in [Player.Mode.GLIDE, Player.Mode.FLY]:
			on = i
		elif pads[i] and flat < _round + 0.3 and absf(feet.y - at[i].y) < 0.5 and p.is_on_floor():
			on = i
	if on >= 0:
		_stand(on)
	elif p.is_on_floor() and reached >= 0 and feet.y < at[reached].y - 4.5:
		# down again: only what lies above the west shoulder has to be done anew
		reached = WEST if feet.y > at[WEST].y - 4.5 else -1
		_fallen()
	if p.is_on_floor() or on < 0:
		_stood = on
	_sink(delta, on)
	_show_next(delta)


func _fallen() -> void:
	falls += 1
	if falls == 2:
		_spread()
		helped.emit("spread")
	elif falls == 4 and not rises():
		_rise()
		helped.emit("mist")


## All cushions grow broader, those that throw as well.
func _spread() -> void:
	_round = ROUND * SPREAD
	var full := Vector3(WIDE * SPREAD, WIDE, WIDE * SPREAD)
	for i in STEPS.size():
		if pads[i] == null:
			continue
		var k: CylinderShape3D = _bodies[i].get_child(0).shape
		k.radius = _round
		create_tween().tween_property(pads[i], "scale", full, 2.0).set_trans(Tween.TRANS_SINE)
	for b in _throws:
		b.radius = _round
		b._size = full


func _stand(i: int) -> void:
	var far := i > reached
	reached = i
	if _stood == i:
		return
	_stood = i
	if pads[i] and STEPS[i][3] == STAND:
		_pull[i] = -1.6
		Fx.burst("mist", at[i] - Vector3.UP * 0.8, {amount = 0.35, size = 1.2})
		Sound.play("step_grass", at[i])
	Sound.note("n_chime", i % 11, at[i], -4.0)
	if not far:
		return
	if i == WEST or i == EAST:
		shoulder.emit(1 if i == WEST else 2)
		_rise()
		Fx.ring(at[i], 9.0, Color(0.86, 0.93, 0.88), 1.4)
	elif i == SUMMIT:
		top.emit()


## Every cushion gives under the feet and comes back; those between the shoulders also ride slowly on the air.
func _sink(delta: float, on: int) -> void:
	_slow += delta
	for i in STEPS.size():
		if pads[i] == null or STEPS[i][3] == THROW:
			continue
		var want := -0.22 if i == on else 0.0
		_pull[i] += ((want - _dip[i]) * 46.0 - _pull[i] * 6.5) * delta
		_dip[i] += _pull[i] * delta
		var ride := 0.35 * sin(_slow * 0.7 + i * 1.7) if i > WEST and i < EAST else 0.0
		var y := at[i].y + _dip[i] + ride
		pads[i].position.y = y
		_bodies[i].position.y = y


func _show_next(delta: float) -> void:
	var k := next()
	var shown := pads[k] != null and k > 0 and k > reached
	_gleam.visible = shown
	if shown:
		_gleam.position = _gleam.position.lerp(pads[k].position + Vector3.UP * 0.15, 1.0 - exp(-delta * 9.0))
