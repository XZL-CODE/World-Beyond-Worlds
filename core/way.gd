class_name Way
extends RefCounted
## Finds a way over a land on foot: along its paths where it can, round cliffs, through water only when it must.
## Used by the guide wisp and by the bots that test the game.
##   world.way.find(from, to)        points about two metres apart; empty while the map is still being made
## A goal high above the ground is reached by a stair (climb) or by rising air (lift), if the world has told of one near it.

const DEEP := -1.0                    ## ground below this has to be swum over
const STEEP := 1.02                   ## metres up a metre along that nobody can walk
const CLIFF := 1.8                    ## and not even where the painted edge of a path lies over it
const BANK := 1.25                    ## and what this steep leads up beside a path is no way onto it
const WALL := 2.0                     ## metres up within one metre that cut a place off from what lies above
const ROOM := 24                      ## squares: anything smaller that is shut in on all sides is the inside of something
const NOWHERE := Vector2i(-1, -1)
const HIGH := 5.0                     ## metres above the ground from which a goal needs a stair or rising air
const ALL_ROUND: Array[Vector2i] = [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1), Vector2i(1, 1), Vector2i(-1, 1), Vector2i(1, -1), Vector2i(-1, -1)]
const OUT := 44                       ## metres round a place shut in on the map within which feet look for a way out of it
const LEDGE := 16                     ## metres round a ledge high up within which its brink is looked for
const SHUT := 2500                    ## squares: nothing larger is called shut in
const SMALL := 10000                  ## squares: anything smaller is searched to its end in no time
const SEEN := 24.0                    ## metres within which one looks whether there is ground all the way straight to the goal

var ready := false
var cell := 2.0                       ## metres across a square of the map
var reach := 620.0                    ## metres from the middle to its rim
var lowest := -INF                    ## nobody goes down below this, as into a sea of clouds

var _land: LandData
var _sea := true
var _grid := AStarGrid2D.new()
var _water := AStarGrid2D.new()       ## the same land for a boat
var _n := 0
var _deck: Dictionary = {}            ## cells with something to walk on above the land -> its height
var _open: Array = []                 ## bridges: [from, to, half width, on a cliff]
var _shut: Dictionary = {}            ## cells where a house or the like stands in the way
var _kept: Dictionary = {}            ## cells of paths and bridges, they can always be walked -> the point of the path in them
var _paths: Array[PackedVector3Array] = []      ## the paths of the land, a point every step
var _passes: Dictionary = {}          ## cell -> which points of them lie in it: Vector2i(path, point)
var _barred: Dictionary = {}          ## those of them on which something stands
var _narrow: Dictionary = {}          ## cells beside a wall through which one has to go all the same
var _part_of := PackedInt32Array()    ## for every square, which piece of land it belongs to; 0 if the piece is small or nobody can stand there
var _space: PhysicsDirectSpaceState3D
var _ask: PhysicsShapeQueryParameters3D
var _ask_path: PhysicsShapeQueryParameters3D
var _climbs: Array[PackedVector3Array] = []
var _lifts: Array = []                ## [foot, height]


func _init(land: LandData, sea := true) -> void:
	_land = land
	_sea = sea
	if land.span < 1000.0:
		cell = 1.0
		reach = land.span * 0.5 - 4.0
	_n = int(ceilf(reach * 2.0 / cell))
	for line: PackedVector3Array in land.lines.values():
		var path := PackedVector3Array()
		for i in range(1, line.size()):
			path.append_array(_steps(line[i - 1], line[i]).slice(0 if i == 1 else 1))
		for i in path.size():
			var y := land.y_at(path[i].x, path[i].z)
			if path[i].y - y < 1.0 or path[i].y - y > 30.0:
				path[i].y = y                   # over a gap in the ground it keeps its height
			_passes.get_or_add(_cell(path[i]), []).append(Vector2i(_paths.size(), i))
		_paths.append(path)


## Something one can walk along above the land or the water: a bridge, a jetty.
## cliff: it hangs on a wall of rock, and nobody comes up to it from what lies below.
func bridge(from: Vector3, to: Vector3, half := 1.0, cliff := false) -> void:
	_open.append([from, to, half, cliff])


## A stair or a ladder of ledges from the ground up to something high, lowest point first.
func climb(points: PackedVector3Array) -> void:
	_climbs.append(points)


