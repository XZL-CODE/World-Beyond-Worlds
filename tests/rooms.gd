extends Node
## Can one live in the houses? Goes up to every house of a world, opens each of its doors, walks in, to everything there is to look at, to sit
## or lie on, uses it, and comes out again; and looks whether the land pokes through a floor, whether a text is missing and whether the door
## falls shut once nobody is near. Exit code 1 when something is wrong.
##   godot --headless --path . --fixed-fps 60 res://tests/rooms.tscn -- isles [house]      only: feel    without walking, much faster

const CELL := 0.2
const REACH := 1.5                   ## of the marks, see core/play/room.gd

var world: World
var who: Player
var bad := 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_run.call_deferred()


func _run() -> void:
	var a := OS.get_cmdline_user_args()
	OS.set_environment("WBW_STAY", "1")
	Keys.bot = true
	Game.as_if(a[0])
	Game.light = -100000                          # what lies on the way is picked up, and the page with the gifts would stop everything
	if a[0] == "clockmoon":
		Game.note("story", "clockmoon.door")       # the ice before one of the doors is the story's business
	var main := Main.new()
	main.name = "Main"
	get_tree().root.add_child(main)
	await main.open(a[0])
	world = main.world
	who = main.player
	var walks := not a.has("feel")
	var seen := {}
	for id: String in world.rooms:
		var r: Room = world.rooms[id]
		var kind := String(r.house.name).rstrip("0123456789@")
		if a.size() > 1 and a[1] != "feel" and not id.begins_with(a[1]):
			continue
		await _visit(id, r, walks and not seen.has(kind))
		seen[kind] = true
	print("%s: %d houses, %d things wrong. FINISHED" % [a[0], world.rooms.size(), bad])
	get_tree().quit(1 if bad else 0)


func _wrong(what: String) -> void:
	bad += 1
	print("WRONG ", what)


