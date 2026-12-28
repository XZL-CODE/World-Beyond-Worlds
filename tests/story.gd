extends Node
## Plays a world from its beginning with the bot and says how long each goal took. Exit code 1 when it gets stuck.
##   godot --headless --path . --fixed-fps 60 res://tests/story.tscn -- isles [most minutes] [opening] ["do:expression" ...]

const Bot := preload("res://tests/bot.gd")


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	var a := Array(OS.get_cmdline_user_args())
	var id: String = a.pop_front() if a.size() else "isles"
	var most := float(a.pop_front()) * 60.0 if a.size() and str(a[0]).is_valid_float() else 1500.0
	OS.set_environment("WBW_STAY", "1")
	seed(3)
	Keys.bot = true
	Game.fresh()
	var main := Main.new()
	main.name = "Main"
	get_tree().root.add_child(main)
	await main.open(id)
	for o: String in a:
		if o.begins_with("do:"):
			var e := Expression.new()
			if e.parse(o.substr(3), ["world", "player", "game"]) == OK:
				e.execute([main.world, main.player, Game], main.world)
	var bot := Bot.new()
	bot.main = main
	add_child(bot)
	var t0 := Time.get_ticks_msec()
	while bot.clock < most and bot.stuck == "" and is_instance_valid(main.world) and main.world.id == id:
		await get_tree().physics_frame
	var over: bool = bot.stuck == "" and bot.clock < most and bot.clock > 1.0
	print("%s: %s after %.1f minutes of play (%.0f s real). level %d, light %d, glimmers %d, lamps %d, beacons %d" % [id, "finished" if over else "NOT FINISHED at " + bot.goal,
		bot.clock / 60.0, (Time.get_ticks_msec() - t0) / 1000.0, Game.level, Game.light, Game.count("glimmer"), Game.count("lamp"), Game.count("beacon")])
	get_tree().quit(0 if over else 1)
