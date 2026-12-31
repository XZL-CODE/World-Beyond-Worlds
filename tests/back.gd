extends Node
## Somebody who has just been carried into a new world turns round at once, before anything was done there, and goes back by the map.
## The world outside must still be on the map then, also after the game was closed, and also for a journey saved before this was so.
##   godot --headless --path . --fixed-fps 60 res://tests/back.tscn -- [celadon ...]       the worlds to go back to; all five without a name

const Bot := preload("res://tests/bot.gd")
const Ear := preload("res://tests/careless.gd").Ear
const GOALS := 2                      ## so many things to do must go well in the world outside afterwards

var main: Main
var ear := Ear.new()
var wrong := 0
var met := 0
var _ready_there := ""                 ## the world the nest shows when the map is opened


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_run.call_deferred()


func _run() -> void:
	OS.add_logger(ear)
	OS.set_environment("WBW_STAY", "1")
	Keys.bot = true
	main = Main.new()
	main.name = "Main"
	get_tree().root.add_child(main)
	var some := Array(OS.get_cmdline_user_args())
	for i in Game.WORLDS.size() - 1:
		if some.is_empty() or some.has(Game.WORLDS[i]):
			await _turn_round(Game.WORLDS[i], Game.WORLDS[i + 1])
	print("%s" % ["the way on is always there. FINISHED" if wrong == 0 and ear.quiet() else "%d things are WRONG" % wrong])
	Main.leave(get_tree(), 0 if wrong == 0 and ear.quiet() else 1)


func check(what: String, good: bool) -> void:
	print("  %s  %s" % ["ok   " if good else "WRONG", what])
	if not good:
		wrong += 1


func _still() -> void:
	for i in 60 * 90:
		await get_tree().physics_frame
		if not main.travelling and main.player and not main.player.held and main.world.is_raised and i > 30:
			return


func _turn_round(id: String, outside: String) -> void:
	print(id, " and the world outside, ", outside)
	Game.as_if(outside)
	Game.books.erase(outside)
	Game.books[id].warden.erase("rode")
	Game.world = id
	Game.steps.all = true
	Game.waiting = 0
	await main.open(id)
	check("before the last journey nobody knows of it", not await _offered(outside))
	main.ascend(outside)
	await _still()
	check("carried out", Game.world == outside)
	await _go(id)
	check("and back at once", Game.world == id)
	check("all is done here", main.world.current_goal().get("text") == "story.goal.out")
	check("the world outside is on the map", await _offered(outside))
	check("and lies ready there", _ready_there == outside)
	Game.store()                                   # closed and opened again
	Game.recall()
	check("also after the game was closed", await _offered(outside))
	Game.rests.erase(outside)                      # and as earlier versions wrote it down
	Game.books.erase(outside)
	check("also in an old journey", await _offered(outside))
	await _go(outside)
	check("one gets there", Game.world == outside)
	var bot := Bot.new()
	bot.main = main
	met = 0
	bot.goal_met.connect(func(_text: String, _secs: float) -> void: met += 1)
	add_child(bot)
	while met < GOALS and bot.stuck == "" and bot.clock < 600.0:
		await get_tree().physics_frame
	check("and the story begins there", met >= GOALS)
	for k: String in bot._keys.keys():
		Input.action_release(k)
	bot.queue_free()
	Keys.bot_move = Vector2.ZERO
	while main.player.held:
		await get_tree().physics_frame
	await get_tree().physics_frame


## Opens the map, as soon as whoever welcomes the traveller has finished.
func _map() -> void:
	for i in 60 * 60:
		Ui.open("map")
		if Ui.page:
			break
		if Ui.speech.busy():
			Input.action_press("use")
			await get_tree().process_frame
			Input.action_release("use")
		await get_tree().process_frame
	await get_tree().process_frame


## The nest as it is drawn: can this world be chosen?
func _offered(id: String) -> bool:
	await _map()
	var i := Game.WORLDS.find(id)
	_ready_there = Game.WORLDS[Ui.page._which]
	var good: bool = Ui.page._names[i].live and Ui.page._names[i].visible
	Ui.close()
	await get_tree().process_frame
	return good


## By the map, as a player goes: the page, the nest, the world, and the key.
func _go(id: String) -> void:
	await _map()
	if not Ui.page._on_nest:
		Ui.page.turn(1)
	Ui.page._look_at(Game.WORLDS.find(id))
	Ui.page.accept()
	await _still()
