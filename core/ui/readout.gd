class_name Readout
extends Control
## Frames per second, the time of a frame, and how large the world is drawn.

var _words: Words
var _sum := 0.0
var _worst := 0.0
var _n := 0


func _init() -> void:
	name = "Readout"
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _ready() -> void:
	_words = Words.make("", 19, "text", "paper")
	add_child(_words)
	visibility_changed.connect(_measure)
	_measure()


## Has the graphics chip timed. It goes on when the readout is gone: Quality looks at it as well.
func _measure() -> void:
	if visible:
		RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), true)


func _process(delta: float) -> void:
	if not visible:
		return
	_sum += delta
	_worst = maxf(_worst, delta)
	_n += 1
	if _sum < 0.5:
		return
	var view := get_viewport()
	var gpu := RenderingServer.viewport_get_measured_render_time_gpu(view.get_viewport_rid())
	var a := {fps = roundi(_n / _sum), ms = "%.1f" % (_sum / _n * 1000.0), worst = "%.1f" % (_worst * 1000.0), gpu = "%.1f" % gpu, scale = roundi(view.scaling_3d_scale * 100.0)}
	_words.say(Text.t("ui.readout" if gpu > 0.0 else "ui.readout.short", a))      # a Mac does not say how long its chip works
	_words.reset_size()
	_words.position = Vector2(48, size.y - 48)
	_sum = 0.0
	_worst = 0.0
	_n = 0
