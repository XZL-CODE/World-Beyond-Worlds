extends Node
## Can one climb what looks as if one could? On the real land of a world somebody walks up to a dozen and more steep places, six to forty
## metres high, and just keeps pushing: up to the top, resting where there is room to stand, never into the rock and never through the ground.
##   godot --headless --path . --fixed-fps 60 res://tests/climb.tscn -- isles [how many] [seed]
##   ... -- isles peaks    is every peak of this world (core/play/peak.gd) to be reached by hand from the ground beneath it, with the
##                         strength of a beginner, resting only where one can stand, with what one has when this world opens?
##   ... -- isles peaks 249,-347 ...     the same for the highest thing at these places: for finding new ones
##   ... -- hands          what the hands can do: leaps, a leap along the wall, letting go, tired hands, corners, overhangs, out of the water

const FAR := 535.0                    ## metres from the middle, inside the glass
const TIRED := 0.45                   ## a sensible person rests with so little left

var main: Main
var p: Player
var w: World
var wrong := 0
var _inside := 0                      ## steps spent in the ground or in a rock, and the worst of them
var _deep := 0.0
var _where := ""
var _query := PhysicsShapeQueryParameters3D.new()


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	var a := OS.get_cmdline_user_args()
	var what := a[0] if a.size() else "isles"
	OS.set_environment("WBW_STAY", "1")
	Keys.bot = true
	Game.as_if(what if what in Game.WORLDS else "isles")
	Game.steps.all = true
	main = Main.new()
	main.name = "Main"
	get_tree().root.add_child(main)
	await main.open(Game.world)
	w = main.world
	p = main.player
	var c := CapsuleShape3D.new()
	c.radius = 0.17
	c.height = 1.2
	_query.shape = c
	_query.collision_mask = 3
	_query.exclude = [p.get_rid()]
	await seconds(0.5)
	if what == "hands":
		await _hands()
	elif a.size() > 1 and a[1] == "peaks":
		await _peaks(a.slice(2))
	else:
		await _cliffs(int(a[1]) if a.size() > 1 else 16, int(a[2]) if a.size() > 2 else 1)
	print("%s: %s" % [what, "all is well, finished" if wrong == 0 else "%d things are WRONG" % wrong])
	get_tree().quit(1 if wrong else 0)


func seconds(secs: float) -> void:
	for i in roundi(secs * 60.0):
		await get_tree().physics_frame


func check(what: String, good: bool, more := "") -> void:
	print("  %s  %s%s" % ["ok   " if good else "WRONG", what, "   " + more if more else ""])
	if not good:
		wrong += 1


## ------------------------------------------------------------------ the land's own cliffs

## Steep places with room to stand at the foot: [foot, the way up, height of the top].
func _places(many: int, luck: int) -> Array[Array]:
	var rng := RandomNumberGenerator.new()
	rng.seed = luck
	var out: Array[Array] = []
	var land := w.land
	for i in 400000:
		if out.size() >= many:
			break
		var x := rng.randf_range(-FAR, FAR)
		var z := rng.randf_range(-FAR, FAR)
		if Vector2(x, z).length() > FAR or land.normal_at(x, z, 0.8).y < 0.85:
			continue
		var y := land.y_at(x, z)
		if y < (0.3 if w.has_sea() else (2.0 if Game.world == "inkcloud" else -20.0)):
			continue
		var a := rng.randf() * TAU
		var way := Vector3(sin(a), 0, cos(a))
		if land.y_at(x + way.x * 3.0, z + way.z * 3.0) < y + 2.2:
			continue
		var n := land.normal_at(x + way.x * 2.0, z + way.z * 2.0, 1.5)
		way = -Vector3(n.x, 0, n.z).normalized()
		# up along that line, as far as it stays steep
		var top := y
		var flat := 0.0
		for k in range(1, 80):
			var q := Vector3(x, 0, z) + way * k * 0.75
			var h := land.y_at(q.x, q.z)
			flat = flat + 0.75 if h < top + 0.5 else 0.0
			top = maxf(top, h)
			if flat > 2.2:
				break
		var run := 0.0
		for k in range(1, 80):
			run = k * 0.75
			if land.y_at(x + way.x * run, z + way.z * run) >= top - 0.5:
				break
		var high := top - y
		if high < 6.0 or high > 40.0 or high / run < 1.15 or Vector2(x + way.x * run, z + way.z * run).length() > FAR:
			continue
		if out.any(func(o: Array) -> bool: return Vector2(o[0].x - x, o[0].z - z).length() < 30.0) or not _room(Vector3(x, y + 0.1, z)):
			continue
		out.append([Vector3(x, y, z), way, top])
	return out


