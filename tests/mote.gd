extends Node
## Tries out the mote worlds. Exit code 1 when something is wrong or an error is heard.
##   godot --headless --path . --fixed-fps 60 res://tests/mote.tscn -- lands 200                 only makes lands and looks them over
##   godot --headless --path . --fixed-fps 60 res://tests/mote.tscn -- play 36 [from] [as=celadon] [shape=bay] [task=rings] [top=air] [twists=wind+giant] [talk=1] [clumsy=1] [keyboard=1] ...
## play: a bot goes from one mote into the next, through every shape, every task and every mood in turn, [from] being the first of the row.
##   godot --headless --path . --fixed-fps 60 res://tests/mote.tscn -- keeps 3 as=isles [clumsy=1] ...   into every keepsake of a big world and so many deep: the very motes one finds there
##   godot --headless --path . --fixed-fps 60 res://tests/mote.tscn -- way [isles]                into a keepsake of a big world, one deeper, and out again
## as: the world the traveller has come to. What else is named stays the same in all of them, see Game.mote.ask in worlds/mote/world.gd.

const Bot := preload("res://tests/bot.gd")
const Mote := preload("res://worlds/mote/world.gd")
const MoteLand := preload("res://worlds/mote/land.gd")
const Moods := preload("res://worlds/mote/moods.gd")
const Ear := preload("res://tests/careless.gd").Ear
const MOST := 420.0                   ## seconds of play one mote may take

var bad := 0
var ear := Ear.new()


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_run.call_deferred()


func _run() -> void:
	OS.add_logger(ear)
	var a := Array(OS.get_cmdline_user_args())
	var what: String = a.pop_front() if a.size() else "lands"
	var n := int(a.pop_front()) if a.size() and str(a[0]).is_valid_int() else 200
	if what == "lands":
		_lands(n)
	elif what == "way":
		await _way(str(a[0]) if a.size() else "isles")
	elif what == "keeps":
		await _keeps(n, a)
	else:
		await _play(n, a)
	if not ear.quiet():
		bad += ear.heard.size()
	print("%d things are wrong" % bad if bad else "all is well")
	get_tree().quit(1 if bad else 0)


func _wrong(line: String) -> void:
	bad += 1
	print("WRONG  ", line)


## ------------------------------------------------------------------ lands

func _lands(n: int) -> void:
	var longest := 0
	var all := 0
	var fewest := {}
	for i in n:
		var shape: String = MoteLand.SHAPES[i % MoteLand.SHAPES.size()]
		var name_of: String = Moods.ALL.keys()[(i * 5 + i / 12) % Moods.ALL.size()]
		var mood: Dictionary = Moods.ALL[name_of]
		var t := Time.get_ticks_msec()
		var land: LandData = MoteLand.new(1000 + i).make(shape, mood, 1.8 if i % 9 == 8 else 1.0)
		t = Time.get_ticks_msec() - t
		all += t
		longest = maxi(longest, t)
		var spots := land.places.keys().filter(func(k: String) -> bool: return k.begins_with("spot_")).size()
		fewest[shape] = mini(fewest.get(shape, 99), spots)
		var why := _look_over(land, mood.around != "land")
		if spots < 10:
			why.append("only %d spots" % spots)
		if why.size():
			_wrong("seed %d, %s, %s: %s" % [1000 + i, shape, name_of, "; ".join(why)])
	print("%d lands, %d ms each, the slowest %d ms; fewest spots %s" % [n, all / n, longest, fewest])


## Everything that is wrong with a land.
func _look_over(land: LandData, wet: bool) -> Array[String]:
	var why: Array[String] = []
	for k: String in land.lines:
		var p: PackedVector3Array = land.lines[k]
		var steep := 0.0
		var low := INF
		for i in range(1, p.size()):
			steep = maxf(steep, absf(p[i].y - p[i - 1].y) / maxf(Vector2(p[i].x - p[i - 1].x, p[i].z - p[i - 1].z).length(), 0.5))
			low = minf(low, p[i].y)
		if steep > 1.15:
			why.append("%s is steep: %.2f" % [k, steep])
		if wet and low < 0.25:
			why.append("%s lies at %.1f" % [k, low])
	var mark: Vector3 = land.places.landmark.p
	for i in 12:
		var q := mark + Vector3.FORWARD.rotated(Vector3.UP, TAU * i / 12.0) * 6.5
		if absf(land.y_at(q.x, q.z) - mark.y) > 1.6:
			why.append("the ground round the landmark is not level")
			break
	var way := Way.new(land, wet)
	way.survey()
	var from: Vector3 = land.places.arrival.p
	for k: String in land.places:
		var to: Vector3 = land.places[k].p
		if Vector2(to.x, to.z).length() > 100.0:
			why.append("%s is too far out" % k)
		if wet and to.y < 0.4:
			why.append("%s lies at %.1f" % [k, to.y])
		if land.normal_at(to.x, to.z, 1.2).y < 0.8:
			why.append("%s slopes" % k)
		if k == "arrival":
			continue
		var p := way.walk(from, to)
		if p.is_empty() or p[-1].distance_to(to) > 2.0:
			why.append("no way to %s" % k)
			continue
		# to the landmark goes the main way, and that is dry, see above: whoever swims across the mouth of a bay does so of their own accord
		for q in p if not k.begins_with("spot_") and k != "landmark" else PackedVector3Array():
			if wet and land.y_at(q.x, q.z) < -0.9:
				why.append("one has to swim to %s" % k)
				break
	return why


