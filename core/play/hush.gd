class_name Hush
extends Node3D
## The places that have gone silent. Keeps the map g_hush (1 = no colour) and the shades that drift there.

signal cleared(id: String)

const CELL := 6.0                    ## metres of land under one point of the map
const EDGE := 20.0                   ## metres over which the map goes from 0 to 1
const RETURN := 3.2                  ## seconds the colour takes to come back
const BEAT := 0.12                   ## seconds between two breaths of the map
const FLECKS := 260

class Quiet extends RefCounted:
	## One silent place.
	var id := ""
	var at := Vector2.ZERO
	var radius := 20.0
	var shades: Array[Shade] = []
	var from := Vector2.ZERO         ## where the colour starts to come back
	var front := 0.0                 ## how far it has come
	var reach := 0.0                 ## how far it has to go
	var t := -1.0                    ## seconds since it was cleared, -1 while silent

var world: World
var places: Dictionary = {}          ## id -> Quiet, only those that are still silent

var _size := 256                     ## points of the map from side to side; fewer in a small land
var _bytes := PackedByteArray()
var _image: Image
var _map: ImageTexture
var _noise := FastNoiseLite.new()
var _flecks: MeshInstance3D
var _wait := 0.0
var _loop := 0.0


func _init() -> void:
	name = "Hush"
	_noise.seed = 7
	_noise.frequency = 0.021
	_noise.fractal_octaves = 3


func _ready() -> void:
	_size = clampi(roundi(world.land.span / CELL), 32, 256)
	_bytes.resize(_size * _size)
	_image = Image.create_from_data(_size, _size, false, Image.FORMAT_L8, _bytes)
	_map = ImageTexture.create_from_image(_image)
	RenderingServer.global_shader_parameter_set("g_hush", _map)
	_flecks = Quads.show(Quads.cloud(FLECKS), "hush_flecks", AABB(Vector3(-2000, -500, -2000), Vector3(4000, 1500, 4000)), 3)
	_flecks.visible = false
	add_child(_flecks)


func _exit_tree() -> void:
	Sound.loop("hush", 0.0)


## A silent place with so many shades in it. Already cleared ones (Game.has("hush", id)) do not come back.
func add(id: String, at_place: Vector3, radius: float, shades := 3, strength := 0) -> void:
	if Game.has("hush", id) or places.has(id):
		return
	var q := Quiet.new()
	q.id = id
	q.at = Vector2(at_place.x, at_place.z)
	q.radius = radius
	places[id] = q
	for i in shades:
		var s := Shade.new()
		s.world = world
		s.home = _home(q, i, shades)
		s.roam = clampf(radius * 0.45, 4.0, 11.0)
		s.strength = strength
		s.position = s.home
		s.gone.connect(_on_gone)
		q.shades.append(s)
		add_child(s)
	_write(q)
	_send()


## Its colour comes back in a ring from here.
func clear(id: String, from := Vector3.INF) -> void:
	var q: Quiet = places.get(id)
	if q == null or q.t >= 0.0:
		return
	q.t = 0.0
	q.from = Vector2(from.x, from.z) if from.is_finite() else q.at
	q.reach = q.from.distance_to(q.at) + q.radius * 1.45 + EDGE
	var middle := Vector3(q.from.x, world.land.y_at(q.from.x, q.from.y), q.from.y)
	for s in q.shades.duplicate():
		s.leave()
	world.wave(middle, RETURN, q.reach)
	Sound.play("hush_clear", middle)
	Game.note("hush", id, from if from.is_finite() else middle, 40)
	cleared.emit(id)


## How silent it is here, 0..1.
func at(p: Vector3) -> float:
	return smoothstep(0.35, 0.62, _depth(Vector2(p.x, p.z)))


## How many shades are left in a place.
func left(id: String) -> int:
	return places[id].shades.size() if places.has(id) else 0


func _on_gone(s: Shade) -> void:
	for q: Quiet in places.values():
		if s in q.shades:
			q.shades.erase(s)
			if q.shades.is_empty() and q.t < 0.0:
				clear(q.id, s.global_position)


func _process(delta: float) -> void:
	_wait -= delta
	var here := world.player.global_position if world.player else Vector3.INF
	var returning := false
	for q: Quiet in places.values():
		if q.t < 0.0:
			continue
		returning = true
		q.t += delta
		var k := minf(q.t / RETURN, 1.0)
		q.front = q.reach * k * k
		if k >= 1.0:
			places.erase(q.id)
			_write(q)
	if returning or _wait <= 0.0:
		_wait = BEAT
		var near := false
		var changed := returning
		for q: Quiet in places.values():
			var d := q.at.distance_to(Vector2(here.x, here.z)) - q.radius if here.is_finite() else INF
			near = near or d < 40.0
			if d < 160.0 or q.t >= 0.0:
				_write(q)
				changed = true
		if changed:
			_send()
		_flecks.visible = near
	var amount := at(here) if here.is_finite() else 0.0
	_loop = move_toward(_loop, amount, delta * 0.8)
	Sound.loop("hush", _loop)


## The map's value at a place: 0.485 on the edge of a silence, rising inwards.
func _depth(p: Vector2) -> float:
	var out := 0.0
	for q: Quiet in places.values():
		var inside := q.radius - p.distance_to(q.at)
		if inside < -q.radius * 0.5 - EDGE:
			continue
		inside += _noise.get_noise_2d(p.x, p.y) * q.radius * 0.5
		inside += _noise.get_noise_3d(p.x * 2.0, p.y * 2.0, Sky3D.clock * 11.0) * 3.2 + sin(Sky3D.clock * 0.7) * 0.5
		if q.t >= 0.0:
			inside = minf(inside, p.distance_to(q.from) - q.front)
		out = maxf(out, 0.485 + inside / EDGE)
	return minf(out, 1.0)


func _write(q: Quiet) -> void:
	var span := world.land.span
	var r := q.radius * 1.5 + EDGE
	var a := (((q.at - Vector2(r, r)) / span + Vector2(0.5, 0.5)) * _size).floor()
	var b := (((q.at + Vector2(r, r)) / span + Vector2(0.5, 0.5)) * _size).ceil()
	for j in range(maxi(int(a.y), 0), mini(int(b.y), _size)):
		for i in range(maxi(int(a.x), 0), mini(int(b.x), _size)):
			var p := (Vector2(i + 0.5, j + 0.5) / _size - Vector2(0.5, 0.5)) * span
			_bytes[j * _size + i] = int(clampf(_depth(p), 0.0, 1.0) * 255.0)


func _send() -> void:
	_image.set_data(_size, _size, false, Image.FORMAT_L8, _bytes)
	_map.update(_image)


## Where a shade belongs: spread over the place, on ground it can stand on and on the level of its middle, where one can get at it.
func _home(q: Quiet, i: int, n: int) -> Vector3:
	var best := Vector3(q.at.x, world.land.y_at(q.at.x, q.at.y), q.at.y)
	for k in 12:
		var a := (i + k * 0.31) / maxf(n, 1.0) * TAU + q.radius
		var p := q.at + Vector2.from_angle(a) * q.radius * (0.55 - 0.03 * k)
		var g := world.land.ground(p.x, p.y)
		if g.y > 0.4 and absf(g.y - best.y) < 3.5 and world.land.normal_at(p.x, p.y).y > 0.82:
			return g
	return best

