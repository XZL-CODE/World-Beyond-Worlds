class_name Way
extends RefCounted
## Finds a way over a land on foot: along its paths where it can, round cliffs, through water only when it must.
## Used by the guide wisp and by the bots that test the game.
##   world.way.find(from, to)        points about two metres apart; empty while the map is still being made
## A goal high above the ground is reached by a stair (climb) or by rising air (lift), if the world has told of one near it.

const DEEP := -1.0                    ## ground below this has to be swum over
const STEEP := 1.02                   ## metres up a metre along that nobody can walk
const HIGH := 5.0                     ## metres above the ground from which a goal needs a stair or rising air

var ready := false
var cell := 2.0                       ## metres across a square of the map
var reach := 620.0                    ## metres from the middle to its rim

var _land: LandData
var _sea := true
var _grid := AStarGrid2D.new()
var _water := AStarGrid2D.new()       ## the same land for a boat
var _n := 0
var _deck: Dictionary = {}            ## cells with something to walk on above the land -> its height
var _open: Array = []                 ## bridges: [from, to, half width]
var _shut: Dictionary = {}            ## cells where a house or the like stands in the way
var _rocks: Dictionary = {}           ## and where a rock does; a boat sees to that by itself
var _climbs: Array[PackedVector3Array] = []
var _lifts: Array = []                ## [foot, height]


func _init(land: LandData, sea := true) -> void:
	_land = land
	_sea = sea
	if land.span < 1000.0:
		cell = 1.0
		reach = land.span * 0.5 - 4.0


## Something one can walk along above the land or the water: a bridge, a jetty.
func bridge(from: Vector3, to: Vector3, half := 1.0) -> void:
	_open.append([from, to, half])


## A stair or a ladder of ledges from the ground up to something high, lowest point first.
func climb(points: PackedVector3Array) -> void:
	_climbs.append(points)


## Rising air: with the umbrella open one comes this high above its foot.
func lift(foot: Vector3, height: float) -> void:
	_lifts.append([foot, height])


## Marks where houses, rocks and walls stand. Call it on the main thread, once their bodies are in the physics world.
## rocks: see Scatter.big. breathe: awaited after each of them, so the picture never stops for it.
func probe(space: PhysicsDirectSpaceState3D, props: Array[Prop], rocks: Array[Array], breathe: Callable) -> void:
	var ball := SphereShape3D.new()
	ball.radius = 0.6
	var ask := PhysicsShapeQueryParameters3D.new()
	ask.shape = ball
	ask.collision_mask = 2
	for p in props:
		_look_round(space, ask, (p.global_transform * p.data.bounds).grow(1.0), true, _shut)
		await breathe.call()
	for r in rocks:
		_look_round(space, ask, (r[0] as AABB).grow(0.4), r[1], _rocks)
		await breathe.call()


func _look_round(space: PhysicsDirectSpaceState3D, ask: PhysicsShapeQueryParameters3D, box: AABB, hollow: bool, into: Dictionary) -> void:
	var a := Vector2i(floori((box.position.x + reach) / cell) - 1, floori((box.position.z + reach) / cell) - 1)
	var b := Vector2i(floori((box.end.x + reach) / cell) + 1, floori((box.end.z + reach) / cell) + 1)
	var free := {}                        # cells with room to stand -> the point tried
	var edge: Array[Vector2i] = []
	for j in range(a.y, b.y + 1):
		for i in range(a.x, b.x + 1):
			var x := (i + 0.5) * cell - reach
			var z := (j + 0.5) * cell - reach
			var at := Vector3(x, maxf(_land.y_at(x, z), 0.0 if _sea else -INF) + 1.1, z)
			var rim := i == a.x or j == a.y or i == b.x or j == b.y
			ask.transform.origin = at
			if rim or at.y < box.position.y or at.y > box.end.y or space.intersect_shape(ask, 1).is_empty():
				free[Vector2i(i, j)] = at
				if rim:
					edge.append(Vector2i(i, j))
			else:
				into[Vector2i(i, j)] = true
	if not hollow:
		return
	# houses and some rocks are hollow to the physics: what cannot be reached from outside is the inside of one
	var reached := {}
	for c in edge:
		reached[c] = true
	while edge.size():
		var c: Vector2i = edge.pop_back()
		for o: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			var q := c + o
			if free.has(q) and not reached.has(q) and space.intersect_ray(PhysicsRayQueryParameters3D.create(free[c], free[q], 2)).is_empty():
				reached[q] = true
				edge.append(q)
	for c: Vector2i in free:
		if not reached.has(c):
			into[c] = true