## ------------------------------------------------------------------ playing

func _play(n: int, a: Array) -> void:
	var from := int(a.pop_front()) if a.size() and str(a[0]).is_valid_int() else 0
	var fixed := _fixed(a)
	var home := _as(fixed)
	Game.mote = {seed = 100 + from, kind = Mote.Vessel.KINDS[from % 7], depth = 1, keep = "test", home = home, lamp = "", at = [0, 0, 0, 0]}
	Game.mote.ask = _ask(from, fixed)
	var bot := await _begin("mote", fixed)
	for i in range(from, from + n):
		Game.mote.ask = _ask(i + 1, fixed)
		await _through(bot, "%3d" % i)


## The motes that wait in the keepsakes of a big world, n of each.
func _keeps(n: int, a: Array) -> void:
	var fixed := _fixed(a)
	var home := _as(fixed)
	var bot := await _begin(home, fixed)
	var keeps := bot.main.world.find_children("Keep_*", "", false, false).map(func(k: Keepsake) -> Array: return [k.id, k.prop])
	for k: Array in keeps:
		Game.mote = {}
		Game.world = home
		Game.enter_mote(k[0], k[1], [0, 0, 0, 0])
		await bot.main.open("mote")
		for i in n:
			await _through(bot, "%-11s" % k[0])


func _fixed(a: Array) -> Dictionary:
	var fixed := {}
	for s: String in a:
		fixed[s.get_slice("=", 0)] = s.get_slice("=", 1)
	return fixed


func _as(fixed: Dictionary) -> String:
	var home: String = fixed.get("as", "candlestar")
	fixed.erase("as")
	OS.set_environment("WBW_STAY", "1")
	seed(int(fixed.get("luck", 3)))
	fixed.erase("luck")
	Keys.bot = true
	Game.as_if(home)
	return home


func _begin(id: String, fixed: Dictionary) -> Bot:
	var bot := Bot.new()
	bot.main = Main.new()
	bot.main.name = "Main"
	get_tree().root.add_child(bot.main)
	await bot.main.open(id)
	bot.talk = fixed.has("talk")
	bot.clumsy = 0.2 if fixed.has("clumsy") else 0.0
	bot.mouse = not fixed.has("keyboard")
	add_child(bot)
	return bot


## The bot does what there is to do in one mote and goes into the next.
func _through(bot: Bot, name_of: String) -> void:
	var main := bot.main
	var w := main.world as Mote
	var t0 := bot.clock
	var words := "%s  %-9s %-7s %-10s %-11s %2d deep, %s" % [name_of, w.shape, w.task_name, w.mood_name, w.kind, w.depth, " and ".join(w.twists)]
	while is_instance_valid(w) and not w._done and bot.stuck == "" and bot.clock - t0 < MOST:
		await get_tree().physics_frame
	var met: bool = is_instance_valid(w) and w._done
	var secs := bot.clock - t0
	while met and not main.travelling and bot.stuck == "" and bot.clock - t0 < MOST:
		await get_tree().physics_frame
	var out := bot.clock - t0 - secs
	var opening := Time.get_ticks_msec()
	while main.travelling or main.player == null:
		await get_tree().physics_frame
	opening = Time.get_ticks_msec() - opening
	var on := main.world != w
	print("%s  %s after %3.0f s, %3.0f s to the next, which took %.1f s to open" % [words, "done" if met else "NOT DONE", secs, out, opening / 1000.0])
	if not met or not on:
		_wrong(bot.stuck if bot.stuck else "too long")
		print("       ", "\n       ".join(bot.log.slice(-9)))
		bot.stuck = ""
		bot.goal = ""
		await get_tree().create_timer(1.2).timeout      # a light that was just leading up a stair would lay its paper over the next world
		Game.deeper(w.next_kind)
		await main.open("mote")
	bot.log.clear()


