extends Node
## A first start, with everything the graphics chip needs still to be made: does the window live on, does it say how far it is, and is
## everything ready when the picture appears? The only test that needs a screen; without a graphics chip it takes about three minutes.
##   XDG_DATA_HOME=$(mktemp -d) tools/dev.sh run res://tests/start.tscn -- [isles]       0 when all is well

const AFTER := 6000                   ## milliseconds that are watched after the paper has gone

var _main: Main
var _shown := -1
var _asked := 0                       ## programs asked for until then
var _was := 0.0
var _said: Array[float] = []          ## what the page has told, every step of it
var _wrong := 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	if DisplayServer.get_name() == "headless":
		print("WRONG this one needs a screen: tools/dev.sh run res://tests/start.tscn")
		get_tree().quit(1)
		return
	var a := OS.get_cmdline_user_args()
	Game.as_if(a[0] if a.size() else "isles")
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


func _process(_delta: float) -> void:
	if _main == null:
		return
	if _shown < 0:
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
	var late := _programs() - _asked
	print("%d programs, %d of them late, %d steps of progress, ready after %.0f s" % [_programs(), late, _said.size(), _shown / 1000.0])
	if late > 0:
		_fail("%d programs were asked for only when the picture was there: is something missing in core/needs.gd? See tools/needs.sh" % late)
	if _said.size() < 12:
		_fail("the page hardly said how far it was: %s" % [_said])
	set_process(false)
	Main.leave(get_tree(), 1 if _wrong else 0)


func _fail(what: String) -> void:
	print("WRONG ", what)
	_wrong += 1