func _visit(id: String, r: Room, walks: bool) -> void:
	world.player.hold(false)
	var kind := r.house.data.resource_path.get_file().get_basename()
	for m: String in r.spots:
		if m.begins_with("look") and (r.spots[m] as Spot).on_use.get_method() == "_look" and not Text.has("home.%s.%s" % [kind, m.get_slice("_", 1)]):
			_wrong("%s: no text for %s" % [id, m])
	if not Text.has("home.%s.name" % kind):
		_wrong(id + ": has no name")
	who.warp(r.global_position + Vector3(0, 30, 0))          # near enough for its people and things to be awake
	await _frames(3)
	for d in r.doors:
		if d.open:
			r._turn(d, false)
	var way_in: Array = []
	for i in maxi(r.doors.size(), 1):
		var gate := _gate(r, i)
		if gate.is_empty():
			_wrong("%s: no way up to door %d" % [id, i + 1])
			continue
		way_in = gate if way_in.is_empty() else way_in
		if r.doors.size():
			who.warp(gate[0], atan2(gate[0].x - gate[1].x, gate[0].z - gate[1].z))
			await _frames(20)
			var s := Spot.best(who.global_position, who.facing())
			if s != r.doors[i].spot:
				_wrong("%s: in front of door %d one is asked: %s" % [id, i + 1, s.label if s else "nothing"])
			if _step(gate[0], gate[1] - gate[0], 3.0).distance_to(gate[0]) > 2.4:
				_wrong("%s: door %d does not keep anybody out" % [id, i + 1])
			if not r.contains(r.doors[i].spot.global_position + (gate[1] - r.doors[i].spot.global_position).normalized() * 0.4 + Vector3.UP * 0.7):
				_wrong("%s: right behind the shut door %d one is not taken to be inside, and the room is gone" % [id, i + 1])
			r._turn(r.doors[i], true)
			await _frames(70)
	if way_in.is_empty():
		return
	var from: Vector3 = way_in[0]
	var cells := _flood(r, from)
	if OS.has_environment("MAP"):
		_draw(r, cells)
	var inside := 0
	var low := INF
	for c: Vector3i in cells:
		var p: Vector3 = cells[c][0]
		if r.contains(p + Vector3.UP * 0.7):
			inside += 1
			if r.covers(p.x, p.z):               # not the step in the door
				low = minf(low, p.y)
	if inside * CELL * CELL < 2.0:
		_wrong("%s: only %.1f square metres of it can be walked" % [id, inside * CELL * CELL])
	var bump := _bump(r) - low
	if bump > -0.02:
		_wrong("%s: the land comes %.2f m through the floor" % [id, bump])
	var told := []
	for m: String in r.spots:
		var s: Spot = r.spots[m]
		var best := Vector3i.MAX
		var close := INF
		for c: Vector3i in cells:
			var p: Vector3 = cells[c][0]
			var d := Vector2(p.x - s.global_position.x, p.z - s.global_position.z).length() + maxf(0.0, absf(p.y - s.global_position.y) - 0.6)
			if d < close and r.contains(p + Vector3.UP * 0.7):
				close = d
				best = c
		if close > REACH - 0.25:
			_wrong("%s: %s is %.1f m from where one can stand" % [id, m, close])
			continue
		told.append(m)
		if walks:
			who.warp(from, 0.0)
			await _frames(5)
			await _walk(_path(cells, best), "%s, to %s" % [id, m])
			if Room.within != r:
				_wrong("%s: at %s one is not taken to be inside" % [id, m])
			var offered := Spot.best(who.global_position, (s.global_position - who.global_position) * Vector3(1, 0, 1).normalized())
			if offered == null:
				_wrong("%s: at %s nothing is offered" % [id, m])
			if m.begins_with("seat") or m.begins_with("bed"):
				s.use()
				await _frames(60)
				if who.global_position.distance_to(s.global_position) > 0.3:
					_wrong("%s: %s does not hold anybody" % [id, m])
				Keys.bot_move = Vector2(0, 1)
				await _frames(6)
				Keys.bot_move = Vector2.ZERO
				await _frames(30)
				if who.held or not r.contains(who.global_position + Vector3.UP * 0.7):
					_wrong("%s: nobody gets up from %s" % [id, m])
				s.use()
				await _frames(60)
				Input.action_press("use")
				await _frames(3)
				Input.action_release("use")
				await _frames(20)
				if who.held or s.busy:
					_wrong("%s: whoever gets up from %s with the key that sat them down sits down again" % [id, m])
	if r.spots.size() < 2:
		_wrong("%s: %d things to do in there" % [id, r.spots.size()])
	who.warp(r.global_position + Vector3(60, 60, 0))
	await _frames(150)
	for d in r.doors:
		if d.open or d.far > 0.0:
			_wrong(id + ": a door stays open")
	if r.doors.size() and r.inner.visible:
		_wrong(id + ": the room is drawn behind a shut door")
	print("%s: %.1f square metres, land %.2f m below the floor, %s" % [id, inside * CELL * CELL, -bump, ", ".join(told)])


## A place outside in front of a door, and one behind it.
func _gate(r: Room, i: int) -> Array:
	var at := r.doors[i].spot.global_position if r.doors.size() else r.to_global(Vector3(0, 0.6, r.inner.data.bounds.position.z))
	for k in 24:
		var dir := Vector3.FORWARD.rotated(Vector3.UP, r.global_rotation.y + [1, -1][k % 2] * int((k + 1) / 2.0) * TAU / 24)
		var out := at + dir * 1.25
		var into := at - dir * 1.0
		if r.contains(out + Vector3.UP * 0.7) or not r.contains(into + Vector3.UP * 0.7):
			continue
		out.y = maxf(at.y + 0.5, world.land.y_at(out.x, out.z) + 0.1)
		out = who._feet._go(out, Vector3.DOWN * 2.5)
		if absf(out.y - at.y) < 1.6:
			return [out, into]
	return []


## A step: straight on, or up a little and on, and down.
func _step(from: Vector3, way: Vector3, far := CELL) -> Vector3:
	var on := from
	way = (way * Vector3(1, 0, 1)).normalized() * far
	for up: float in [0.03, 0.2, 0.45]:
		on = who._feet._go(who._feet._go(from, Vector3.UP * up), way)
		if Vector2(on.x - from.x, on.z - from.z).length() > far * 0.9:
			break
	return who._feet._go(on, Vector3.DOWN * (on.y - from.y + 0.5))