## Rising air: with the umbrella open one comes this high above its foot.
func lift(foot: Vector3, height: float) -> void:
	_lifts.append([foot, height])


## Marks where houses and walls stand. Call it on the main thread, once their bodies are in the physics world.
## breathe: awaited after every prop, so the picture never stops for it.
func probe(space: PhysicsDirectSpaceState3D, props: Array[Prop], breathe: Callable) -> void:
	for p in props:
		_shut.merge(_look_round(space, (p.global_transform * p.data.bounds).grow(1.0), true))
		await breathe.call()


## No way leads through a house with a door, not even through one with a window low enough to look like a gap.
func keep_out(r: Room) -> void:
	var box := (r.inner.global_transform * r.inner.data.bounds).grow(cell)
	var a := _cell(box.position)
	var b := _cell(box.end)
	for j in range(a.y, b.y + 1):
		for i in range(a.x, b.x + 1):
			var m := _middle(Vector2i(i, j))
			if r.covers(m.x, m.y):
				_shut[Vector2i(i, j)] = true
			for s: Vector2i in _passes.get(Vector2i(i, j), []):      # nor does a path of the land that happens to run under it
				var on := _paths[s.x][s.y]
				if r.covers(on.x, on.z) and absf(on.y - r.house.global_position.y) < 3.0:
					_barred[s] = true


## The way goes round this rock from now on, see Scatter.big. There are hundreds of them, so they are looked at once the map is made
## and play has begun, a few in every frame. A boat sees to rocks by itself.
func mind(space: PhysicsDirectSpaceState3D, rock: Array) -> void:
	var known := _barred.size()
	var shut := _look_round(space, (rock[0] as AABB).grow(0.4), rock[1])
	for c: Vector2i in shut:
		if _grid.is_in_boundsv(c) and not _kept.has(c):
			_grid.set_point_solid(c)
	if _barred.size() == known:
		return
	# it lies on a path: that goes past it if there is room, or else round it
	for s: Vector2i in _barred.keys().slice(known):
		var c := _cell(_paths[s.x][s.y])
		if not _kept.has(c) or _deck.has(c):
			continue
		_kept.erase(c)
		for o: Vector2i in _passes[c]:
			if not _barred.has(o):
				_keep(c, _paths[o.x][o.y], false)
		if not _kept.has(c) and shut.has(c):
			_grid.set_point_solid(c)


## The cells on which something in this box leaves no room to stand.
func _look_round(space: PhysicsDirectSpaceState3D, box: AABB, hollow: bool) -> Dictionary:
	if _ask == null:
		_space = space
		_ask = PhysicsShapeQueryParameters3D.new()
		_ask.shape = SphereShape3D.new()
		_ask.shape.radius = 0.6
		_ask.collision_mask = 2
		_ask_path = PhysicsShapeQueryParameters3D.new()
		_ask_path.shape = SphereShape3D.new()
		_ask_path.shape.radius = 0.4
		_ask_path.collision_mask = 2
	var shut := {}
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
			_ask.transform.origin = at
			if rim or at.y < box.position.y or at.y > box.end.y or space.intersect_shape(_ask, 1).is_empty():
				free[Vector2i(i, j)] = at
				if rim:
					edge.append(Vector2i(i, j))
			else:
				shut[Vector2i(i, j)] = true
			for s: Vector2i in _passes.get(Vector2i(i, j), []):
				var on := _paths[s.x][s.y] + Vector3.UP
				_ask_path.transform.origin = on
				if space.intersect_shape(_ask_path, 1).size():
					_barred[s] = true
				if s.y > 0 and space.intersect_ray(PhysicsRayQueryParameters3D.create(_paths[s.x][s.y - 1] + Vector3.UP, on, 2)).size():
					_barred[s] = true               # a wall between here and the point before
					_barred[Vector2i(s.x, s.y - 1)] = true
	if not hollow:
		return shut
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
			shut[c] = true
	return shut