func _room(at: Vector3) -> bool:
	_query.transform = Transform3D(Basis(), at + Vector3.UP * 0.75)
	return w.get_world_3d().direct_space_state.intersect_shape(_query, 1).is_empty()


## Is the body where nothing else is?
func _look() -> void:
	var at := p.global_position
	var under := 0.0
	if w.land.y_at(at.x, at.z) - at.y > 0.3:
		# the height of the map is rounder than the ground itself: ask that
		var ray := PhysicsRayQueryParameters3D.create(at + Vector3.UP * 80.0, at + Vector3.UP * 0.2, 1)
		var hit := w.get_world_3d().direct_space_state.intersect_ray(ray)
		under = hit.position.y - at.y if hit and hit.collider == w.terrain.collider else 0.0
	if p.mode in [Player.Mode.SWIM, Player.Mode.RIDE] or p.held:
		return
	if under > 0.35 or p._climb < 0.0 and not _room(at):
		_inside += 1
		_deep = maxf(_deep, under)
		_where = "%.1v as %s" % [at, Player.STATES[p.mode]]


func _cliffs(many: int, luck: int) -> void:
	var all := _places(many, luck)
	check("steep places found", all.size() >= mini(many, 12), str(all.size()))
	var tops := 0
	for o in all:
		if await _up(o[0], o[1], o[2]):
			tops += 1
	print("  %d of %d up to the very top" % [tops, all.size()])


## Walks at it and pushes. True when it got to the top.
func _up(foot: Vector3, way: Vector3, top: float) -> bool:
	Keys.bot_move = Vector2.ZERO
	p.warp(foot + Vector3.UP * 0.1, atan2(-way.x, -way.z))
	p.wall.used = 0.0
	_inside = 0
	_deep = 0.0
	await seconds(0.4)
	for i in 900:                       # a world that carries home whoever has fallen may have taken the jump there for a fall
		if not p.held:
			break
		await get_tree().physics_frame
	for again in 4:
		if p.global_position.distance_to(foot) < 1.5 and not p.held:
			break
		await _wait(func() -> bool: return not p.held, 30.0)
		p.warp(foot + Vector3.UP * 0.1, atan2(-way.x, -way.z))
		await seconds(0.4)
	var high := top - foot.y
	var most := 12.0 + high * 2.2
	var t := 0.0
	var best := foot.y
	var still := 0.0                    # seconds without getting higher
	var rest := foot.y                  # the highest place one has stood on
	var rests := 0
	var pause := 0.0
	var slips := 0
	var slipped := false
	var held := 0.0
	while t < most and p.global_position.y < top - 1.2 and still < 9.0:
		p.cam.yaw = atan2(-way.x, -way.z)
		var stands := p.mode == Player.Mode.WALK and p.is_on_floor() and p._steep <= 0.0
		if p.held:
			break
		if stands and p.global_position.y > rest + 1.0:
			rest = p.global_position.y
			rests += 1
		if stands and p.wall.left() < Game.grip() * TIRED and pause <= 0.0:
			pause = 1.6
		pause -= 1.0 / 60.0
		Keys.bot_move = Vector2.ZERO if pause > 0.0 else Vector2(0, 1)
		# held up under something: a little to one side, then to the other
		if still > 2.0 and pause <= 0.0:
			Keys.bot_move = Vector2(1.0 if fmod(still, 4.0) < 2.0 else -1.0, 0.7).normalized()
		await get_tree().physics_frame
		t += 1.0 / 60.0
		_look()
		held += 1.0 / 60.0 if p.mode == Player.Mode.CLIMB else 0.0
		slips += 1 if p.wall.slipping and not slipped else 0
		slipped = p.wall.slipping
		if p.global_position.y > best + 0.2:
			best = p.global_position.y
			still = 0.0
		elif pause <= 0.0:
			still += 1.0 / 60.0
	Keys.bot_move = Vector2.ZERO
	var there := p.global_position.y >= top - 1.2
	# not the top: a rest well above the foot will do, or tired hands on a wall longer than they last
	var well := there or rest > foot.y + 3.0 or slips > 0
	well = well and _inside < 3
	check("%5.1f m at %.1v, yaw %.0f" % [high, foot, rad_to_deg(atan2(-way.x, -way.z))], well, "%s after %.1f s, %.1f m up, %.1f s on the wall, %d rests, %d slips%s" % ["top" if there else ("CARRIED OFF" if p.held else "NOT THE TOP"), t, best - foot.y, held, rests, slips,
		", IN THE ROCK for %d steps, %.2f m deep, last at %s" % [_inside, _deep, _where] if _inside else ""] + ("" if there else ", ends at %.1v as %s, n %.2v, shut %.1f" % [p.global_position, Player.STATES[p.mode], p.wall.n, p.wall._shut]))
	return there


