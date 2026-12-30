class_name Diary
extends Node
## Keeps a short diary of every start in user://start.txt: which step took how long, whether the window ever stood still, how fast the
## pictures come. When the game does not run well on somebody's machine, that file says where to look. It never leaves the machine.
## On a Mac it lies in ~/Library/Application Support/Godot/app_userdata/World Beyond Worlds.

const LINES := 400                    ## no more than that, however long somebody plays
const PAUSE := 200                    ## milliseconds without a new picture that are worth a line of their own while somebody plays

var _file: FileAccess
var _lines := 0
var _step := ""
var _since := 0                       ## when the line that is being gathered began,
var _pictures := 0                    ## and what there has been since: so many pictures,
var _longest := 0                     ## so many milliseconds between two of them at most,
var _asked := 0                       ## and so many programs asked of the graphics chip
var _last := 0
var _seen := 0                        ## lines about the picture that is seen now


func _ready() -> void:
	name = "Diary"
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_priority = -1000
	_file = FileAccess.open("user://start.txt", FileAccess.WRITE)
	if _file == null:
		set_process(false)
		return
	_say("%s, Godot %s, %s %s, %s (%s), %d threads, %s, %s" % [Time.get_datetime_string_from_system(), Engine.get_version_info().string, OS.get_name(), OS.get_version(),
			RenderingServer.get_video_adapter_name(), RenderingServer.get_video_adapter_api_version(), OS.get_processor_count(), OS.get_locale(),
			"programs only when needed" if OS.get_environment("GODOT_MTL_SHADER_LOAD_STRATEGY") == "lazy" else "all programs at once"])
	_say("screen %s at %d Hz, window %s" % [DisplayServer.screen_get_size(), DisplayServer.screen_get_refresh_rate(), get_window().size])
	_last = Time.get_ticks_msec()
	_since = _last


func _process(_delta: float) -> void:
	var now := Time.get_ticks_msec()
	var gap := now - _last
	_last = now
	_pictures += 1
	_longest = maxi(_longest, gap)
	var step := _where()
	var calm := now - _since > (10000 if _seen < 12 else 600000)
	if step == _step and not (step.begins_with("seen") and (calm or gap > PAUSE)):
		return
	var secs := maxf((now - _since) / 1000.0, 0.001)
	var programs := _programs()
	if _step != "":
		_say("%7.2f s  %-26s %6.2f s, %5.1f pictures a second, longest pause %4d ms, %3d programs, %.1f million pixels" % [_since / 1000.0, _step, secs, _pictures / secs, _longest,
				programs - _asked, Main.it.quality.pixels / 1.0e6 if Main.it else 0.0])
	_seen = _seen + 1 if step == _step else 0
	_step = step
	_since = now
	_pictures = 0
	_longest = 0
	_asked = programs


func _where() -> String:
	var m := Main.it
	if m.travelling:
		var id := Game.world if Game.mote.is_empty() else "mote"
		if m.kiln._asking:
			return id + ": translating"
		if m.world == null or not m.world.is_raised:
			return id + ": building"
		return id + (": programs" if m.kiln._busy else ": opening")
	if m._sheet.visible:
		return "finding the size"
	return "seen: " + ("" if m.world == null else m.world.id)


func _programs() -> int:
	var n := 0
	for m: Performance.Monitor in [Performance.PIPELINE_COMPILATIONS_SURFACE, Performance.PIPELINE_COMPILATIONS_DRAW, Performance.PIPELINE_COMPILATIONS_SPECIALIZATION]:
		n += int(Performance.get_monitor(m))
	return n


func _say(what: String) -> void:
	_lines += 1
	if _lines <= LINES:
		_file.store_line(what)
		_file.flush()
	else:
		set_process(false)