## Reads the whole land. Takes a second or two, so do it on a thread.
func survey() -> void:
	var began := Time.get_ticks_msec()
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
			elif y < lowest or up > STEEP and (worn < 0.3 or up > CLIFF):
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
	# a path of the land can always be walked, however steep the ground beside it, unless something stands on it
	for i in _paths.size():
		_lay(_paths[i], false, i)
	for c: Vector2i in _kept:
		_part(c, h)
	for b: Array in _open:
		var side: Vector3 = (b[1] - b[0]).cross(Vector3.UP).normalized() * b[2]
		for s: float in ([-1.0, 1.0, 0.0] if b[2] > 0.0 else [0.0]):
			var steps := _steps(b[0] + side * s, b[1] + side * s)
			if s == 0.0:
				for p in steps:
					_kept.erase(_cell(p))       # one is led over the middle of it
			for c in _lay(steps, true):
				if b[3] or cell > 1.0:
					_part(c, h)                 # nobody steps up onto a high deck from beside it
				if s != 0.0:
					_grid.set_point_weight_scale(c, 1.5)
	if cell > 1.0:
		_fill()
	_count_parts()
	ready = true
	if OS.has_environment("WBW_TICK"):
		print("the ways of this land took %d ms" % (Time.get_ticks_msec() - began))


## The way from here to there. Goes as near as it can.
func find(from: Vector3, to: Vector3) -> PackedVector3Array:
	if not ready:
		return PackedVector3Array()
	var over := _straight(from, to)
	if over.size():
		return over
	if to.y - floor_at(to.x, to.z) < HIGH:
		var steps := _stair(from, to) if _is_high(from) else PackedVector3Array()
		if steps.size():
			return steps
		# from a summit the goal may be up here as well
		var cut := _cut_off(from)
		var feet := PackedVector3Array() if _is_high(from) or cut else walk(from, to)
		if feet.size() and _there(feet[feet.size() - 1], to):
			return feet
		for c in _climbs:
			if from.y > c[0].y + 1.5 and c[c.size() - 1].distance_to(from) < 9.0 or _on(c, from) > 6:
				# up on something: down by its stair, and no further than the goal if that lies on it
				var top := _on(c, from) if _on(c, from) >= 0 else c.size() - 1
				var low := _beside_step(c, to)
				var down := c.slice(low if low > 0 and low < top else 0, top + 1)
				down.reverse()
				return down + (PackedVector3Array([to]) if low > 0 and low < top else walk(c[0], to))
		var p := _on_foot(from, to, feet)
		if p.is_empty() or _there(p[p.size() - 1], to):
			return p
		# feet alone do not get there: down through the air from the edge, or up by a stair or on rising air
		var brink := _brink(from) if cut and from.y > to.y + 6.0 else PackedVector3Array()
		if brink.size() > 1:
			return brink + PackedVector3Array([to])
		var end := p[p.size() - 1]
		if end.y > to.y + 6.0:
			return p + PackedVector3Array([to])
		steps = _stair(from, to)
		if steps.size():
			return steps
		var wind := lift_to(to) if to.y > end.y + 5.0 else []
		return p if wind.is_empty() else _on_foot(from, wind[0]) + PackedVector3Array([wind[0] + Vector3.UP * minf(wind[1], to.y - wind[0].y + 6.0), to])
	var up := _stair(from, to)
	if up.size():
		return up
	var last := PackedVector3Array([to])
	var l := lift_to(to)
	if l.is_empty():
		return walk(from, to)
	var foot: Vector3 = l[0]
	if from.y > to.y + 1.0 or (from.y > foot.y + 4.0 and Vector2(from.x - foot.x, from.z - foot.z).length() < 9.0) or _on_its_shoulder(from, to):
		return PackedVector3Array([from, to])
	return _on_foot(from, foot) + PackedVector3Array([foot + Vector3.UP * minf(l[1], to.y - foot.y + 6.0)]) + last


## Simply over there: ground all the way and nothing between. The squares of the map are too coarse for a temple or the top of a rock.
## Empty where that is not so.
func _straight(from: Vector3, to: Vector3) -> PackedVector3Array:
	var none := PackedVector3Array()
	var n := ceili(Vector2(to.x - from.x, to.z - from.z).length())
	if _space == null or n > SEEN or absf(to.y - from.y) > 5.0 or (_sea and from.y < DEEP):
		return none
	var out := PackedVector3Array([from])
	var on := from
	for i in maxi(1, n - 1):                # the last steps belong to the goal
		var q := from.lerp(to, i / float(n))
		var hit := _space.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(q.x, on.y + 1.2, q.z), Vector3(q.x, on.y - 1.0, q.z), 3))
		if hit.is_empty() or hit.normal.y < 0.72 or (_sea and hit.position.y < DEEP):
			return none
		if i > 0 and (_bars(on, hit.position, 0.0, to) or (_bars(on, hit.position, -0.4, to) and _bars(on, hit.position, 0.4, to))):
			return none
		on = hit.position
		if i > 0:
			out.append(on)
	if absf(on.y - to.y) > 2.0:
		return none
	out.append(to)
	return out