## ------------------------------------------------------------------ the peaks

const SIDES := 12                     ## ways up that are tried, from all round
const AROUND := 260.0                 ## metres from a peak within which the ground beneath it is looked for


func _peaks(at: PackedStringArray) -> void:
	Game.level = 1
	Game.boons.clear()
	while not w.way.ready:
		await get_tree().process_frame
	var all := {}
	for k: String in w.peaks:
		all[k] = w.peaks[k].global_position
	if at.size():
		all.clear()
		for s in at:
			all[s] = _top_at(float(s.get_slice(",", 0)), float(s.get_slice(",", 1)))
	check("peaks", all.size() >= 1 if at.size() else all.size() in [4, 5], str(all.size()))
	for k: String in all:
		await _peak(k, all[k], at.is_empty())


## The highest thing here.
func _top_at(x: float, z: float) -> Vector3:
	var hit := w.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(x, 400, z), Vector3(x, -100, z), 3))
	return hit.position if hit else w.at(x, z)


## Up to one peak, from one side after another until one is found on which the hands last.
func _peak(id: String, top: Vector3, real: bool) -> void:
	var tried := 0
	var good := 0
	var told := ""
	var nearest := INF
	for i in SIDES:
		var a := TAU * (i * 5 % SIDES) / SIDES
		var foot := _foot(top, Vector3(sin(a), 0, cos(a)))
		if foot == Vector3.INF:
			continue
		tried += 1
		var o := await _up_to(foot, top)
		nearest = minf(nearest, o.short)
		if o.there:
			good += 1
			if told == "":
				told = "from %.0v: %.0f m up in %.0f s, %d rests, %.1f m of strength left at the least" % [foot, top.y - foot.y, o.secs, o.rests, o.least]
		if real and good:
			break
	if real:
		check("%s at %.0v" % [id, top], good > 0 and Game.has("peak", id), told if good else "NOBODY GETS UP: %d sides tried, %.1f m short" % [tried, nearest])
	else:
		check("%s at %.1v" % [id, top], good > 0, "%d of %d sides, %s" % [good, tried, told if good else "%.1f m short" % nearest])


## Where one sets out that way: the first place outwards from the peak to which one can walk or swim from where this world begins.
func _foot(top: Vector3, out: Vector3) -> Vector3:
	var from := w.arrival().origin
	for k in range(2, int(AROUND / 3.0)):
		var q := top + out * k * 3.0
		q.y = w.land.y_at(q.x, q.z)
		if Vector2(q.x, q.z).length() > w.edge - 5.0:
			break
		if top.y - q.y < 6.0:
			continue
		if w.has_sea() and q.y < -1.6:
			return Vector3(q.x, -0.9, q.z)
		if (w.has_sea() and q.y < 0.3) or w.land.normal_at(q.x, q.z, 1.0).y < 0.82 or not _room(q + Vector3.UP * 0.15):
			continue
		var walk := w.way.find(from, q)
		if walk.size() and walk[-1].distance_to(q) < 3.5:
			return q
	return Vector3.INF


