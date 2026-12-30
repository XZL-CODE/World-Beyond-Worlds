class_name Trace
extends Node3D
## Remembers how the traveller walked in the first minutes, and lets somebody walk it again an age later.
##   Trace.record(player)                      writes into Game.trace while the game goes on
##   var t := Trace.new(look);  add_child(t);  await t.play()

const PACE := 0.2                     ## seconds between two entries
const WIDE := 7                       ## numbers per entry: x y z yaw speed state lantern
const STATES: Array[String] = ["walk", "air", "glide", "swim", "dash", "fly", "ride", "sit", "sleep", "kneel", "row"]

signal took_lantern

var figure: Figure
var rows: Array = []
var time := 0.0
var going := false

var _had := false


static func record(p: Player, seconds := 80.0) -> void:
	if not Game.trace.is_empty():
		return
	var out: Array = Game.trace
	var n := int(seconds / PACE)
	while n > 0 and is_instance_valid(p) and p.is_inside_tree():
		n -= 1
		var at := p.global_position
		out.append_array([snappedf(at.x, 0.01), snappedf(at.y, 0.01), snappedf(at.z, 0.01), snappedf(p.rotation.y, 0.01), snappedf(p.figure.speed, 0.1),
			maxi(0, STATES.find(p.figure.state)), 1 if p.lantern > 0.0 else 0])
		await p.get_tree().create_timer(PACE, false).timeout


func _init(look := {}, from: Array = Game.trace) -> void:
	name = "Trace"
	rows = from
	figure = Figure.make(look)
	add_child(figure)


func long() -> float:
	return maxf(0.0, (rows.size() / WIDE - 1) * PACE)


## Where it stands at the beginning.
func ready_to_go() -> void:
	time = 0.0
	_stand(0.0, 0.0)


func play() -> void:
	going = true
	while going and time < long() and is_inside_tree():
		await get_tree().process_frame
		if not get_tree().paused:
			time += get_process_delta_time()
			_stand(time, get_process_delta_time())
	going = false


## From where the trace ends it goes on along these points, so many metres a second.
func go_on(points: PackedVector3Array, pace: float) -> void:
	if points.size() < 2:
		return
	var line := Curve3D.new()
	for p in points:
		line.add_point(p)
	var long_way := line.get_baked_length()
	rows = rows.duplicate()               # not into the memory of the journey
	for i in range(1, int(long_way / (pace * PACE)) + 1):
		var gone := i * pace * PACE
		var p := line.sample_baked(gone)
		var on := line.sample_baked(minf(gone + 1.6, long_way)) - p
		rows.append_array([p.x, p.y, p.z, atan2(-on.x, -on.z) if on.length() > 0.1 else float(rows[-4]), pace, 0, 1])


## Where it will be so many seconds from now.
func where(seconds: float) -> Vector3:
	var a := clampi(int((time + seconds) / PACE), 0, rows.size() / WIDE - 1) * WIDE
	return Vector3(rows[a], rows[a + 1], rows[a + 2])


func _stand(t: float, delta: float) -> void:
	var n := rows.size() / WIDE
	if n == 0:
		return
	var k := clampf(t / PACE, 0.0, n - 1.001) if n > 1 else 0.0
	var a := int(k) * WIDE
	var b := mini(int(k) + 1, n - 1) * WIDE
	var f := k - int(k)
	var p := Vector3(rows[a], rows[a + 1], rows[a + 2]).lerp(Vector3(rows[b], rows[b + 1], rows[b + 2]), f)
	if delta > 0.0:
		figure.climb = (p.y - global_position.y) / delta
	global_position = p
	rotation.y = lerp_angle(rows[a + 3], rows[b + 3], f)
	figure.speed = lerpf(rows[a + 4], rows[b + 4], f)
	figure.state = STATES[int(rows[a + 5])]
	figure.grounded = not figure.state in ["air", "glide", "fly"]
	var has := int(rows[a + 6]) > 0
	if has != _had or delta == 0.0:
		_had = has
		figure.show_thing("has_lantern", 1.0 if has else 0.0)
		if has and delta > 0.0:
			took_lantern.emit()