## Whether one stands up there already, only a little below the goal on the same rock or roof: then the way is up and over, not down again.
## More than five metres below, the rock between is a wall more often than not.
func _on_its_shoulder(from: Vector3, to: Vector3) -> bool:
	var n := ceili(Vector2(to.x - from.x, to.z - from.z).length())
	if _space == null or n > 16 or to.y - from.y > 5.0 or not _is_high(from):
		return false
	for i in range(1, n):
		var q := from.lerp(to, i / float(n))
		if _space.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(q.x, to.y + 2.0, q.z), Vector3(q.x, q.y - 2.5, q.z), 3)).is_empty():
			return false
	return true


## Whether something stands there that is not the goal itself.
func _bars(a: Vector3, b: Vector3, aside: float, goal: Vector3) -> bool:
	var hit := _wall(a, b, aside)
	return hit and not (hit.collider is Node3D and hit.collider.global_position.distance_to(goal) < 2.0)


## Along the stair that has a step beside the goal, or ends near it: from its foot, or from where one stands on it. Empty if there is none.
func _stair(from: Vector3, to: Vector3) -> PackedVector3Array:
	for c in _climbs:
		var end := c.size() - 1 if c[c.size() - 1].distance_to(to) < 9.0 else _beside_step(c, to)
		if end < 0:
			continue
		var k := _beside_step(c, from)
		if k >= 0 and absf(c[k].y - from.y) > 0.9 and not _is_high(from):
			k = -1                          # on the ground below it
		if k > end:
			var down := c.slice(end, k + 1)
			down.reverse()
			return down + PackedVector3Array([to])
		return (c.slice(k, end + 1) if k >= 0 else _on_foot(from, c[0]) + c.slice(0, end + 1)) + PackedVector3Array([to])
	return PackedVector3Array()


func _is_high(p: Vector3) -> bool:
	return p.y - floor_at(p.x, p.z) >= HIGH


## The step of a stair that is less than three metres from here, or -1.
static func _beside_step(c: PackedVector3Array, p: Vector3) -> int:
	var k := 0
	for i in c.size():
		if c[i].distance_squared_to(p) < c[k].distance_squared_to(p):
			k = i
	return k if c[k].distance_to(p) < 3.0 else -1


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


## The way on foot, from wherever one has got to. In a cleft or on a ledge the squares of the map are too coarse and it knows no way on:
## then the way out of there comes first. known: what walk() has said already.
func _on_foot(from: Vector3, to: Vector3, known := PackedVector3Array()) -> PackedVector3Array:
	var cut := _cut_off(from)
	if cut:
		var off := _out(from, to, true)
		if off.size():
			return off
		off = _brink(from)
		if off.size() > 1:
			return off + PackedVector3Array([to])      # nothing but cliffs all round
	var p := known if known.size() else walk(from, to)
	if cut or (p.size() and _there(p[p.size() - 1], to)):
		return p
	var out := _out(from, to)
	return out if out.size() else p


## Whether the nearest square of the map lies across a gorge from here, or up a wall. Not on a bridge or a stone above the land, nor below
## a deck: there the nearest square is the right one to go by.
func _cut_off(from: Vector3) -> bool:
	var a := _beside(from)
	var above := from.y - floor_at(from.x, from.z)
	if a == _cell(from) or above >= 3.0 or above < -2.0:
		return false
	var m := _spot(a)
	var y := from.y
	var n := maxi(1, ceili(Vector2(m.x - from.x, m.y - from.z).length()))
	for i in range(1, n + 1):
		var next: float = _kept[a].y if i == n and _kept.has(a) else floor_at(lerpf(from.x, m.x, float(i) / n), lerpf(from.z, m.y, float(i) / n))
		if next - y > WALL:
			return true
		y = next
	return false


