class_name Quality
extends Node
## Keeps the picture smooth: how many pixels the world is drawn with, and how much of everything there is. The world is drawn
## smaller than the screen and brought up to its full size by the graphics chip; words and pages are always drawn at full size.
##   await fit()        call it while blank paper lies over the picture
## On "auto" fit() tries out how fast this machine draws the world that has just opened, and settles on a size. After that the
## size only ever goes down, a step at a time, when the picture stays slow.

const PIXELS := {low = 1.0e6, medium = 2.1e6, high = 4.2e6}
const LEAST := 0.9e6                  ## fewer than this looks torn
const MOST := 4.6e6
const SHARE := 0.74                   ## of the time between two pictures that drawing may take: the rest is for surprises
const STEP := 0.82

var pixels := 2.1e6                   ## the world is drawn with about so many

var _said := ""                       ## the preferences in force
var _turn := 0                        ## counts the fittings: a newer one ends the one before
var _goal := 1000.0 / 60.0            ## milliseconds there are for one picture
var _late := 0.0                      ## seconds the picture has been slow
var _took := 0.0                      ## milliseconds a picture takes lately
var _before := 0.0                    ## the same just before the last step down
var _stepped := 0                     ## when that was
var _rest := 0.0                      ## seconds before looking again


## The way this machine enlarges a picture best: over several pictures, which also smooths thin lines.
static func scaler() -> Viewport.Scaling3DMode:
	var rd := RenderingServer.get_rendering_device()
	if rd and rd.has_feature(RenderingDevice.SUPPORTS_METALFX_TEMPORAL):
		return Viewport.SCALING_3D_MODE_METALFX_TEMPORAL
	return Viewport.SCALING_3D_MODE_FSR2


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_window().size_changed.connect(func() -> void: use(pixels))
	_said = _wish()
	use(PIXELS.get(_said, PIXELS.medium))


## Draws the world with this many pixels, and with as much grass and shadow as goes with that.
func use(many: float) -> void:
	pixels = clampf(many, LEAST, MOST)
	_goal = goal()
	var w := get_window()
	w.scaling_3d_mode = scaler()
	_scale(pixels)
	var rich := 0 if pixels < 1.3e6 else (1 if pixels < 3.2e6 else 2)
	w.mesh_lod_threshold = [2.0, 1.0, 0.8][rich]
	RenderingServer.directional_shadow_atlas_set_size([2048, 4096, 4096][rich], true)
	RenderingServer.directional_soft_shadow_filter_set_quality([RenderingServer.SHADOW_QUALITY_SOFT_LOW, RenderingServer.SHADOW_QUALITY_SOFT_MEDIUM, RenderingServer.SHADOW_QUALITY_SOFT_HIGH][rich])
	if is_instance_valid(World.current) and World.current.grass:
		World.current.grass.amount = [0.6, 1.0, 1.25][rich]


func _scale(many: float) -> void:
	var w := get_window()
	w.scaling_3d_scale = clampf(sqrt(many / maxf(1.0, w.size.x * w.size.y)), 0.4, 1.0)


func _wish() -> String:
	return "%s %d" % [Save.prefs.quality, Save.prefs.fps]


## The preferences have changed; perhaps these.
func prefer() -> void:
	if _said != _wish():
		fit()


## Settles on a size for the world that is open now.
func fit() -> void:
	_said = _wish()
	_turn += 1
	var mine := _turn
	_rest = 4.0
	_late = 0.0
	_before = 0.0
	if PIXELS.has(Save.prefs.quality):
		_race(false)
		use(PIXELS[Save.prefs.quality])
		return
	if DisplayServer.get_name() == "headless" or OS.has_environment("WBW_STAY"):
		return
	_race(true)
	var few := await _try(0.9e6)
	if mine != _turn:
		return
	var many := await _try(2.2e6)
	if mine != _turn:
		return
	_race(false)
	var room := goal() * SHARE
	if many.x < few.x * 1.3 or many.y < few.y * 1.1:
		# both took the same: the pixels are not what takes the time, so fewer of them would only look worse
		use(maxf(PIXELS.medium, many.x * room / many.y))
		return
	var each := maxf((many.y - few.y) / maxf(many.x - few.x, 1.0), 1.0e-7)       # milliseconds for one more pixel
	var bare := few.y - each * few.x
	use((room - bare) / each)


## Lets the pictures come as fast as they can, to time them, or brings them back in step with the screen.
func _race(on: bool) -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED if on else DisplayServer.VSYNC_ENABLED)
	Engine.max_fps = 0 if on else Save.prefs.fps


## Milliseconds there are for one picture. A screen that shows fewer than were asked for sets the pace.
func goal() -> float:
	var rate := float(Save.prefs.fps if Save.prefs.fps > 0 else 60)
	var screen := DisplayServer.screen_get_refresh_rate(get_window().current_screen)
	return 1000.0 / (minf(rate, screen) if screen > 1.0 else rate)


## x: pixels, y: milliseconds a picture takes with them, the middle one of many. Nothing but the size changes: other shadows would
## have the graphics chip build its programs anew, and that would be timed instead.
func _try(many: float) -> Vector2:
	_scale(many)
	for i in 5:
		await get_tree().process_frame
	var took := PackedFloat32Array()
	var began := Time.get_ticks_usec()
	var last := began
	while took.size() < 24 and Time.get_ticks_usec() - began < 700000:
		await get_tree().process_frame
		var now := Time.get_ticks_usec()
		took.append((now - last) / 1000.0)
		last = now
	took.sort()
	var w := get_window()
	return Vector2(w.size.x * w.size.y * w.scaling_3d_scale * w.scaling_3d_scale, took[took.size() / 2])


func _process(delta: float) -> void:
	if PIXELS.has(Save.prefs.quality) or get_tree().paused or not get_window().has_focus() or Main.it == null or Main.it.travelling:
		_late = 0.0
		return
	_rest -= delta
	if _rest > 0.0:
		return
	_took = lerpf(_took, delta * 1000.0, 0.05)
	_late = _late + delta if delta * 1000.0 > _goal * 1.2 else maxf(0.0, _late - delta * 0.7)
	if _late > 2.5:
		_late = 0.0
		_rest = 5.0
		var now := Time.get_ticks_msec()
		if _before > 0.0 and now - _stepped < 20000 and _took > _before * 0.95:
			# the last step did not help: something else is slow, so take it back and leave the picture be for a while
			_before = 0.0
			_rest = 60.0
			use(pixels / STEP)
		elif pixels > LEAST:
			_before = _took
			_stepped = now
			use(pixels * STEP)
