extends Node
## Tries out the mote worlds. Exit code 1 when something is wrong.
##   godot --headless --path . --fixed-fps 60 res://tests/mote.tscn -- lands 200                 only makes lands and looks them over
##   godot --headless --path . --fixed-fps 60 res://tests/mote.tscn -- play 36 [from] [as=celadon] [shape=bay] [task=rings] [top=air] [talk=1] ...
## play: a bot goes from one mote into the next, through every shape, every task and every mood in turn, [from] being the first of the row.
## as: the world the traveller has come to. What else is named stays the same in all of them, see Game.mote.ask in worlds/mote/world.gd.

const Bot := preload("res://tests/bot.gd")
const Mote := preload("res://worlds/mote/world.gd")
const MoteLand := preload("res://worlds/mote/land.gd")
const Moods := preload("res://worlds/mote/moods.gd")
const MOST := 420.0                   ## seconds of play one mote may take

var bad := 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_run.call_deferred()


func _run() -> void:
	var a := Array(OS.get_cmdline_user_args())
	var what: String = a.pop_front() if a.size() else "lands"
	var n := int(a.pop_front()) if a.size() else 200
	if what == "lands":
		_lands(n)
	else:
		await _play(n, a)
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
		if steep > 0.9:
			why.append("%s is steep: %.2f" % [k, steep])
		if wet and low < 0.25:
			why.append("%s lies at %.1f" % [k, low])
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
		for q in p if not k.begins_with("spot_") else PackedVector3Array():
			if wet and land.y_at(q.x, q.z) < -0.9:
				why.append("one has to swim to %s" % k)
				break
	return why


## ------------------------------------------------------------------ playing

func _play(n: int, a: Array) -> void:
	var from := int(a.pop_front()) if a.size() and str(a[0]).is_valid_int() else 0
	var fixed := {}
	for s: String in a:
		fixed[s.get_slice("=", 0)] = s.get_slice("=", 1)
	var home: String = fixed.get("as", "candlestar")
	fixed.erase("as")
	OS.set_environment("WBW_STAY", "1")
	seed(3)
	Keys.bot = true
	Game.as_if(home)
	Game.mote = {seed = 100 + from, kind = Mote.Vessel.KINDS[from % 7], depth = 1, keep = "test", home = home, lamp = "", at = [0, 0, 0, 0]}
	Game.mote.ask = _ask(from, fixed)
	var main := Main.new()
	main.name = "Main"
	get_tree().root.add_child(main)
	await main.open("mote")
	var bot := Bot.new()
	bot.main = main
	bot.talk = fixed.has("talk")
	add_child(bot)
	for i in range(from, from + n):
		var w := main.world as Mote
		var t0 := bot.clock
		var words := "%3d  %-9s %-7s %-10s %-11s %2d deep, %s" % [i, w.shape, w.task_name, w.mood_name, w.kind, w.depth, " and ".join(w.twists)]
		Game.mote.ask = _ask(i + 1, fixed)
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
			print("       ", "\n       ".join(bot.log.slice(-3)))
			bot.stuck = ""
			bot.goal = ""
			Game.deeper(w.next_kind)
			await main.open("mote")
		bot.log.clear()


## What the mote with this number shall be: over the numbers every shape meets every task.
func _ask(i: int, fixed: Dictionary) -> Dictionary:
	var out := {shape = MoteLand.SHAPES[i % 12], task = Mote.TASKS.keys()[(i + i / 84) % 7], mood = Moods.ALL.keys()[i % Moods.ALL.size()]}
	out.merge(fixed, true)
	return out