## In a gully or on a ledge high up, too small for the squares of the map: a metre at a time to where it is a long way down.
func _brink(from: Vector3) -> PackedVector3Array:
	var n := LEDGE * 2 + 1
	var came := {LEDGE * n + LEDGE: -1}
	var edge: Array[int] = [LEDGE * n + LEDGE]
	var k := 0
	while k < edge.size():
		var c := edge[k]
		var x := from.x + c % n - LEDGE
		var z := from.z + c / n - LEDGE
		var y := floor_at(x, z)
		k += 1
		for o in ALL_ROUND:
			var q := c + o.y * n + o.x
			if came.has(q) or c % n + o.x < 0 or c % n + o.x >= n or q < 0 or q >= n * n or floor_at(x + o.x, z + o.y) - y > o.length():
				continue
			came[q] = c
			edge.append(q)
			if floor_at(x + o.x * 3.0, z + o.y * 3.0) < y - 8.0:
				var out := PackedVector3Array([Vector3(x + o.x * 3.0, y, z + o.y * 3.0)])
				while c != edge[0]:
					out.append(Vector3(from.x + c % n - LEDGE, floor_at(from.x + c % n - LEDGE, from.z + c / n - LEDGE), from.z + c / n - LEDGE))
					c = came[c]
				out.append(from)
				out.reverse()
				return out
	return PackedVector3Array([from])


## Whether one is as good as there at the end of a way: beside the goal, not at the foot of a ledge below it.
func _there(end: Vector3, to: Vector3) -> bool:
	return end.distance_to(to) < 6.0 and absf(end.y - minf(to.y, floor_at(to.x, to.z))) < 2.5


## Out of a place that is shut in on the map, or cut off from it, a metre at a time over the land itself: up what feet can climb, down over any
## edge, to the nearest square from which the goal can be reached. Empty if there is none, or if the place is not shut in at all. Somebody
## cut off is led on from the nearest square as far as feet get.
func _out(from: Vector3, to: Vector3, cut := false) -> PackedVector3Array:
	var room := {}
	if not cut and not _is_room(_beside(from), room):
		return PackedVector3Array()
	var n := OUT * 2 + 1
	var high := PackedFloat32Array()        # how high one stands on every metre that has been reached
	high.resize(n * n)
	high.fill(NAN)
	var came := PackedInt32Array()
	came.resize(n * n)
	var edge := PackedInt32Array([OUT * n + OUT])
	var y0 := floor_at(from.x, from.z)
	high[edge[0]] = from.y if from.y - y0 < 3.0 else y0
	var goal := _beside(to)
	var k := 0
	while k < edge.size():
		var c := edge[k]
		var i := c % n
		var j := c / n
		var on := Vector3(from.x + i - OUT, high[c], from.z + j - OUT)
		k += 1
		var square := _cell(on)
		if not room.has(square) and not _grid.is_point_solid(square) and (not _is_room(square, room) or room.has(goal)):
			var rest := walk(on, to)
			if rest.is_empty() or not cut and not _there(rest[rest.size() - 1], to):
				return PackedVector3Array()     # out in the open, and there is no way from there either
			var out := PackedVector3Array()
			while c != edge[0]:
				out.append(Vector3(from.x + c % n - OUT, high[c], from.z + c / n - OUT))
				c = came[c]
			out.append(from)
			out.reverse()
			return _rounder(out) + rest
		var steep := _land.normal_at(on.x, on.z).y < 0.695      # here one only slides
		for o in ALL_ROUND:
			if i + o.x < 0 or j + o.y < 0 or i + o.x >= n or j + o.y >= n:
				continue
			var q := c + o.y * n + o.x
			if not is_nan(high[q]):
				continue
			var y := floor_at(on.x + o.x, on.z + o.y)
			var far := 1.0 if o.x == 0 or o.y == 0 else 1.414
			if y - on.y > (-0.4 if steep else 1.0) * far or y < lowest:
				continue
			if _space:
				var hit := _space.intersect_ray(PhysicsRayQueryParameters3D.create(on + Vector3.UP, Vector3(on.x + o.x, maxf(y, on.y - 1.0) + 1.0, on.z + o.y), 2))
				if hit and hit.normal.y < 0.5 and not hit.collider is AnimatableBody3D:
					continue
			high[q] = y
			came[q] = c
			edge.append(q)
	return PackedVector3Array()


## Adds all squares to `room` that one can walk to from this one. False if they are too many for a place that is shut in.
func _is_room(from: Vector2i, room: Dictionary) -> bool:
	var edge: Array[Vector2i] = [from]
	var most := room.size() + SHUT
	room[from] = true
	while edge.size():
		var c: Vector2i = edge.pop_back()
		for o in 4:
			var q := c + ALL_ROUND[o]
			if not room.has(q) and _grid.is_in_boundsv(q) and not _grid.is_point_solid(q):
				if room.size() >= most:
					return false
				room[q] = true
				edge.append(q)
	return true


