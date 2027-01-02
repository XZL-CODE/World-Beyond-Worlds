extends Node
## Plays a world from its beginning with the bot and says how long each goal took. Exit code 1 when it gets stuck or the engine
## has reported an error.
##   godot --headless --path . --fixed-fps 60 res://tests/story.tscn -- isles [most minutes] [again] [round2] [clumsy] [keyboard] [seed7] ["do:expression" ...]
##     ["after:8:expression" ...]
## again: every now and then the game is closed and opened again, as people do; everything must be as it was.
## Never twice at the same goal: someone who always leaves in the middle of a climb never gets up.
## round2: the second time round the ring, with all that has been learned, and nothing done yet in this world.
## clumsy: with the hands of a person instead of a machine, see bot.gd. keyboard: and without a mouse. seed7: another roll of the dice.
## do: before the first step is taken. after: when the bot has played for so many seconds, to put it into a corner and see it get out.

const Bot := preload("res://tests/bot.gd")
const Ear := preload("res://tests/careless.gd").Ear

var main: Main
var bot: Bot
var ear := Ear.new()
var met := 0
var left_at := {}                     ## goals at which the game was closed


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_run.call_deferred()


func _run() -> void:
	OS.add_logger(ear)
	var a := Array(OS.get_cmdline_user_args())
	var id: String = a.pop_front() if a.size() else "isles"
	var most := float(a.pop_front()) * 60.0 if a.size() and str(a[0]).is_valid_float() else 1500.0
	OS.set_environment("WBW_STAY", "1")
	seed(3)
	for o: String in a:
		if o.begins_with("seed"):
			seed(int(o.trim_prefix("seed")))
	Keys.bot = true
	Game.as_if(id)
	if a.has("round2"):
		Game.as_if("candlestar")
		Game.abilities.fly = true
		Game.level = 36
		Game.next_round()
		Game.world = id
	main = Main.new()
	main.name = "Main"
	get_tree().root.add_child(main)
	await main.open(id)
	for o: String in a:
		if o.begins_with("do:"):
			_do(o.substr(3))
	bot = Bot.new()
	bot.main = main
	bot.clumsy = 0.2 if a.has("clumsy") or a.has("keyboard") else 0.0
	bot.mouse = not a.has("keyboard")
	add_child(bot)
	if a.has("again"):
		bot.goal_met.connect(func(_text: String, _secs: float) -> void: met += 1)
	var t0 := Time.get_ticks_msec()
	var later := a.filter(func(o: String) -> bool: return o.begins_with("after:"))
	while bot.clock < most and bot.stuck == "" and (main.travelling or is_instance_valid(main.world) and main.world.id in [id, "mote"]):     # a world in a bottle belongs to it
		await get_tree().physics_frame
		if later.size() and bot.clock > float(later[0].get_slice(":", 1)):
			_do(str(later.pop_front()).split(":", true, 2)[2])
		if met >= 3 and Game.mote.is_empty() and not left_at.has(bot.goal) and not main.travelling and main.player and not main.player.held and not Ui.speech.busy() and Ui.page == null and Game.count("beacon") < 3:
			met = 0
			left_at[bot.goal] = true
			await _again(id)
	var over: bool = bot.stuck == "" and bot.clock < most and bot.clock > 1.0
	print("%s: %s after %.1f minutes of play (%.0f s real). level %d, light %d, glimmers %d, lamps %d, beacons %d" % [id, "finished" if over else "NOT FINISHED at " + bot.goal,
		bot.clock / 60.0, (Time.get_ticks_msec() - t0) / 1000.0, Game.level, Game.light, Game.count("glimmer"), Game.count("lamp"), Game.count("beacon")])
	if Prop.missing:
		print("models that do not exist yet: ", ", ".join(Prop.missing.keys()))
	get_tree().quit(0 if ear.quiet() and over else 1)


func _do(what: String) -> void:
	var e := Expression.new()
	if e.parse(what, ["world", "player", "game"]) == OK:
		e.execute([main.world, main.player, Game], main.world)


## Out and in again, with nothing but what the journey remembers.
func _again(id: String) -> void:
	bot.say("--- the game is closed and opened again")
	bot.set_physics_process(false)
	for k: String in bot._keys.keys():
		Input.action_release(k)
	bot._keys.clear()
	for k: Array in bot._late_keys:      # what slow hands were about to press
		Input.action_release(k[1])
	bot._late_keys.clear()
	bot._riddle_of = ""
	var kept := {}
	for k in Game.KEPT:
		kept[k] = Game.get(k)
	kept = JSON.parse_string(JSON.stringify(kept))
	Game.fresh()
	for k in Game.KEPT:
		Game.set(k, int(kept[k]) if Game.get(k) is int else kept[k])
	await main.open(id)
	await get_tree().create_timer(0.5).timeout
	bot.set_physics_process(true)