## What the mote with this number shall be: over the numbers every shape meets every task.
func _ask(i: int, fixed: Dictionary) -> Dictionary:
	var out := {shape = MoteLand.SHAPES[i % 12], task = Mote.TASKS.keys()[(i + i / 84) % 7], mood = Moods.ALL.keys()[i % Moods.ALL.size()]}
	out.merge(fixed, true)
	if out.has("twists"):
		out.twists = Array(str(out.twists).split("+", false))
	return out


## ------------------------------------------------------------------ in and out

func _way(home: String) -> void:
	OS.set_environment("WBW_STAY", "1")
	seed(3)
	Keys.bot = true
	Game.as_if(home)
	Game.steps.all = true
	var main := Main.new()
	main.name = "Main"
	get_tree().root.add_child(main)
	await main.open(home)
	var some := main.world.lamps.keys().front() as String
	Game.note("lamp", some)
	Game.lamp = some
	var bot := Bot.new()
	bot.main = main
	bot.talk = false
	var keeps := main.world.find_children("Keep_*", "", false, false)
	print("%s has %d keepsakes" % [home, keeps.size()])
	var k: Keepsake = keeps.front()
	var id := k.id
	var stands := k.global_position
	main.player.hold(false)
	var from := stands + Vector3(3.0, 0, 0).rotated(Vector3.UP, k.rotation.y)
	main.player.warp(Vector3(from.x, main.world.land.y_at(from.x, from.z) + 0.3, from.z), 0.0)
	await get_tree().create_timer(1.0).timeout
	add_child(bot)
	bot.set_physics_process(false)
	var t := 0.0
	while not main.travelling and t < 20.0:
		await get_tree().physics_frame
		t += 1.0 / 60.0
		if not main.player or main.player.held:
			continue
		var d := stands - main.player.global_position
		main.player.cam.yaw = atan2(-d.x, -d.z)
		Keys.bot_move = Vector2(0, 0.6) if Vector2(d.x, d.z).length() > 1.5 else Vector2.ZERO
		if main.player.spot == k.spot:
			Input.action_press("use")
			await get_tree().physics_frame
			await get_tree().physics_frame
			Input.action_release("use")
	Keys.bot_move = Vector2.ZERO
	while main.travelling or main.player == null:
		await get_tree().physics_frame
	if main.world.id != "mote":
		_wrong("the keepsake does not open")
		return
	print("inside: ", Game.mote)
	var book: String = JSON.stringify(Game.books[home])
	var riddles := load(Bot.Riddles % "mote")
	bot.set_physics_process(true)
	for turn in 2:
		var w := main.world
		riddles.home = turn == 1
		while main.world == w and bot.stuck == "" and not main.travelling:
			await get_tree().physics_frame
			if turn == 1 and bot.clock > 20.0 and Game.mote.has("seed") and not Game.has_meta("kept"):
				Game.set_meta("kept", true)
				Game.store()
				var kept := Save.read_journey()
				if kept.world != home or kept.lamp != some or kept.books.has("mote"):
					_wrong("a journey closed in here does not open in %s: %s, %s" % [home, kept.world, kept.lamp])
		while main.travelling or main.player == null:
			await get_tree().physics_frame
		if bot.stuck:
			_wrong(bot.stuck)
			return
		print("after the %s: in %s, %s" % ["first" if turn == 0 else "second", main.world.id, Game.mote])
	riddles.home = false
	bot.set_physics_process(false)
	await get_tree().create_timer(1.0).timeout
	if main.world.id != home:
		_wrong("one comes out in " + main.world.id)
	var far := main.player.global_position.distance_to(stands)
	if far > 4.0:
		_wrong("one comes out %.1f m from the keepsake" % far)
	if main.player.held:
		_wrong("one comes out with tied hands")
	if Game.lamp != some or not Game.has("keep", id) or not Game.has("keep", id + "~2"):
		_wrong("the book says %s, lamp %s" % [Game.book("keep"), Game.lamp])
	Game.book("keep").clear()
	Game.books[home].erase("keep")
	if JSON.stringify(Game.books[home]) != book:
		_wrong("the big world has changed: %s, it was %s" % [JSON.stringify(Game.books[home]), book])
	print("out again, %.1f m from the keepsake, at the lamp %s" % [far, Game.lamp])