## The way on foot, from ground to ground. A wall thinner than a square of the map is found by looking along the way:
## then the square behind it is closed for good, and the way is sought again, unless there is no other.
func walk(from: Vector3, to: Vector3) -> PackedVector3Array:
	var a := _beside(from)
	var b := _beside(to)
	var out := PackedVector3Array()
	var closed := NOWHERE
	var left := INF                       # squares from its end to the goal
	var long := INF
	for turn in 16:
		var cells := _route(a, b)
		var away := (cells[cells.size() - 1] - b).length() if cells.size() else INF
		if closed != NOWHERE and (away > left + 1.0 or cells.size() > long + 50.0):
			_grid.set_point_solid(closed, false)
			_narrow[closed] = true
			break
		if cells.is_empty():
			break
		left = away
		long = cells.size()
		out = _line(cells, from, a != _cell(from), b, to)
		closed = _walled(out, from, to)
		if closed == NOWHERE or closed == a or closed == b:
			break
		_grid.set_point_solid(closed)
	return out


## The squares from a to b. Where no way leads to b, to the nearest one that can be reached: asked for b itself the grid would look at every
## square of the land first, and the picture stops for a tenth of a second.
func _route(a: Vector2i, b: Vector2i) -> Array[Vector2i]:
	var mine := _part_of[a.y * _n + a.x] if ready else 0
	var end := b
	if mine != 0 and _part_of[b.y * _n + b.x] != mine:
		var least := INF
		var r := 1
		while r <= least and r < 150:
			for k in range(-r, r + 1):
				for q: Vector2i in [b + Vector2i(k, -r), b + Vector2i(k, r), b + Vector2i(-r, k), b + Vector2i(r, k)]:
					if q.x < 0 or q.y < 0 or q.x >= _n or q.y >= _n or _part_of[q.y * _n + q.x] != mine or _grid.is_point_solid(q):
						continue
					var far := r + 0.414 * absi(k) + (q - a).length() * 0.0001
					if far < least:
						least = far
						end = q
			r += 1
	return _grid.get_id_path(a, end, true)


## Which squares hang together. Great rocks that are minded later can only cut a piece in two, and then it just takes longer.
func _count_parts() -> void:
	_part_of.resize(_n * _n)
	var open := PackedByteArray()
	open.resize(_n * _n)
	for j in _n:
		for i in _n:
			open[j * _n + i] = 0 if _grid.is_point_solid(Vector2i(i, j)) else 1      # its rim is solid: no step leads over it
	var parts := 0
	for first in _n * _n:
		if open[first] == 0:
			continue
		parts += 1
		open[first] = 0
		var edge := PackedInt32Array([first])
		var k := 0
		while k < edge.size():
			var c := edge[k]
			k += 1
			_part_of[c] = parts
			for q: int in [c + 1, c - 1, c + _n, c - _n]:
				if q >= 0 and q < open.size() and open[q]:
					open[q] = 0
					edge.append(q)
		if edge.size() < SMALL:
			for c in edge:
				_part_of[c] = 0


## The way through these squares with its corners cut. A start with a height has its own square still before it.
func _line(cells: Array[Vector2i], from: Vector3, first: bool, b: Vector2i, to: Vector3) -> PackedVector3Array:
	var last := cells[cells.size() - 1]
	var out := PackedVector3Array([Vector3(from.x, NAN, from.z)])
	for i in range(0 if first else 1, cells.size() - 1):
		out.append(_step_in(cells[i]))
	if last != b or b != _cell(to):
		out.append(_step_in(last))
	if last == b:
		out.append(Vector3(to.x, NAN, to.z))
	for turn in 2:
		out = _rounder(out)
	for i in out.size():
		if is_nan(out[i].y):
			out[i].y = floor_at(out[i].x, out[i].z)
	# At the edge of a bridge the map knows only the depth, below a deck only the deck: evenly from the feet to where it is right again.
	var under := out[0].y > from.y + 2.0
	var on := from
	var done := 0
	for k in out.size():
		if Vector2(out[k].x - from.x, out[k].z - from.z).length() > (18.0 if under else 12.0):
			break
		var far := Vector2(out[k].x - on.x, out[k].z - on.z).length()
		if absf(out[k].y - on.y) < 3.0 + far:
			for i in range(done, k):
				out[i].y = lerpf(on.y, out[k].y, Vector2(out[i].x - on.x, out[i].z - on.z).length() / maxf(far, 0.1))
			if not under:
				break
			on = out[k]                       # there is more of the deck to come, perhaps
			done = k + 1
	return out


