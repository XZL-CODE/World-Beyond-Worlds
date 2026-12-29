extends Node
## The whole ring in one go: from the first jetty through all six worlds, home again and into the second round, played by the bot without
## ever closing the game. Says how long each world took and what is left in memory. Exit code 1 when it gets stuck or an error is heard.
##   godot --headless --path . --fixed-fps 60 res://tests/ring.tscn -- [first world] [most minutes of play]

const Bot := preload("res://tests/bot.gd")
const Ear := preload("res://tests/careless.gd").Ear

var main: Main
var bot: Bot
var ear := Ear.new()


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_run.call_deferred()


func _run() -> void:
	OS.add_logger(ear)
	var a := Array(OS.get_cmdline_user_args())
	var id: String = a.pop_front() if a.size() and a[0] in Game.WORLDS else "isles"
	var most := float(a.pop_front()) * 60.0 if a.size() else 9000.0
	OS.set_environment("WBW_STAY", "1")
	seed(5)
	Keys.bot = true
	Game.as_if(id)
	main = Main.new()
	main.name = "Main"
	get_tree().root.add_child(main)
	await main.open(id)
	bot = Bot.new()
	bot.main = main
	add_child(bot)
	var t0 := Time.get_ticks_msec()
	var began := 0.0
	_tell(id, 0.0, t0)
	while bot.clock < most and bot.stuck == "" and not (Game.cycle > 1 and Game.count("beacon", "isles") > 0):
		await get_tree().physics_frame
		if main.travelling or main.world == null or not is_instance_valid(main.world) or main.player == null:
			continue
		if main.world.id != id and main.world.id != "mote":
			_tell("%s is done" % id, bot.clock - began, t0)
			id = main.world.id
			began = bot.clock
			bot._calm = 0.0          # the scenes between two worlds are long, and nobody is lost in them
		if Game.cycle > 1 and main.world.get("_home") and not main.player.held:
			await _hands_at_home()
	var over: bool = Game.cycle > 1 and Game.count("beacon", "isles") > 0
	_tell("the ring has closed and the second round runs" if over else "NOT FINISHED in %s at %s" % [id, bot.goal], bot.clock - began, t0)
	get_tree().quit(0 if ear.quiet() and over else 1)


## The last morning has no goal on the screen: take what can be taken, and put it where it belongs.
func _hands_at_home() -> void:
	for n in main.world.get_children():
		if n is Spot and n.enabled and n.label in ["ui.use.take", "ui.use.put"]:
			main.player.warp(n.global_position + Vector3(0.6, 0.6, 0.4))
			bot.press("use", 0.05, 1.0)
			break
	await get_tree().create_timer(0.5).timeout


func _tell(what: String, secs: float, t0: int) -> void:
	var of := func(m: Performance.Monitor) -> float: return Performance.get_monitor(m)
	print("== %s: %.1f minutes of play, %.0f s since the start. level %d, round %d, memory %.0f MB, objects %d, nodes %d, orphans %d, resources %d" % [what, secs / 60.0, (Time.get_ticks_msec() - t0) / 1000.0,
		Game.level, Game.cycle, of.call(Performance.MEMORY_STATIC) / 1048576.0, of.call(Performance.OBJECT_COUNT), of.call(Performance.OBJECT_NODE_COUNT), of.call(Performance.OBJECT_ORPHAN_NODE_COUNT), of.call(Performance.OBJECT_RESOURCE_COUNT)])