## Climbs towards a place above, resting before the hands are tired: {there, secs, rests, least, short}.
func _up_to(foot: Vector3, top: Vector3) -> Dictionary:
	Keys.bot_move = Vector2.ZERO
	for again in 4:
		await _wait(func() -> bool: return not p.held, 30.0)
		p.warp(foot + Vector3.UP * 0.1, atan2(foot.x - top.x, foot.z - top.z))
		await seconds(0.6)
		if p.global_position.distance_to(foot) < 2.5 and not p.held:
			break
	p.wall.used = 0.0
	p.wall.slipping = false
	_inside = 0
	_deep = 0.0
	var o := {there = false, secs = 0.0, rests = 0, least = Game.grip(), short = INF}
	var most := 30.0 + (top.y - foot.y) * 2.4 + Vector2(top.x - foot.x, top.z - foot.z).length() * 0.6
	var best := INF
	var still := 0.0                    # seconds without coming nearer
	var pause := 0.0
	var rested := foot.y
	var side := 1.0
	while o.secs < most and still < 26.0 and not p.held:
		var d := top - p.global_position
		var flat := Vector2(d.x, d.z).length()
		var stands := p.mode == Player.Mode.WALK and p.is_on_floor() and p._steep <= 0.0
		if flat < Peak.NEAR and absf(d.y) < 2.0 and stands:
			o.there = true
			break
		p.cam.yaw = atan2(-d.x, -d.z)
		if stands and p.wall.left() < Game.grip() * 0.9 and pause <= 0.0:
			pause = 1.6
			if p.global_position.y > rested + 1.0:
				rested = p.global_position.y
				o.rests += 1
		pause -= 1.0 / 60.0
		var m := Vector2(0, 1)
		if pause > 0.0:
			m = Vector2.ZERO
		elif still > 1.5:
			# held up: along the wall to one side, further each time, then to the other
			var turn := fmod(still, 8.0)
			side = 1.0 if turn < 3.0 else -1.0
			m = Vector2(side, 0.45 if fmod(turn, 1.0) > 0.4 else -0.1).normalized()
			if roundi(still * 60.0) % 150 == 0 and p.wall.left() > 5.0:
				Keys.bot_move = Vector2(side * 0.5, 0.8)
				await _tap("jump")
		Keys.bot_move = m
		await get_tree().physics_frame
		o.secs += 1.0 / 60.0
		_look()
		if p.mode == Player.Mode.CLIMB:
			o.least = minf(o.least, p.wall.left())
		if p.wall.slipping:
			break
		var far := flat * 0.4 + absf(d.y)
		o.short = minf(o.short, top.y - p.global_position.y)
		if far < best - 0.25:
			best = far
			still = 0.0
		elif pause <= 0.0:
			still += 1.0 / 60.0
	Keys.bot_move = Vector2.ZERO
	if o.there and _inside > 3:
		check("never in the rock on the way", false, "%d steps, last at %s" % [_inside, _where])
	if o.there:
		await seconds(3.0)                 # what is written down there
	return o


## ------------------------------------------------------------------ what the hands can do

const YARD := Vector3(0, 300, 0)      ## high over the world, where nothing else is

var _yard: Array[Node] = []


## A block of the yard; at is the middle of its foot.
func _block(at: Vector3, size: Vector3, turn := Vector3.ZERO, body: PhysicsBody3D = null) -> PhysicsBody3D:
	var b := body if body else StaticBody3D.new()
	var s := CollisionShape3D.new()
	s.shape = BoxShape3D.new()
	s.shape.size = size
	b.add_child(s)
	b.collision_layer = 2
	w.add_child(b)
	b.global_transform = Transform3D(Basis.from_euler(turn), YARD + at + Vector3.UP * size.y * 0.5)
	b.reset_physics_interpolation()
	_yard.append(b)
	return b


## An empty yard with nothing but its floor. The traveller stands at a place in it and looks north, along -z.
func _clear(at := Vector3(0, 0, 3)) -> void:
	for b in _yard:
		b.queue_free()
	_yard.clear()
	Keys.bot_move = Vector2.ZERO
	Keys.drop()
	_block(Vector3(0, -1, 0), Vector3(60, 1, 60))
	await seconds(0.05)
	p.warp(YARD + at, 0.0)
	p.wall.used = 0.0
	p.wall.away = 0.0
	await seconds(0.5)


