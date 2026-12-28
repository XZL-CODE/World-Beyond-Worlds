extends Node
## Closes the game in its worst moment, while a lot is still being made in the background: it has to be gone within seconds.
##   timeout 60 godot --headless --path . res://tests/leave.tscn -- [menu|window|early|twice] ; echo $?      0 when it closes by itself
## (early: while the world is still being made. twice: somebody who does not want to wait; the end is sudden then, the exit code 137)


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_run.call_deferred()


func _run() -> void:
	var a := OS.get_cmdline_user_args()
	OS.set_environment("WBW_STAY", "1")
	Keys.bot = true
	Game.as_if("isles")
	var main := Main.new()
	main.name = "Main"
	get_tree().root.add_child(main)
	if a.has("early"):
		main.open("isles")
		await get_tree().create_timer(0.8).timeout
	else:
		await main.open("isles")
	for i in 16:
		WorkerThreadPool.add_task(func() -> void: OS.delay_msec(250))
	print("closing after %.1f s" % (Time.get_ticks_msec() / 1000.0))
	if a.has("menu"):
		Ui.open("menu")
		await get_tree().process_frame
		Ui._on_asked("quit", "")
	else:
		get_tree().root.propagate_notification(NOTIFICATION_WM_CLOSE_REQUEST)
	if a.has("twice"):
		await get_tree().create_timer(0.6).timeout
		get_tree().root.propagate_notification(NOTIFICATION_WM_CLOSE_REQUEST)
