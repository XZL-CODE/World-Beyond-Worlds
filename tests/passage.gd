extends Node
## From the last beacon of a world up into the next one: everything after the warden wakes, played by itself.
##   godot --headless --path . --fixed-fps 60 res://tests/passage.tscn -- isles [picture-folder second second ...]
## With a folder and seconds (counted from climbing on) it takes pictures; without a screen it only checks that one arrives and that nothing goes wrong on the way.

const Snap := preload("res://tools/snap.gd")
const Ear := preload("res://tests/careless.gd").Ear
var ear := Ear.new()
var clock := 0.0
var riding := -1.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_run.call_deferred()


func _run() -> void:
	OS.add_logger(ear)
	var a := Array(OS.get_cmdline_user_args())
	var id: String = a.pop_front() if a.size() else "isles"
	var out: String = a.pop_front() if a.size() else ""
	OS.set_environment("WBW_STAY", "1")
	Keys.bot = true
	Game.as_if(id)
	var main := Main.new()
	main.name = "Main"
	get_tree().root.add_child(main)
	if out != "":
		Snap.blind(get_tree())
	await main.open(id)
	var w := main.world
	Game.steps.all = true
	Game.learn(Game.ABILITIES[Game.WORLDS.find(id)])
	for l: String in w.lamps:
		w.lamps[l].kindle(true)
		Game.note("lamp", l, Vector3.INF, 0)
	Game.note("story", "whale", Vector3.INF, 0)
	Game.note("story", "warden", Vector3.INF, 0)
	Game.waiting = 0
	for who: String in w.people:           # nobody leaves while somebody still waits for help
		Game.note("folk", who, Vector3.INF, 0)
	for b: String in w.beacons:
		w.beacons[b].kindle(true)
		Game.note("beacon", b, Vector3.INF, 0)
	Game.waiting = 0
	var from := w.id
	var since := 0.0
	var told := ""
	while main.world == null or main.world.id == from or main.travelling or main.player == null or main.player.held:
		await get_tree().process_frame
		clock += get_process_delta_time()
		if main.world == w and is_instance_valid(w) and riding < 0.0:
			if Ui.speech.open:                 # somebody gives one a note: read on
				Input.action_press("use")
				await get_tree().process_frame
				Input.action_release("use")
			var whale := w.great
			if whale and whale.get("lying"):
				if told == "":
					told = "lies there"
					print("%.1f s: the warden waits" % clock)
				main.player.warp(whale.seat.global_position + Vector3.UP * 0.4)
				Input.action_press("use")
				await get_tree().process_frame
				Input.action_release("use")
			if main.player.mode == Player.Mode.RIDE:
				riding = clock
				print("%.1f s: riding" % clock)
		elif riding >= 0.0 and a.size() and clock - riding >= float(a[0]):
			var s: String = a.pop_front()
			(await Snap.take(get_tree())).save_png("%s/p_%s.png" % [out, s])
			print("%s s: %s, world %s, camera at %s" % [s, "picture taken", main.world.id if main.world else "none", get_viewport().get_camera_3d().global_position if get_viewport().get_camera_3d() else Vector3.INF])
		since += get_process_delta_time()
		if since > 5.0 and riding >= 0.0 and out == "":
			since = 0.0
			if is_instance_valid(main.world) and main.world == w:
				print("%.0f s after climbing on: at %s" % [clock - riding, w.great.global_position.round()])
		if clock > 400.0:
			print("NOT ARRIVED after 400 s, still in ", main.world.id if main.world else "nothing")
			get_tree().quit(1)
			return
	print("%.1f s: arrived in %s, %.1f s after climbing on" % [clock, main.world.id, clock - riding])
	Main.leave(get_tree(), 0 if ear.quiet() else 1)
