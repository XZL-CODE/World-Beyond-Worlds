class_name Warden
extends Node3D
## The great creature of a world. creatures/<name>.gd extends this and only makes and moves the body; paths and riding are here.
## Faces -z. The origin is the middle of the body.

signal woke
signal mounted

var world: World
var seat: Node3D                     ## where the rider sits; the body moves it
var speed := 0.0                     ## metres per second along its path
var bank := 0.0                      ## leaning into turns, radians
var effort := 0.0                    ## 0 gliding .. 1 working hard: wing beats, tail strokes


## The creature of that name, Warden.of("crane"); a paper bird that can do as much while it does not exist yet.
static func of(creature: String) -> Warden:
	var path := "res://creatures/%s.gd" % creature
	if ResourceLoader.exists(path):
		var script: GDScript = load(path)
		if script and script.can_instantiate():
			var w: Warden = script.new()
			if w.has_method("come") and w.has_method("carry"):
				return w
			w.free()
	push_warning("no creature " + creature)
	return load("res://creatures/stand_in.gd").new()


func _init() -> void:
	seat = Node3D.new()
	seat.name = "Seat"
	add_child(seat)


## Whether the traveller is on this creature, or climbing on: not in some boat.
func carries(p: Player) -> bool:
	return p.mode == Player.Mode.RIDE and p.seat and is_ancestor_of(p.seat)


## The next frame in which the world moves: it does not while a page is open. Every movement here awaits this.
func frame() -> void:
	await get_tree().process_frame
	while is_inside_tree() and get_tree().paused:
		await get_tree().process_frame


## Moves along a curve, facing the way it goes, leaning into the turns. Await it.
func follow(curve: Curve3D, seconds: float, ease_in := true, ease_out := true) -> void:
	var long := curve.get_baked_length()
	var t := 0.0
	var last := curve.sample_baked(0.0, true)
	var aim := (curve.sample_baked(minf(1.0, long), true) - last).normalized()
	while t < 1.0 and is_inside_tree():
		await frame()
		var dt := get_process_delta_time()
		t = minf(1.0, t + dt / seconds)
		var k := t
		if ease_in and ease_out:
			k = smoothstep(0.0, 1.0, t)
		elif ease_in:
			k = t * t * (2.0 - t)
		elif ease_out:
			k = 1.0 - (1.0 - t) * (1.0 - t)
		var p := curve.sample_baked(k * long, true)
		var ahead := curve.sample_baked(minf(k * long + 2.0, long), true) - p
		if ahead.length() < 0.5:
			ahead = aim
		var turn := Vector2(aim.x, aim.z).angle_to(Vector2(ahead.x, ahead.z))
		aim = aim.slerp(ahead.normalized(), minf(1.0, dt * 2.5)).normalized()
		bank = lerpf(bank, clampf(turn * 1.6, -0.6, 0.6), minf(1.0, dt * 1.8))
		speed = lerpf(speed, p.distance_to(last) / maxf(dt, 0.001), minf(1.0, dt * 4.0))
		effort = lerpf(effort, clampf(0.35 + aim.y * 1.1, 0.05, 1.0), minf(1.0, dt * 1.5))
		last = p
		global_position = p
		var up := Vector3.UP if absf(aim.y) < 0.98 else global_basis.y
		global_basis = Basis.looking_at(aim, up).rotated(aim, bank)
		_move(dt)


## Called every frame: flap, sway, breathe. Override it.
func _move(_delta: float) -> void:
	pass


## A curve through these points, smooth.
static func path(points: Array[Vector3], tension := 0.33) -> Curve3D:
	var c := Curve3D.new()
	c.bake_interval = 1.0
	for i in points.size():
		var a := points[maxi(i - 1, 0)]
		var b := points[mini(i + 1, points.size() - 1)]
		var d := (b - a) * tension * 0.5
		c.add_point(points[i], -d, d)
	return c