func _tap(key: String, secs := 0.05) -> void:
	Input.action_press(key)
	await seconds(secs)
	Input.action_release(key)


## Waits for something, but not for ever: how long it took, or -1.
func _wait(good: Callable, most: float) -> float:
	for i in roundi(most * 60.0):
		if good.call():
			return i / 60.0
		await get_tree().physics_frame
	return -1.0


func _climbs() -> bool:
	return p.mode == Player.Mode.CLIMB


func _y() -> float:
	return p.global_position.y - YARD.y


## Highest point of a flight of so many presses of the jump key.
func _hop(presses: int) -> float:
	await _clear()
	var top := 0.0
	for k in presses:
		Input.action_press("jump")
		for i in 90:
			await get_tree().physics_frame
			top = maxf(top, _y())
			if i > 3 and p.velocity.y < 0.3:
				break
		Input.action_release("jump")
		await get_tree().physics_frame
	var used := p._leaps
	Keys.drop()
	await _wait(p.is_on_floor, 4.0)
	return top if used == presses - 1 else -top


func _hands() -> void:
	Game.abilities.clear()
	print("leaps")
	var one := await _hop(1)
	var two := await _hop(2)
	var three := await _hop(3)
	check("two jumps from the first minute", one > 1.2 and two > one + 1.2, "%.2f m, %.2f m" % [one, two])
	check("no third without the feather", three < 0.0 and -three < two + 0.1, "%.2f m" % -three)
	Game.learn("leap2")
	three = await _hop(3)
	check("a third with it", three > two + 1.2, "%.2f m" % three)
	check("and no fourth", await _hop(4) < 0.0)
	Game.learn("glide")
	await _clear()
	await _tap("jump", 0.2)
	await seconds(0.1)
	await _tap("jump")
	await seconds(0.1)
	check("with the umbrella in the bag a tap still leaps", p._leaps == 1 and p.mode == Player.Mode.AIR)
	Input.action_press("jump")
	check("and holding opens it", await _wait(func() -> bool: return p.mode == Player.Mode.GLIDE, 1.5) >= 0.0)
	Game.abilities.clear()

	print("taking hold")
	await _clear()
	_block(Vector3(0, 0, -2), Vector3(12, 40, 4))
	p.warp(YARD + Vector3(0, 0, 0.32))
	await seconds(0.3)
	Keys.bot_move = Vector2(0, 1)
	var t := await _wait(_climbs, 1.0)
	check("on foot after a moment", t > 0.12 and t < 0.4, "%.2f s" % t)
	await _wait(func() -> bool: return _y() > 1.0, 3.0)
	var from := _y()
	await seconds(2.0)
	check("up the wall", absf((_y() - from) / 2.0 - 1.7) < 0.25, "%.2f m/s" % ((_y() - from) / 2.0))
	Input.action_press("sprint")
	from = _y()
	await seconds(1.0)
	check("faster with the run key", _y() - from > 2.2, "%.2f m/s" % (_y() - from))
	Keys.drop()
	var x := p.global_position.x
	Keys.bot_move = Vector2(1, 0)
	await seconds(1.0)
	check("sideways to the right", p.global_position.x - x > 1.5 and _climbs(), "%.2f m/s" % (p.global_position.x - x))
	Keys.bot_move = Vector2(0, -1)
	from = _y()
	await seconds(1.0)
	check("and down", from - _y() > 1.7 and _climbs(), "%.2f m/s" % (from - _y()))
	Keys.bot_move = Vector2.ZERO
	await seconds(0.3)
	var left := p.wall.left()
	from = _y()
	await seconds(10.0)
	check("holding still costs next to nothing", left - p.wall.left() < 0.6 and absf(_y() - from) < 0.03 and _climbs(), "%.2f m in ten seconds" % (left - p.wall.left()))
	check("the key to let go is shown", p._hint == "ui.use.let_go")

	print("leaps from the wall")
	left = p.wall.left()
	from = _y()
	await _tap("jump")
	await seconds(0.7)
	check("up", _climbs() and absf(_y() - from - 2.0) < 0.35, "%.2f m for %.2f m of strength" % [_y() - from, left - p.wall.left()])
	x = p.global_position.x
	Keys.bot_move = Vector2(-1, 0)
	await _tap("jump")
	Keys.bot_move = Vector2.ZERO
	await seconds(0.7)
	check("to the side", _climbs() and x - p.global_position.x > 1.6, "%.2f m" % (x - p.global_position.x))
	Keys.bot_move = Vector2(0, -1)
	var z := p.global_position.z
	await _tap("jump")
	await seconds(0.25)
	check("backwards into the air", p.mode == Player.Mode.AIR and p.global_position.z > z + 0.8 and p._leaps == 0, "%.2f m away" % (p.global_position.z - z))
	Keys.bot_move = Vector2(0, 1)
	await _tap("jump")
	check("where one can leap again", p._leaps == 1)
	check("and take hold again", await _wait(_climbs, 2.0) >= 0.0)
	Keys.bot_move = Vector2.ZERO
	await _tap("use")
	await seconds(0.3)
	check("letting go", p.mode == Player.Mode.AIR and p.velocity.y < -2.0)
	Keys.bot_move = Vector2(0, 1)
	t = await _wait(_climbs, 2.0)
	check("and catching oneself", t >= 0.0, "%.2f s" % t)

	print("tired hands")
	await _wait(p.is_on_floor, 0.1)
	await _clear()
	_block(Vector3(0, 0, -2), Vector3(12, 60, 4))
	p.warp(YARD + Vector3(0, 0, 0.32))
	await seconds(0.2)
	var flame := Game.flame
	Keys.bot_move = Vector2(0, 1)
	t = await _wait(func() -> bool: return p.wall.slipping, 30.0)
	var high := _y()
	check("they last for so many metres", t > 0.0 and absf(high - Game.grip()) < 1.5, "%.1f m in %.1f s" % [high, t])
	t = await _wait(func() -> bool: return _climbs() and not p.wall.slipping, 4.0)
	check("one slides and holds again", t > 0.4 and high - _y() > 2.0 and high - _y() < 4.5, "%.2f m lower" % (high - _y()))
	var tops := high
	for i in 60 * 25:
		await get_tree().physics_frame
		tops = maxf(tops, _y())
	check("but gets no higher that way", tops < high + 0.3, "%.2f m" % (tops - high))
	# nor by pushing off again and again
	for k in 12:
		Keys.bot_move = Vector2(0, -1)
		await _tap("jump")
		await seconds(0.15)
		Keys.bot_move = Vector2(0, 1)
		await _tap("jump")
		await _wait(_climbs, 1.5)
		tops = maxf(tops, _y())
	check("nor by leaping off and on", tops < high + 1.0, "%.2f m" % (tops - high))
	Keys.bot_move = Vector2(0, -1)
	t = await _wait(func() -> bool: return p.is_on_floor() and p.mode == Player.Mode.WALK, 40.0)
	check("down to the ground, unhurt", t >= 0.0 and Game.flame == flame)
	Keys.bot_move = Vector2.ZERO
	t = await _wait(func() -> bool: return p.wall.used <= 0.0, 4.0)
	check("rested in a second and a half", t > 0.5 and t < 1.7, "%.2f s" % t)

	# with fresh hands: let go, leap twice in the air, take hold, and once more
	Keys.bot_move = Vector2(0, 1)
	p.warp(YARD + Vector3(0, 0, 0.32))
	await _wait(_climbs, 3.0)
	await seconds(2.0)
	tops = _y()
	for k in 40:
		await _tap("use")
		for i in 2:
			await _tap("jump", 0.33)
			await seconds(0.02)
		await _wait(_climbs, 1.5)
		tops = maxf(tops, _y())
	check("letting go and leaping up is not for nothing", tops < 8.0, "%.1f m up" % tops)
	await _wait(p.is_on_floor, 30.0)

	print("shapes")
	await _over_it("a wall leaning out by 10 degrees", 6.0, func() -> void: _block(Vector3(0, 0, -3), Vector3(8, 6, 4), Vector3(deg_to_rad(10), 0, 0)))
	await _over_it("a wall leaning out by 18 degrees", 5.0, func() -> void: _block(Vector3(0, 0, -3), Vector3(8, 6, 4), Vector3(deg_to_rad(18), 0, 0)))
	await _over_it("a wall leaning back by 35 degrees", 5.0, func() -> void: _block(Vector3(0, -6, -5), Vector3(8, 12, 6), Vector3(deg_to_rad(-35), 0, 0)))
	await _over_it("a jutting edge of half a metre", 6.4, func() -> void:
		_block(Vector3(0, 0, -3), Vector3(8, 6, 4))
		_block(Vector3(0, 6, -2.75), Vector3(8, 0.4, 4.5)))
	await _over_it("a wall with a step half way", 7.0, func() -> void:
		_block(Vector3(0, 0, -3), Vector3(8, 4, 4))
		_block(Vector3(0, 4, -3.2), Vector3(8, 3, 4)))
	await _over_it("a bulge", 8.0, func() -> void:
		_block(Vector3(0, 0, -3), Vector3(8, 8, 4))
		_block(Vector3(0, 3, -2.8), Vector3(8, 1.5, 4)))
	await _over_it("the top of a thin wall", 4.0, func() -> void: _block(Vector3(0, 0, -1), Vector3(8, 4, 0.3)))
	await _over_it("a gable", 5.0, func() -> void:
		_block(Vector3(0, 0, -3), Vector3(8, 4, 4))
		_block(Vector3(0, 2.6, -3), Vector3(8, 2.83, 2.83), Vector3(PI / 4, 0, 0)))
	# round a tower: four outer corners
	await _clear()
	_block(Vector3(0, 0, -2), Vector3(3, 20, 3))
	p.warp(YARD + Vector3(0, 0, -0.1))
	Keys.bot_move = Vector2(0, 1)
	await _wait(func() -> bool: return _y() > 2.0, 4.0)
	var seen: Dictionary = {}
	for i in 60 * 14:
		p.cam.yaw = p.rotation.y
		Keys.bot_move = Vector2(1, 0)
		await get_tree().physics_frame
		seen[roundi(p.rotation.y / (PI / 2.0)) % 4] = true
		if not _climbs():
			break
	check("round the corners of a tower", seen.size() >= 4 and _climbs(), "%d sides, %.1f m up, %.1f m gone" % [seen.size(), _y(), p.wall.used])
	# and along a corner that shuts
	await _clear()
	_block(Vector3(0, 0, -2), Vector3(12, 20, 3))
	_block(Vector3(3, 0, 2), Vector3(3, 20, 12))
	p.warp(YARD + Vector3(0, 0, -0.1))
	Keys.bot_move = Vector2(0, 1)
	await _wait(func() -> bool: return _y() > 2.0, 4.0)
	Keys.bot_move = Vector2(1, 0)
	t = await _wait(func() -> bool:
		p.cam.yaw = p.rotation.y
		return p.wall.n.x < -0.9 and p.global_position.z > 1.0, 6.0)
	check("round an inner corner", t > 0.0 and _climbs(), "%.1f s" % t)

	print("what does not hold")
	await _not_on("a wall that hangs over by 30 degrees", func() -> void: _block(Vector3(0, 0, -3), Vector3(8, 6, 4), Vector3(deg_to_rad(30), 0, 0)))
	await _not_on("something that moves", func() -> void: _block(Vector3(0, 0, -2), Vector3(8, 6, 3), Vector3.ZERO, AnimatableBody3D.new()))
	await _not_on("a post thinner than the traveller", func() -> void: _block(Vector3(0, 0, -0.7), Vector3(0.3, 6, 0.3)))
	await _not_on("a person", func() -> void:
		var f := Folk.new()
		f.process_mode = Node.PROCESS_MODE_DISABLED
		w.add_child(f)
		f.global_position = YARD + Vector3(0, 0, -0.6)
		_yard.append(f)
		_block(Vector3(0, 0, -0.75), Vector3(1, 3, 0.6)).reparent(f))
	await _not_on("an animal", func() -> void:
		var f := Figure.new()
		f.process_mode = Node.PROCESS_MODE_DISABLED
		w.add_child(f)
		f.global_position = YARD + Vector3(0, 0, -0.75)
		_yard.append(f)
		_block(Vector3(0, 0, -0.75), Vector3(2, 3, 0.8)).reparent(f))
	await _not_on("what is marked smooth", func() -> void: _block(Vector3(0, 0, -2), Vector3(8, 6, 3)).set_meta("smooth", true))
	var trunk := RID()
	await _clear()
	trunk = PhysicsServer3D.body_create()
	PhysicsServer3D.body_set_mode(trunk, PhysicsServer3D.BODY_MODE_STATIC)
	PhysicsServer3D.body_set_space(trunk, w.get_world_3d().space)
	PhysicsServer3D.body_set_collision_layer(trunk, 2)
	var shape := PhysicsServer3D.cylinder_shape_create()
	PhysicsServer3D.shape_set_data(shape, {radius = 0.4, height = 8.0})
	PhysicsServer3D.body_add_shape(trunk, shape)
	PhysicsServer3D.body_set_state(trunk, PhysicsServer3D.BODY_STATE_TRANSFORM, Transform3D(Basis(), YARD + Vector3(0, 4, -0.8)))
	await _push_at("a trunk")
	PhysicsServer3D.free_rid(trunk)
	PhysicsServer3D.free_rid(shape)
	# past the edge of the world
	await _clear()
	var edge := w.edge
	_block(Vector3(0, 0, -2), Vector3(8, 6, 3))
	w.edge = -5.0
	await _push_at("anything beyond the edge of the world")
	w.edge = edge

	print("water")
	for b in _yard:
		b.queue_free()
	_yard.clear()
	var sea := _open_sea()
	_block(sea - YARD + Vector3(0, -4, -2), Vector3(8, 9, 3))
	Keys.bot_move = Vector2.ZERO
	p.warp(sea + Vector3(0, -0.8, 1.0))
	await seconds(1.0)
	check("swimming", p.mode == Player.Mode.SWIM)
	p.cam.yaw = 0.0
	Keys.bot_move = Vector2(0, 1)
	t = await _wait(_climbs, 3.0)
	check("up a wall out of the water", t >= 0.0, "%.2f s" % t)
	t = await _wait(func() -> bool: return p.is_on_floor() and p.mode == Player.Mode.WALK and p.global_position.y > sea.y + 4.5, 6.0)
	check("to the top", t >= 0.0)
	p.warp(sea + Vector3(0, 2.0, -0.15))
	t = await _wait(_climbs, 1.0)
	Keys.bot_move = Vector2(0, -1)
	await seconds(3.0)
	check("and down into it", t >= 0.0 and p.mode == Player.Mode.SWIM, Player.STATES[p.mode])
	Keys.bot_move = Vector2.ZERO