## Every place one can walk to from here, within the house and close to it.
func _flood(r: Room, from: Vector3) -> Dictionary:
	var first := Vector3i(0, roundi(from.y / 0.7), 0)
	var out := {first: [from, Vector3i.MAX]}
	var row: Array[Vector3i] = [first]
	var box := (r.global_transform * r.inner.data.bounds).grow(2.0)
	while row.size():
		var c: Vector3i = row.pop_front()
		var p: Vector3 = out[c][0]
		for d: Vector3 in [Vector3.RIGHT, Vector3.LEFT, Vector3.FORWARD, Vector3.BACK]:
			var q := _step(p, d)
			if Vector2(q.x - p.x, q.z - p.z).length() < CELL * 0.9 or q.y < p.y - 0.45 - 0.04 or not box.has_point(q) or not _firm(q):
				continue
			var k := Vector3i(c.x + int(d.x), roundi(q.y / 0.7), c.z + int(d.z))
			if not out.has(k):
				out[k] = [q, c]
				row.append(k)
	return out


## Nobody is expected to walk along the top of a railing.
func _firm(p: Vector3) -> bool:
	for d: Vector3 in [Vector3.RIGHT, Vector3.LEFT, Vector3.FORWARD, Vector3.BACK]:
		var q := p + d * 0.2
		if who._feet.cast(q + Vector3.UP * 0.4, q + Vector3.DOWN * 0.4).is_empty():
			return false
	return true


func _path(cells: Dictionary, to: Vector3i) -> PackedVector3Array:
	var out := PackedVector3Array()
	while to != Vector3i.MAX:
		out.append(cells[to][0])
		to = cells[to][1]
	out.reverse()
	return out


func _walk(path: PackedVector3Array, what: String) -> void:
	var i := 0
	var n := 0
	while i < path.size() and n < path.size() * 10 + 120:
		for j in range(mini(i + 3, path.size() - 1), i, -1):
			if Vector2(path[j].x - who.global_position.x, path[j].z - who.global_position.z).length() < 0.35:
				i = j
				break
		var d := path[i] - who.global_position
		if Vector2(d.x, d.z).length() < 0.12:
			i += 1
			continue
		d.y = 0.0
		var v := d.normalized().rotated(Vector3.UP, -who.cam.yaw) * clampf(d.length() * 3.0, 0.35, 0.7)
		Keys.bot_move = Vector2(v.x, -v.z)
		await get_tree().physics_frame
		n += 1
	Keys.bot_move = Vector2.ZERO
	if i < path.size():
		var by := []
		for k in who.get_slide_collision_count():
			var c := who.get_slide_collision(k)
			by.append("%s %.2v" % [c.get_collider().get_parent().name, c.get_normal()])
		print("  wants to %.2v, is at %.2v, touches %s" % [r_local(path[i]), r_local(who.global_position), by])
		_wrong("%s: stuck at %.1f %.1f %.1f, %d of %d steps" % [what, who.global_position.x, who.global_position.y, who.global_position.z, i, path.size()])
	await _frames(12)


func r_local(p: Vector3) -> Vector3:
	return Room.within.to_local(p) if Room.within else p


## The highest place of the land under its roof.
func _bump(r: Room) -> float:
	var out := -INF
	var b := r.global_transform * r.inner.data.bounds
	for i in 61:
		for j in 61:
			var x := b.position.x + b.size.x * i / 60.0
			var z := b.position.z + b.size.z * j / 60.0
			if r.covers(x, z):
				out = maxf(out, world.land.y_at(x, z))
	return out


func _frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


## MAP=1: a plan of what can be walked, the front of the house below: the height of the floor in half metres, x where nobody gets.
func _draw(r: Room, cells: Dictionary) -> void:
	var plan := {}
	for c: Vector3i in cells:
		var q := r.to_local(cells[c][0])
		var k := Vector2i(roundi(-q.x / CELL), roundi(-q.z / CELL))
		plan[k] = maxi(plan.get(k, -99), int(q.y * 2.0))
	var b := r.inner.data.bounds
	for j in range(int(-b.end.z / CELL) - 3, int(-b.position.z / CELL) + 9):
		var row := ""
		for i in range(int(-b.end.x / CELL) - 3, int(-b.position.x / CELL) + 4):
			var k := Vector2i(i, j)
			var mark := ""
			for m: String in r.spots:
				var q: Vector3 = r.spots[m].position
				if Vector2i(roundi(-q.x / CELL), roundi(-q.z / CELL)) == k:
					mark = m.left(1).to_upper()
			row += mark if mark else String.num_int64(clampi(plan[k], 0, 35), 36) if plan.has(k) else "x" if r.contains(r.to_global(Vector3(-i * CELL, b.position.y + 1.2, -j * CELL))) else " "
		print(row)
