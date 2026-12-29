class_name Quality
extends Node
## Keeps the picture smooth: how many pixels the world is drawn with, and how much of everything there is. The world is drawn
## smaller than the screen and brought up to its full size by the graphics chip; words and pages are always drawn at full size.
##   await fit()        call it while blank paper lies over the picture
## On "auto" fit() tries out how fast this machine draws the world that has just opened, and settles on a size. After that the
## size goes down a step at a time when the picture stays slow, and comes back up to what fit() found once it has been smooth for a while.

const PIXELS := {low = 1.0e6, medium = 2.1e6, high = 4.2e6}
const LEAST := 0.9e6                  ## fewer than this looks torn
const MOST := 4.6e6
const SMALLEST := 0.34                ## of the width of the screen: Apple's chips cannot enlarge more than three times
const SHARE := 0.74                   ## of the time between two pictures that drawing may take: the rest is for surprises
const STEP := 0.82
const FASTEST := 250                  ## pictures a second when there is no other limit. Quite without one the engine may crash: it lets go of what its sound thread reads after two pictures

var pixels := 2.1e6                   ## the world is drawn with about so many

var _said := ""                       ## the preferences in force
var _turn := 0                        ## counts the fittings: a newer one ends the one before
var _goal := 1000.0 / 60.0            ## milliseconds there are for one picture
var _late := 0.0                      ## seconds the picture has been slow
var _took := 0.0                      ## milliseconds a picture takes lately
var _before := 0.0                    ## the same just before the last step down
var _stepped := 0                     ## when that was
var _rest := 0.0                      ## seconds before looking again
var _best := 2.1e6                    ## what fit() found: no step goes above it
var _smooth := 0.0                    ## seconds since the last step
var _patience := 60.0                 ## so many of them before a step up; longer every time that was too early
var _rich := -1                       ## how good shadows are, see use()


## The way this machine enlarges a picture best: over several pictures, which also smooths thin lines.
static func scaler() -> Viewport.Scaling3DMode:
	var rd := RenderingServer.get_rendering_device()
	if rd and rd.has_feature(RenderingDevice.SUPPORTS_METALFX_TEMPORAL):
		return Viewport.SCALING_3D_MODE_METALFX_TEMPORAL
	return Viewport.SCALING_3D_MODE_FSR2


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_window().size_changed.connect(func() -> void: _draw(pixels))
	_said = _wish()
	use(PIXELS.get(_said.get_slice(" ", 0), PIXELS.medium))


## Draws the world with this many pixels, and with as much grass and shadow as goes with that. Other shadows make the graphics chip
## build its programs anew, which takes a moment: so this is for when nobody is looking.
func use(many: float) -> void:
	_best = clampf(many, LEAST, MOST)
	_draw(_best)
	var rich := _richness()
	if rich == _rich:
		return
	_rich = rich
	RenderingServer.directional_shadow_atlas_set_size([2048, 4096, 4096][rich], true)
	RenderingServer.directional_soft_shadow_filter_set_quality([RenderingServer.SHADOW_QUALITY_SOFT_LOW, RenderingServer.SHADOW_QUALITY_SOFT_MEDIUM, RenderingServer.SHADOW_QUALITY_SOFT_HIGH][rich])


## The same while somebody plays: all of it but the shadows.
func _draw(many: float) -> void:
	pixels = clampf(many, LEAST, MOST)
	_goal = goal()
	get_window().scaling_3d_mode = scaler()
	_scale(pixels)
	get_window().mesh_lod_threshold = [2.0, 1.0, 0.8][_richness()]
	if is_instance_valid(World.current) and World.current.grass:
		World.current.grass.amount = clampf(remap(pixels, PIXELS.low, PIXELS.medium, 0.6, 1.0), 0.6, 1.25)


func _richness() -> int:
	return 0 if pixels < 1.3e6 else (1 if pixels < 3.2e6 else 2)


func _scale(many: float) -> void:
	var w := get_window()
	w.scaling_3d_scale = whole(w.size, clampf(sqrt(many / maxf(1.0, w.size.x * w.size.y)), SMALLEST, 1.0))


## The engine sorts lamps into tiles of 32 pixels and leaves out a last tile that is only one to three pixels wide or high: no lamp
## would shine there, and a black line would run along the edge. So the picture is a few lines smaller then, or larger where it may not.
static func whole(size: Vector2, k: float) -> float:
	var step := (-1.0 if k > SMALLEST + 0.03 else 1.0) / maxf(size.y, 1.0)
	for i in 40:
		var x := fposmod(size.x * k, 32.0)
		var y := fposmod(size.y * k, 32.0)
		if (x < 0.98 or x > 4.02) and (y < 0.98 or y > 4.02):
			break
		k += step
	return k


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
	_smooth = 0.0
	_patience = 60.0
	if PIXELS.has(Save.prefs.quality):
		_race(false)
		use(PIXELS[Save.prefs.quality])
		return
	if DisplayServer.get_name() == "headless" or OS.has_environment("WBW_STAY"):
		return
	await _built()
	if mine != _turn:
		return
	_race(true)
	var few := await _try(LEAST)
	if mine != _turn:
		return
	var many := await _try(maxf(2.2e6, few.x * 1.6))
	if mine != _turn:
		return
	_race(false)
	var room := goal() * SHARE
	if many.x < few.x * 1.3 or many.y < few.y * 1.1:
		# both took the same: the pixels are not what takes the time, so fewer of them would only look worse
		use(maxf(PIXELS.medium, many.x * room / many.y))
	else:
		var each := maxf((many.y - few.y) / maxf(many.x - few.x, 1.0), 1.0e-7)       # milliseconds for one more pixel
		var bare := few.y - each * few.x
		use((room - bare) / each)
	await _built()


## Waits, not for long, until the graphics chip has built the programs it needs: until then it draws with slower ones.
func _built(longest := 4000) -> void:
	var began := Time.get_ticks_msec()
	var seen := -1
	var still := 0
	while still < 12 and Time.get_ticks_msec() - began < longest:
		await get_tree().process_frame
		var n := 0
		for m: Performance.Monitor in [Performance.PIPELINE_COMPILATIONS_SURFACE, Performance.PIPELINE_COMPILATIONS_DRAW, Performance.PIPELINE_COMPILATIONS_SPECIALIZATION]:
			n += int(Performance.get_monitor(m))
		still = still + 1 if n == seen else 0
		seen = n


## Lets the pictures come as fast as they can, to time them, or brings them back in step with the screen.
func _race(on: bool) -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED if on else DisplayServer.VSYNC_ENABLED)
	Engine.max_fps = FASTEST if on or Save.prefs.fps <= 0 else Save.prefs.fps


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
	_smooth += delta
	if _late > 2.5:
		_late = 0.0
		_rest = 5.0
		_smooth = 0.0
		var now := Time.get_ticks_msec()
		if _before > 0.0 and now - _stepped < 20000 and _took > _before * 0.95:
			# the last step did not help: something else is slow, so take it back and leave the picture be for a while
			_before = 0.0
			_rest = 60.0
			_draw(pixels / STEP)
		elif pixels > LEAST:
			_before = _took
			_stepped = now
			_patience = minf(_patience * 2.0, 960.0)
			_draw(pixels * STEP)
	elif _smooth > _patience and pixels < _best and _late == 0.0:
		# whatever was slow may be over
		_smooth = 0.0
		_before = 0.0
		_draw(minf(pixels / STEP, _best))