## Reads the whole land. Takes a second or two, so do it on a thread.
func survey() -> void:
	var began := Time.get_ticks_msec()
	_n = int(ceilf(reach * 2.0 / cell))
	for g: AStarGrid2D in [_grid, _water] if _sea else [_grid]:
		g.region = Rect2i(0, 0, _n, _n)
		g.cell_size = Vector2.ONE
		g.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
		g.default_compute_heuristic = AStarGrid2D.HEURISTIC_OCTILE
		g.default_estimate_heuristic = AStarGrid2D.HEURISTIC_OCTILE
		g.update()
	var h := PackedFloat32Array()
	h.resize(_n * _n)
	for j in _n:
		for i in _n:
			h[j * _n + i] = _land.y_at((i + 0.5) * cell - reach, (j + 0.5) * cell - reach)
	var m := _land.mask.get_width()
	for j in _n:
		for i in _n:
			var c := Vector2i(i, j)
			var x := (i + 0.5) * cell - reach
			var z := (j + 0.5) * cell - reach
			if i == 0 or j == 0 or i == _n - 1 or j == _n - 1 or x * x + z * z > reach * reach:
				_grid.set_point_solid(c)
				if _sea:
					_water.set_point_solid(c)
				continue
			var k := j * _n + i
			var y := h[k]
			if _sea:
				# a boat keeps off the shallows, further off where it can
				var top := maxf(y, maxf(maxf(h[k + 1], h[k - 1]), maxf(h[k + _n], h[k - _n])))
				if y > -1.1:
					_water.set_point_solid(c)
				else:
					_water.set_point_weight_scale(c, 1.0 + 3.0 * smoothstep(-3.0, -0.4, top))
			var up := maxf(maxf(absf(h[k + 1] - y), absf(h[k - 1] - y)), maxf(absf(h[k + _n] - y), absf(h[k - _n] - y))) / cell
			var worn := _land.mask.get_pixel(int((x / _land.span + 0.5) * m), int((z / _land.span + 0.5) * m)).r
			if _sea and y < DEEP:
				_grid.set_point_weight_scale(c, 4.0)
			elif up > STEEP and worn < 0.3:
				_grid.set_point_solid(c)
			else:
				_grid.set_point_weight_scale(c, (1.0 + 5.0 * up * up) * (0.5 if worn > 0.3 else 1.0))
	for c: Vector2i in _shut:
		if _grid.is_in_boundsv(c):
			_grid.set_point_solid(c)
			for o in (9 if _sea else 0):
				var q := c + Vector2i(o % 3 - 1, o / 3 - 1)
				if _water.is_in_boundsv(q):
					_water.set_point_solid(q)
	for c: Vector2i in _rocks:
		if _grid.is_in_boundsv(c):
			_grid.set_point_solid(c)
	# a path of the land can always be walked, however steep the ground beside it
	for line: PackedVector3Array in _land.lines.values():
		for i in range(1, line.size()):
			for k in 3:
				var c := _cell(line[i - 1].lerp(line[i], k / 3.0))
				_grid.set_point_solid(c, false)
				_grid.set_point_weight_scale(c, 0.5)
	for b: Array in _open:
		_mark_deck(b[0], b[1], b[2])
	ready = true
	if OS.has_environment("WBW_TICK"):
		print("the ways of this land took %d ms" % (Time.get_ticks_msec() - began))


## The way from here to there. Goes as near as it can.
func find(from: Vector3, to: Vector3) -> PackedVector3Array:
	if not ready:
		return PackedVector3Array()
	if to.y - floor_at(to.x, to.z) < HIGH:
		for c in _climbs:
			if from.y > c[0].y + 1.5 and c[c.size() - 1].distance_to(from) < 9.0 or _on(c, from) > 6:
				# up on something: down by its stair
				var down := c.slice(0, _on(c, from) + 1) if _on(c, from) >= 0 else c.duplicate()
				down.reverse()
				return down + walk(c[0], to)
		return walk(from, to)
	var last := PackedVector3Array([to])
	for c in _climbs:
		if c[c.size() - 1].distance_to(to) < 9.0:
			var k := _on(c, from)
			return (c.slice(k) if k >= 0 else walk(from, c[0]) + c) + last
	var l := lift_to(to)
	if l.is_empty():
		return walk(from, to)
	var foot: Vector3 = l[0]
	if from.y > to.y + 1.0 or (from.y > foot.y + 4.0 and Vector2(from.x - foot.x, from.z - foot.z).length() < 9.0):
		return PackedVector3Array([from, to])
	return walk(from, foot) + PackedVector3Array([foot + Vector3.UP * minf(l[1], to.y - foot.y + 6.0)]) + last


