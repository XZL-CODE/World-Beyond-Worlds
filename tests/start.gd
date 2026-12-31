extends Node
## A first start, with everything the graphics chip needs still to be made: does the window live on, does it say how far it is, and is
## everything ready when the picture appears, also when it is then drawn as on a slow machine? The only test that needs a screen; without a
## graphics chip it takes three minutes or more.
##   XDG_DATA_HOME=$(mktemp -d) tools/dev.sh run res://tests/start.tscn -- [isles]       0 when all is well
##   ... -- celadon new       a journey has got as far as Celadon, but New is chosen while that world is still being prepared: it must not
##                            cost its programs after all. The guide "How to play" lies over the wait then, and has to stay until a key is pressed
##   ... -- isles new         the same on the very first start: that world goes on being prepared behind the guide
##   ... -- isles settings    somebody looks at the settings meanwhile, and longer than it takes: the paper stays until the title is back

const AFTER := 5000                   ## milliseconds that are watched after the paper has gone, and as many again with a small picture
const LEAP := 0.2                     ## this much of all the work must not be done from one picture to the next: so long the window stood still

var _main: Main
var _shown := -1
var _ready_at := 0
var _asked := 0                       ## programs asked for until then
var _was := 0.0
var _done := 0.0                      ## how much of the work was done at the last picture, and when that was
var _last := 0
var _longest := 0
var _said: Array[float] = []          ## what the page has told, every step of it
var _small := false                   ## the picture is small now
var _new := false                     ## New is still to be chosen
var _reads := false                   ## the guide was opened by that
var _given_up := -1                   ## programs asked for when it was
var _settings := false                ## the settings are still to be opened,
var _back := 0                        ## and left again at that time
var _guide := 0                       ## when the guide was there and all behind it ready, -1 once it has been put away
var _walked := false                  ## it has been said that somebody could walk about behind the paper
var _wrong := 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	if DisplayServer.get_name() == "headless":
		print("WRONG this one needs a screen: tools/dev.sh run res://tests/start.tscn")
		get_tree().quit(1)
		return
	var a := OS.get_cmdline_user_args()
	Game.as_if(a[0] if a.size() else "isles")
	_new = "new" in a
	_settings = "settings" in a
	_main = load("res://core/main.tscn").instantiate()
	_main.shown.connect(_on_shown)
	get_tree().root.add_child.call_deferred(_main)


## Programs the chip was asked for because something is drawn, not counting the faster ones that take over from these by themselves.
func _programs() -> int:
	return RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_SURFACE) + \
			RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_DRAW)


func _on_shown() -> void:
	_shown = Time.get_ticks_msec()
	_asked = _programs()
	if get_viewport().get_camera_3d() == null:
		_fail("the paper goes although nobody looks at the world")


func _process(_delta: float) -> void:
	if _main == null:
		return
	if _shown < 0:
		var now := Time.get_ticks_msec()
		var pause := now - _last if _last else 0
		_last = now
		_longest = maxi(_longest, pause)
		if _settings and _main.kiln.doing == "programs":
			_settings = false
			_back = now + 3600000
			Ui.open("settings")
		if _back and not _main.travelling:
			_back = mini(_back, now + 4000)
			if now >= _back:
				_back = 0
				Ui.close()
		if _reads and _guide == 0 and _main.progress == 1.0:
			_guide = now
		if _guide > 0 and now - _guide > 4000:
			if not Ui.setting_out or not _main._sheet.visible or not get_tree().paused:
				_fail("the journey does not wait for whoever still reads the guide")
			print("the guide has waited for %.1f s with all ready behind it; now a key is pressed" % ((now - _guide) / 1000.0))
			_guide = -1
			var e := InputEventKey.new()
			e.physical_keycode = KEY_X
			e.pressed = true
			Input.parse_input_event(e)
		if _main.player and _main._sheet.visible and Keys.playing() and not _walked:
			_walked = true
			_fail("somebody may walk about behind the paper")
		if _new and _main.kiln.doing == "translating" and _main.kiln.share > 0.02:
			_new = false
			_given_up = _programs() if Game.world != Game.WORLDS[0] else -1
			Ui.page.asked.emit("new", "")
			if not Ui.setting_out or get_tree().paused:
				_fail("no guide for somebody who sets out for the first time, or it holds up the work")
			_reads = true
		if _given_up >= 0 and _main.kiln.doing == "translating" and not _main.kiln.dropped:
			if _programs() - _given_up > 40:
				_fail("%d programs were asked for although nobody wants that world any more" % (_programs() - _given_up))
			_given_up = -1
			_done = 0.0
		if _main.kiln.share - _done > LEAP and _main.kiln.share < 1.0:
			_fail("the window stood still for %.1f s while the other threads did %d %% of all the work: what was the engine waiting for?" % [
				pause / 1000.0, roundi((_main.kiln.share - _done) * 100.0)])
		_done = _main.kiln.share
		if _main.progress < _was - 0.001 and _said.size() > 1:
			_fail("the progress went back from %.2f to %.2f" % [_was, _main.progress])
		if _main.progress > _was + 0.004 and _main.progress < 1.0:
			_said.append(_main.progress)
		_was = _main.progress
		if not _main._sheet.visible and _main.progress < 1.0:
			_fail("the picture is seen before it is ready")
		return
	if Time.get_ticks_msec() - _shown < AFTER:
		return
	if not _small:
		_small = true
		_shown = Time.get_ticks_msec()
		_ready_at = _shown - AFTER
		_main.quality.use(Quality.LEAST)
		return
	var late := _programs() - _asked
	if _reads and (_guide != -1 or Ui.page or get_tree().paused):
		_fail("the guide is still there")
	print("%d programs, %d of them late, %d steps of progress, longest pause %.1f s, ready after %.0f s" % [
		_programs(), late, _said.size(), _longest / 1000.0, _ready_at / 1000.0])
	if late > 0:
		_fail("%d programs were asked for only when the picture was there: is something missing in core/needs.gd? See tools/needs.sh" % late)
	if _said.size() < 12:
		_fail("the page hardly said how far it was: %s" % [_said])
	set_process(false)
	Main.leave(get_tree(), 1 if _wrong else 0)


func _fail(what: String) -> void:
	print("WRONG ", what)
	_wrong += 1
