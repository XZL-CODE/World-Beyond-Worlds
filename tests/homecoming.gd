extends Node
## The very end: out of the last world onto the first jetty, and on into the next round. Played by itself.
##   godot --headless --path . --fixed-fps 60 res://tests/homecoming.tscn -- [picture-folder second second ...]

const Snap := preload("res://tools/snap.gd")
const Ear := preload("res://tests/careless.gd").Ear
var ear := Ear.new()
var clock := 0.0
var _oil := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_run.call_deferred()


func _run() -> void:
	OS.add_logger(ear)
	var a := Array(OS.get_cmdline_user_args())
	var out: String = a.pop_front() if a.size() else ""
	OS.set_environment("WBW_STAY", "1")
	Keys.bot = true
	Game.fresh()
	Game.learn("glide")
	Game.take("oil")
	Game.world = "candlestar"
	var main := Main.new()
	main.name = "Main"
	get_tree().root.add_child(main)
	if out != "":
		Snap.blind(get_tree())
	main.ascend("isles", ["story.home.1", "story.home.2"] as Array[String])
	var said := ""
	while Game.cycle < 2 or main.travelling or main.player == null or main.world.get("_home") or main.player.held:
		await get_tree().process_frame
		clock += get_process_delta_time()
		var p := main.player
		if p and not p.held:
			var g: String = Ui.hud.get("_goal_key") if Ui.hud.get("_goal_key") else ""
			if g == "isles.goal.oil" and int(clock * 2.0) % 4 == 0 and not Ui.speech.busy():
				_oil = true
				p.warp(main.world.people.deng.global_position + Vector3(0.9, 0.3, 0.9), 0.0)
			if g == "isles.goal.oil" or Ui.speech.busy():
				await _tap("use")
			var spots := get_tree().get_nodes_in_group("spots")
			for n in main.world.get_children():
				if n is Spot and n.enabled and n.label in ["ui.use.take", "ui.use.put"] and int(clock * 2.0) % 6 == 0:
					p.warp(n.global_position + Vector3(0.6, 0.6, 0.4))
					Input.action_press("use")
					await get_tree().process_frame
					await get_tree().process_frame
					Input.action_release("use")
					if said != n.label:
						said = n.label
						print("%.1f s: %s" % [clock, n.label])
					break
		elif Ui.speech.busy():
			await _tap("use")
		if a.size() and clock >= float(a[0]):
			var s: String = a.pop_front()
			(await Snap.take(get_tree())).save_png("%s/h_%s.png" % [out, s])
			print("picture at %s s" % s)
		if clock > 400.0:
			print("NOT OVER after 400 s")
			get_tree().quit(1)
			return
	print("%.1f s: round %d has begun in %s" % [clock, Game.cycle, main.world.id])
	print("the oil has been given back" if _oil and not Game.bag.has("oil") else "WRONG: nobody gave the oil back")
	get_tree().quit(0 if ear.quiet() and _oil and not Game.bag.has("oil") else 1)


func _tap(key: String) -> void:
	Input.action_press(key)
	for i in 3:
		await get_tree().process_frame
	Input.action_release(key)
	for i in 6:
		await get_tree().process_frame