## Which point of a stair somebody stands at, or -1.
static func _on(c: PackedVector3Array, p: Vector3) -> int:
	var k := 0
	for i in c.size():
		if c[i].distance_squared_to(p) < c[k].distance_squared_to(p):
			k = i
	return k if absf(c[k].y - p.y) < 0.9 and Vector2(c[k].x - p.x, c[k].z - p.z).length() < 1.5 else -1


## The rising air from which one can glide to this place: [foot, height], or empty.
func lift_to(to: Vector3) -> Array:
	var best := []
	var near := INF
	for l: Array in _lifts:
		var flat := Vector2(to.x - l[0].x, to.z - l[0].z).length()
		if l[0].y + l[1] - to.y > flat * 0.16 and flat < near:
			near = flat
			best = l
	return best


## The way on foot, from ground to ground.
func walk(from: Vector3, to: Vector3) -> PackedVector3Array:
	var out := PackedVector3Array()
	var a := _near(_cell(from))
	var b := _near(_cell(to))
	var cells := _grid.get_id_path(a, b, true)
	if cells.is_empty():
		return out
	var flat := PackedVector2Array()
	flat.append(Vector2(from.x, from.z))
	for i in range(1, cells.size() - 1):
		flat.append(_middle(cells[i]))
	if cells[cells.size() - 1] == b:
		flat.append(Vector2(to.x, to.z))
	else:
		flat.append(_middle(cells[cells.size() - 1]))
	for turn in 2:
		flat = _rounder(flat)
	for p in flat:
		out.append(Vector3(p.x, floor_at(p.x, p.y), p.y))
	return out


## The way over the water, for a boat.
func sail(from: Vector3, to: Vector3) -> PackedVector3Array:
	var out := PackedVector3Array()
	if not ready or not _sea:
		return out
	var cells := _water.get_id_path(_near(_cell(from), _water), _near(_cell(to), _water), true)
	var flat := PackedVector2Array([Vector2(from.x, from.z)])
	for c in cells:
		flat.append(_middle(c))
	for p in _rounder(_rounder(flat)):
		out.append(Vector3(p.x, 0.0, p.y))
	return out


## What one stands on: a bridge, the land, or the water.
func floor_at(x: float, z: float) -> float:
	var y := _land.y_at(x, z)
	var d: float = _deck.get(_cell(Vector3(x, 0, z)), -INF)
	return maxf(maxf(y, d), 0.0 if _sea else -INF)


func _cell(p: Vector3) -> Vector2i:
	return Vector2i(clampi(int((p.x + reach) / cell), 0, _n - 1), clampi(int((p.z + reach) / cell), 0, _n - 1))


func _middle(c: Vector2i) -> Vector2:
	return (Vector2(c) + Vector2(0.5, 0.5)) * cell - Vector2(reach, reach)


## The nearest cell one can stand in.
func _near(c: Vector2i, grid := _grid) -> Vector2i:
	if not grid.is_point_solid(c):
		return c
	for r in range(1, 24):
		var best := Vector2i(-1, -1)
		var far := INF
		for j in range(-r, r + 1):
			for i in range(-r, r + 1):
				if maxi(absi(i), absi(j)) != r:
					continue
				var q := c + Vector2i(i, j)
				if grid.is_in_boundsv(q) and not grid.is_point_solid(q) and i * i + j * j < far:
					far = i * i + j * j
					best = q
		if best.x >= 0:
			return best
	return c


func _mark_deck(a: Vector3, b: Vector3, half: float) -> void:
	var n := int(a.distance_to(b) / (cell * 0.4)) + 1
	for i in n + 1:
		var p := a.lerp(b, float(i) / n)
		for s: float in [-half, 0.0, half]:
			var side := (b - a).cross(Vector3.UP).normalized() * s
			var c := _cell(p + side)
			_grid.set_point_solid(c, false)
			_grid.set_point_weight_scale(c, 0.5)
			_deck[c] = p.y


## Cuts the corners.
static func _rounder(p: PackedVector2Array) -> PackedVector2Array:
	if p.size() < 3:
		return p
	var out := PackedVector2Array([p[0]])
	for i in p.size() - 1:
		out.append(p[i].lerp(p[i + 1], 0.25))
		out.append(p[i].lerp(p[i + 1], 0.75))
	out.append(p[p.size() - 1])
	return out