## The square behind the first wall on this way that one cannot get past by a step aside, or NOWHERE.
func _walled(p: PackedVector3Array, from: Vector3, to: Vector3) -> Vector2i:
	if _space == null:
		return NOWHERE
	for i in range(1, p.size()):
		if p[i].distance_to(from) < 3.5 or p[i].distance_to(to) < 3.5:
			continue
		var hit := _wall(p[i - 1], p[i], 0.0)
		if hit.is_empty() or _wall(p[i - 1], p[i], 1.0).is_empty() or _wall(p[i - 1], p[i], -1.0).is_empty():
			continue
		var c := _cell(p[i - 1])
		var d := _cell(p[i])
		if hit.collider is Node3D:
			var mid: Vector3 = hit.collider.global_position
			if p[i].distance_squared_to(mid) > p[i - 1].distance_squared_to(mid):
				var o := c
				c = d
				d = o
		for q: Vector2i in [d, c]:           # the one nearer to the middle of the thing first
			if not _narrow.has(q) and not _grid.is_point_solid(q):
				return q
	return NOWHERE


## What stands in the way from a to b at the height of a belt, this far beside it.
func _wall(a: Vector3, b: Vector3, aside: float) -> Dictionary:
	var on := (b - a).normalized()
	var off := on.cross(Vector3.UP).normalized() * aside + Vector3.UP
	var hit := _space.intersect_ray(PhysicsRayQueryParameters3D.create(a - on * 0.5 + off, b + on * 0.5 + off, 2))
	return hit if hit and hit.normal.y < 0.5 and not hit.collider is AnimatableBody3D else {}


## Where one treads in a cell. On open ground the height is left out until the corners are cut.
func _step_in(c: Vector2i) -> Vector3:
	if _kept.has(c):
		return _kept[c]
	var m := _middle(c)
	return Vector3(m.x, NAN, m.y)


## The way over the water, for a boat.
func sail(from: Vector3, to: Vector3) -> PackedVector3Array:
	var out := PackedVector3Array()
	if not ready or not _sea:
		return out
	var cells := _water.get_id_path(_near(_cell(from), _water), _near(_cell(to), _water), true)
	out.append(Vector3(from.x, 0.0, from.z))
	for c in cells:
		out.append(Vector3(_middle(c).x, 0.0, _middle(c).y))
	return _rounder(_rounder(out))


## What one stands on: a bridge, the land, or the water.
func floor_at(x: float, z: float) -> float:
	var y := _land.y_at(x, z)
	var d: float = _deck.get(_cell(Vector3(x, 0, z)), -INF)
	return maxf(maxf(y, d), 0.0 if _sea else -INF)


func _cell(p: Vector3) -> Vector2i:
	return Vector2i(clampi(int((p.x + reach) / cell), 0, _n - 1), clampi(int((p.z + reach) / cell), 0, _n - 1))


func _middle(c: Vector2i) -> Vector2:
	return (Vector2(c) + Vector2(0.5, 0.5)) * cell - Vector2(reach, reach)


## Where the way goes in a cell: on a path along its line, elsewhere through the middle.
func _spot(c: Vector2i) -> Vector2:
	var k: Variant = _kept.get(c)
	return _middle(c) if k == null else Vector2(k.x, k.z)


## From one point to another in steps so short that no square is left out.
func _steps(from: Vector3, to: Vector3) -> PackedVector3Array:
	var out := PackedVector3Array()
	var n := maxi(ceili(from.distance_to(to) / (cell * 0.35)), 1)
	for k in n + 1:
		out.append(from.lerp(to, float(k) / n))
	return out


## The squares under a path or a bridge belong to the way. Returns them.
func _lay(points: PackedVector3Array, deck: bool, path := -1) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var last := Vector3.INF
	for k in points.size():
		if path >= 0 and _barred.has(Vector2i(path, k)):
			last = Vector3.INF
			continue
		var c := _cell(points[k])
		if last.is_finite() and c.x != out[-1].x and c.y != out[-1].y:
			# nobody is let through between two corners, so the square beside them is needed as well
			var half := (last + points[k]) * 0.5
			var a := Vector2i(c.x, out[-1].y)
			var b := Vector2i(out[-1].x, c.y)
			out.append(_keep(a if _middle(a).distance_squared_to(Vector2(half.x, half.z)) < _middle(b).distance_squared_to(Vector2(half.x, half.z)) else b, half, deck))
		out.append(_keep(c, points[k], deck))
		last = points[k]
	return out