func _open_sea() -> Vector3:
	for r in range(100, 520, 20):
		for a in 16:
			var q := Vector3(r, 0, 0).rotated(Vector3.UP, a * TAU / 16.0)
			if w.land.y_at(q.x, q.z) < -5.0:
				return Vector3(q.x, w.water_at(q), q.z)
	return Vector3.ZERO


## Builds something and pushes north until the traveller stands on it.
func _over_it(what: String, top: float, build: Callable) -> void:
	await _clear()
	build.call()
	await seconds(0.1)
	p.cam.yaw = 0.0
	Keys.bot_move = Vector2(0, 1)
	var t := await _wait(func() -> bool: return _y() > top - 0.6 and p.is_on_floor() and p.mode == Player.Mode.WALK, 14.0)
	check(what, t >= 0.0, "%.1f s" % t if t >= 0.0 else "stays at %.2v as %s, n %.2v" % [p.global_position - YARD, Player.STATES[p.mode], p.wall.n])


func _not_on(what: String, build: Callable) -> void:
	await _clear()
	build.call()
	await _push_at(what)


func _push_at(what: String) -> void:
	await seconds(0.1)
	p.cam.yaw = 0.0
	Keys.bot_move = Vector2(0, 1)
	var t := await _wait(_climbs, 2.5)
	if t < 0.0:
		await _tap("jump")
		t = await _wait(_climbs, 1.0)
	check(what, t < 0.0)
	Keys.bot_move = Vector2.ZERO