func _keep(c: Vector2i, p: Vector3, deck: bool) -> Vector2i:
	if deck and not _deck.has(c):
		_kept.erase(c)                      # whatever runs below it
	if deck:
		_deck[c] = p.y
	elif _deck.has(c):
		return c
	var m := _middle(c)
	if not _kept.has(c) or _spot(c).distance_squared_to(m) > Vector2(p.x, p.z).distance_squared_to(m):
		_kept[c] = p
	_grid.set_point_solid(c, false)
	_grid.set_point_weight_scale(c, 0.5)
	return c


## A room without a door is no place to begin or to end at: what is shut in between walls belongs to them.
func _fill() -> void:
	var known := {}
	for c: Vector2i in _shut:
		for o: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			var from := c + o
			if known.has(from) or not _grid.is_in_boundsv(from) or _grid.is_point_solid(from):
				continue
			var room := {from: true}
			var edge: Array[Vector2i] = [from]
			var small := true
			while edge.size() and small:
				var at: Vector2i = edge.pop_back()
				for d: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
					var q := at + d
					if known.has(q) or room.size() > ROOM:
						small = false
						break
					if not room.has(q) and not _grid.is_point_solid(q):
						room[q] = true
						edge.append(q)
			for q: Vector2i in room:
				if small:
					_grid.set_point_solid(q)
					_kept.erase(q)
				else:
					known[q] = true


## The squares about this one that lie over the edge of its cliff, or up on its wall, are no way to it.
func _part(c: Vector2i, h: PackedFloat32Array) -> void:
	for o in 9:
		var q := c + Vector2i(o % 3 - 1, o / 3 - 1)
		if not _kept.has(q) and _grid.is_in_boundsv(q) and absf(h[q.y * _n + q.x] - _kept[c].y) > BANK * cell * (1.0 if o % 2 else 1.42):
			_grid.set_point_solid(q)


## Where the way from or to this place begins: the nearest square one can stand in that is about as high and in sight from there,
## not the one below the cliff or behind the wall, nor the bridge above one's head. From a slope below a bridge it may be further down.
func _beside(p: Vector3) -> Vector2i:
	var c := _cell(p)
	var floor_here := floor_at(p.x, p.z)
	var y := p.y if p.y - floor_here < 3.0 else floor_here
	var first := Vector2i(-1, -1)
	var down := Vector2i(-1, -1)
	var near := INF
	for r in 7:
		var ring := []
		for j in range(-r, r + 1):
			for i in range(-r, r + 1):
				var q := c + Vector2i(i, j)
				if maxi(absi(i), absi(j)) == r and _grid.is_in_boundsv(q) and not _grid.is_point_solid(q):
					var m := _spot(q)
					var at := Vector3(m.x, _kept[q].y if _kept.has(q) else floor_at(m.x, m.y), m.y)
					var far := Vector2(at.x - p.x, at.z - p.z).length_squared()
					if absf(at.y - y) < 3.0 and not (at.y - y > WALL and _deck.has(q)):
						ring.append([far, q, at])
					elif floor_here > p.y + 2.0 and at.y < y and at.y > y - 20.0 and far < near:
						near = far
						down = q
		ring.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
		for q: Array in ring:
			if first.x < 0:
				first = q[1]
			if _space == null:
				return q[1]
			var hit := _space.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(p.x, y + 0.9, p.z), q[2] + Vector3.UP * 0.9, 2))
			if hit.is_empty() or hit.collider is AnimatableBody3D:       # whoever moves is no wall
				return q[1]
	if first.x < 0:
		first = down
	return first if first.x >= 0 else _near(c)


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


## Cuts the corners.
static func _rounder(p: PackedVector3Array) -> PackedVector3Array:
	if p.size() < 3:
		return p
	var out := PackedVector3Array([p[0]])
	for i in p.size() - 1:
		out.append(p[i].lerp(p[i + 1], 0.25))
		out.append(p[i].lerp(p[i + 1], 0.75))
	out.append(p[p.size() - 1])
	return out
