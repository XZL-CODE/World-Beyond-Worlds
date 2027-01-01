class_name Quality
extends Node
## Keeps the picture smooth: how many pixels the world is drawn with, and how much of everything there is. The world is drawn
## smaller than the screen and brought up to its full size by the graphics chip; words and pages are always drawn at full size.
##   await fit()        call it while blank paper lies over the picture
## On "auto" fit() tries out how fast this machine draws the world that has just opened, and settles on a size. After that the
## size goes down when the pictures stay slow, comes back up once they have been smooth for a while, and goes further if the graphics
## chip turns out to have time to spare.
## On Metal, High fits the 3D picture to 60 fps. The grass density, mesh threshold
## and shadow map stay on High, even after a resize.

const PIXELS := {low = 1.0e6, medium = 2.1e6, high = 4.2e6}
const LEAST := 0.9e6                  ## lower limit for the temporal upscalers
const METAL_LEAST := 0.82e6           ## about 1145 by 715 at 16:10, before antialiasing and enlargement
const METAL_SCALE := 0.30             ## Post limits MetalFX itself to a 1.75-fold enlargement
const HIGH_FRAME := 1000.0 / 60.0     ## milliseconds
const MOST := 4.6e6
const SMALLEST := 0.34                ## temporal scaling cannot enlarge more than three times
const SHARE := 0.74                   ## of the time between two pictures that drawing may take: the rest is for surprises
const STEP := 0.82
const LATE := 1.04                    ## so many times as long as it should a picture may take, on the average
const FASTEST := 250                  ## pictures a second when there is no other limit. Quite without one the engine may crash: it lets go of what its sound thread reads after two pictures

var pixels := 2.1e6                   ## the world is drawn with about so many

var _said := ""                       ## the preferences in force
var _turn := 0                        ## counts the fittings: a newer one ends the one before
var _fitting := false                 ## one is under way
var _sure := true                     ## it did not have to share the machine with the making of the chip's programs
var _racing := false                  ## the pictures come as fast as they can
var _holds := false                   ## and the pointer is held meanwhile, see _race()

var _goal := 1000.0 / 60.0            ## milliseconds there are for one picture
var _took := 1000.0 / 60.0            ## milliseconds a picture takes lately
var _busy := 0.0                      ## milliseconds the graphics chip works for one; 0 where it does not tell
var _late := 0.0                      ## seconds the pictures have been slow
var _smooth := 0.0                    ## seconds since the last step
var _rest := 0.0                      ## seconds before looking again

var _found := 2.1e6                   ## what fit() found
var _best := 2.1e6                    ## what has gone well since: steps up lead back to it
var _top := MOST                      ## was too much lately
var _steps := 0                       ## steps down since the last one up, three at most
var _from := 2.1e6                    ## pixels before them; or the larger one of two sizes that are being compared
var _small := 0.0                     ## the smaller one; 0 while nothing is being compared
var _before := 0.0                    ## milliseconds a picture took at the size before this one
var _first := INF                     ## and at the smaller one, when that was looked at for the first time
var _again := 0                       ## times the smaller one has been given longer
var _doubt := false                   ## slow pictures have turned out to have other reasons here than their size
var _sleep := 0.0                     ## seconds to put up with them, because no other size would help
var _leave := 20.0                    ## seconds of the next such sleep: longer every time, until it has been calm for a while
var _calm := 0.0                      ## seconds they have been smooth, 20 at most; slow ones count threefold against them
var _patience := 60.0                 ## seconds before a step up; longer when the last one was too much
var _risen := INF                     ## seconds since the last step up
var _heard := 0.0                     ## seconds of _chip
var _chip := PackedFloat32Array()     ## milliseconds the graphics chip took for each picture lately
var _metal_high := false              ## High with temporal antialiasing and MetalFX spatial scaling
var _photograph := false              ## use the full High budget while the world stands still
var _told := false                    ## that the size chosen is too much, see _mention()
var _shaded := 0                      ## how many points wide the map of the sun's shadows is


## The way this machine enlarges a picture best: over several pictures, which also smooths thin lines.
static func scaler() -> Viewport.Scaling3DMode:
	var rd := RenderingServer.get_rendering_device()
	if rd and rd.has_feature(RenderingDevice.SUPPORTS_METALFX_TEMPORAL):
		return Viewport.SCALING_3D_MODE_METALFX_TEMPORAL
	return Viewport.SCALING_3D_MODE_FSR2


static func supports_metal_high() -> bool:
	var rd := RenderingServer.get_rendering_device()
	return (
		rd != null
		and rd.has_feature(RenderingDevice.SUPPORTS_METALFX_TEMPORAL)
		and rd.has_feature(RenderingDevice.SUPPORTS_METALFX_SPATIAL)
	)


static func high_view(view: Viewport) -> bool:
	return (
		Save.prefs.quality == "high"
		and view.scaling_3d_mode == Viewport.SCALING_3D_MODE_METALFX_SPATIAL
		and view.use_taa
	)


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_window().size_changed.connect(func() -> void:
		if _fitting:
			fit()                                    # what was timed so far is of another size
		else:
			_draw(pixels)
			if _metal_high:
				_look_again(0.25)
	)
	_said = _wish()
	use(PIXELS.get(_said.get_slice(" ", 0), PIXELS.medium))


func _exit_tree() -> void:
	if _racing:
		_race(false)


## Draws the world with this many pixels, and with as much grass and shadow as goes with that. This is for when nobody is looking: other
## shadows show. How soft their edges are stands in project.godot and never changes: whoever says that to the engine, even if it is the
## same as before, has it throw all programs of the graphics chip away and stand still until those for what is seen are made again.
func use(many: float) -> void:
	_found = clampf(many, LEAST, MOST)
	_best = _found
	_top = MOST
	_steps = 0
	_small = 0.0
	_doubt = false
	_sleep = 0.0
	_leave = 20.0
	_calm = 0.0
	_patience = 60.0
	_risen = INF
	_metal_high = Save.prefs.quality == "high" and many == PIXELS.high and supports_metal_high()
	if _metal_high:
		RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), true)
	_draw(_found)
	_look_again(0.25 if _metal_high else 4.0)
	var wide := 4096 if pixels >= 1.3e6 else 2048
	if wide != _shaded:
		_shaded = wide
		RenderingServer.directional_shadow_atlas_set_size(wide, true)


## The same while somebody plays: all of it but the shadows.
func _draw(many: float) -> void:
	pixels = clampf(many, METAL_LEAST if _metal_high else LEAST, MOST)
	_goal = maxf(goal(), HIGH_FRAME) if _metal_high else goal()
	_scale(pixels)
	var detail: float = PIXELS.high if _metal_high else pixels
	get_window().mesh_lod_threshold = 2.0 if detail < 1.3e6 else (1.0 if detail < 3.2e6 else 0.8)
	if is_instance_valid(World.current) and World.current.grass:
		var amount := remap(detail, PIXELS.low, PIXELS.medium, 0.6, 1.0)
		World.current.grass.amount = clampf(amount, 0.6, 1.25)


## TAA writes motion in the opaque pass. At full size the spatial upscaler is bypassed.
static func set_scaler(view: Viewport, metal_high: bool) -> void:
	if metal_high:
		view.scaling_3d_mode = Viewport.SCALING_3D_MODE_METALFX_SPATIAL
		view.use_taa = true
	else:
		view.use_taa = false
		view.scaling_3d_mode = scaler()


func _scale(many: float) -> void:
	var view := get_window()
	set_scaler(view, _metal_high)
	if _metal_high and _photograph:
		many = PIXELS.high
	var minimum := METAL_SCALE if _metal_high else SMALLEST
	var scale := clampf(sqrt(many / maxf(1.0, _whole())), minimum, 1.0)
	view.scaling_3d_scale = whole(view.size, scale)


## Keep the last playing size for the return from the camera, including after a resize.
func photograph(on: bool) -> void:
	_photograph = on
	if _metal_high:
		_scale(pixels)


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


## The preferences have changed; perhaps these. While pictures are being timed nothing may hold them back.
func prefer() -> void:
	if not _racing:
		_limit()
	if _said != _wish():
		fit()


func _limit() -> void:
	Engine.max_fps = FASTEST if _racing or Save.prefs.fps <= 0 else Save.prefs.fps


## Settles on a size for the world that is open now.
func fit() -> void:
	_said = _wish()
	_metal_high = false
	_turn += 1
	var mine := _turn
	_fitting = false
	if PIXELS.has(Save.prefs.quality):
		_race(false)
		use(PIXELS[Save.prefs.quality])
		return
	if DisplayServer.get_name() == "headless" or OS.has_environment("WBW_STAY"):
		return
	_fitting = true
	RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), true)
	var few := Vector2.ZERO
	var many := Vector2.ZERO
	while many == Vector2.ZERO:
		while not drawn():
			await get_tree().process_frame
		_sure = await _built()
		if mine != _turn:
			return
		_race(true)
		await get_tree().create_timer(0.3).timeout
		if mine != _turn:
			return
		few = await _try(LEAST)
		if mine != _turn:
			return
		many = await _try(maxf(2.2e6, few.x * 1.6)) if few != Vector2.ZERO else few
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
	if mine == _turn:
		_fitting = false


## Whether the world is drawn at all, or nothing can be timed: not while other windows lie over this one, nor while no camera looks at it,
## as when the settings are open over the title.
func drawn() -> bool:
	return DisplayServer.window_can_draw() and get_viewport().get_camera_3d() != null


## Waits, not for long, until the graphics chip has built the programs it needs: until then it draws with slower ones. Says whether it has.
func _built(longest := 4000) -> bool:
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
	# that is, until all have been asked for. They are made on other threads; a mark behind them tells when that is done, too
	if Main.it:
		Main.it.kiln.mark()
		while Main.it.kiln.marked() and Time.get_ticks_msec() - began < longest:
			await get_tree().process_frame
	return Time.get_ticks_msec() - began < longest


## Lets the pictures come as fast as they can, to time them, or brings them back in step with the screen. On a Mac they may come many
## times slower while the pointer is caught, so nobody may catch it for that moment; if no page shows it, it is not to be seen.
func _race(on: bool) -> void:
	_racing = on
	if on and not _holds and not Keys.bot:
		_holds = true
		if not Keys.pointer_held():
			Input.set_custom_mouse_cursor(ImageTexture.create_from_image(Image.create_empty(16, 16, false, Image.FORMAT_RGBA8)))
		Keys.hold_pointer(self, true)
	elif not on and _holds:
		_holds = false
		Input.set_custom_mouse_cursor(null)
		Keys.hold_pointer(self, false)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED if on else DisplayServer.VSYNC_ENABLED)
	_limit()


## Milliseconds there are for one picture. A screen that shows fewer than were asked for sets the pace.
func goal() -> float:
	var rate := float(Save.prefs.fps if Save.prefs.fps > 0 else 60)
	var screen := DisplayServer.screen_get_refresh_rate(get_window().current_screen)
	return 1000.0 / (minf(rate, screen) if screen > 1.0 else rate)


## x: pixels, y: milliseconds a picture takes with them, the middle one of many; zero if the world was not drawn all the while. Nothing
## but the size changes: other shadows would have the graphics chip build its programs anew, and that would be timed instead.
func _try(many: float) -> Vector2:
	_scale(many)
	for i in 5:
		await get_tree().process_frame
	var took := PackedFloat32Array()
	var began := Time.get_ticks_usec()
	var last := began
	while took.size() < 24 and Time.get_ticks_usec() - began < 700000:
		await get_tree().process_frame
		if not drawn():
			return Vector2.ZERO
		var now := Time.get_ticks_usec()
		took.append((now - last) / 1000.0)
		last = now
	took.sort()
	var w := get_window()
	return Vector2(w.size.x * w.size.y * w.scaling_3d_scale * w.scaling_3d_scale, took[took.size() / 2])


func _process(delta: float) -> void:
	if _metal_high:
		_high_frame(delta)
	if PIXELS.has(Save.prefs.quality):
		_mention(delta)
		return
	if _fitting or not _played():
		_late = 0.0
		return
	_took = lerpf(_took, minf(delta * 1000.0, _goal * 6.0), 0.05)
	_busy = lerpf(_busy, _chip_took(), 0.05)
	_rest -= delta
	if _rest > 0.0:
		return
	if _small > 0.0:
		_judge()
		return
	# on the average as well: a picture that is only a little late may be shown a whole beat of the screen later, now and then
	var slow := delta * 1000.0 > _goal * 1.2 or _took > _goal * LATE
	# smooth again, or clearly not as slow as when the sleep began: then something else is to blame now
	var same := slow and (_sleep <= 0.0 or absf(_took - _before) < _before * 0.1)
	_calm = clampf(_calm + (-3.0 * delta if same else delta), 0.0, 20.0)
	if _calm == 20.0:
		_sleep = 0.0
		_leave = 20.0
	if _sleep > 0.0:
		_sleep -= delta
		return
	_late = maxf(0.0, _late + (minf(delta, 0.25) if slow else -0.7 * delta))
	_smooth += delta
	_risen += delta
	if _late > (8.0 if _doubt and _fresh() else 2.5):
		_down()
	elif _late < 1.0:
		_listen(delta)


## Warn once if the chosen quality stays slow.
func _mention(delta: float) -> void:
	if _told or Save.prefs.quality == "low" or not _played():
		_late = 0.0
		return
	_took = lerpf(_took, minf(delta * 1000.0, _goal * 6.0), 0.05)
	_late = _late + delta if _took > _goal * 1.3 else 0.0
	if _late > 20.0:
		_told = true
		_late = 0.0
		Ui.toast("ui.slow")


## High can use a faster screen without chasing its refresh rate at the expense of detail.
## Only react to GPU load. A pause, a single long frame or an idle GPU is no reason to shrink.
func _high_frame(delta: float) -> void:
	if _photograph or not _played() or not drawn():
		_look_again(0.25)
		return
	_rest -= delta
	if _rest > 0.0:
		return
	var gpu := _chip_took()
	if gpu <= 0.0 or not is_finite(gpu):
		return
	_chip.append(gpu)
	_heard += minf(delta, _goal * 0.002)
	if _heard < 0.3 or _chip.size() < 12:
		return

	_goal = maxf(goal(), HIGH_FRAME)               # the window may have moved to another display
	_chip.sort()
	var cost := _chip[_chip.size() * 4 / 5]
	var frame := _heard * 1000.0 / _chip.size()
	var ceiling := minf(PIXELS.high, _whole())
	var least := maxf(METAL_LEAST, _whole() * METAL_SCALE * METAL_SCALE)
	var current := minf(pixels, ceiling)
	var next := current
	if cost > _goal * 0.95 or (cost > _goal * 0.9 and frame > _goal * 1.02):
		# There is a fixed cost even at the smallest size. Step down decisively in a heavy view.
		var ratio := _goal * 0.84 / cost
		next = maxf(least, current * clampf(ratio * ratio, 0.35, STEP))
		_smooth = 0.0
	elif cost < _goal * SHARE and current < ceiling:
		_smooth += _heard
		if _smooth >= 2.5:
			next = minf(ceiling, current * clampf(_goal * 0.86 / cost, 1.15, 1.5))
	else:
		_smooth = 0.0
	_chip.clear()
	_heard = 0.0
	if next != current and ceiling > least:
		pixels = next
		_scale(pixels)
		_look_again(0.25)                       # let timings from the previous buffers drain


## No step was made a moment ago that might be to blame.
func _fresh() -> bool:
	return _risen > 30.0 and (_steps == 0 or _smooth > 20.0)


func _played() -> bool:
	return Main.it != null and not Main.it.travelling and not get_tree().paused and get_window().has_focus() and DisplayServer.window_can_draw()


func _look_again(seconds: float) -> void:
	_rest = seconds
	_late = 0.0
	_smooth = 0.0
	_heard = 0.0
	_chip.clear()


## The pictures have been slow for a while: fewer pixels, unless the graphics chip says that they are not what takes the time. One
## step alone may change nothing that can be seen, because a screen shows a new picture only at its next beat; so the next ones are
## larger. When three of them have not helped, the two sizes are compared: a soft picture that is slow all the same only looks worse.
## On a Mac the chip never says anything, and other programs may slow the game down for a moment every few minutes: smooth pictures
## after a step do not prove that it was the step that helped. So where slow moments have turned out to pass by themselves, they are
## borne longer, and one large step shows at once whether it is any help.
func _down() -> void:
	var fresh := _fresh()
	var smooth := _smooth
	_look_again(3.0)
	var beat := goal()
	var idle := _busy > 0.0 and _busy < _goal * (0.9 if _doubt else 0.6)
	var helped := _steps > 0 and _took <= _before * 0.95
	if beat > _goal * 1.05:
		_goal = beat                                 # another screen, that shows fewer pictures
	elif idle and (_steps == 0 or helped):
		pass
	elif _doubt and fresh and pixels > LEAST:
		_patience = 60.0
		_compare(maxf(minf(pixels, _whole()) * 0.5, LEAST), pixels)
		_draw(_small)
	elif _steps > 0 and not helped and (_steps == 3 or pixels <= LEAST or idle):
		_compare(pixels, _from)
		_draw(_from)
	elif pixels > LEAST:
		if _steps == 0:
			_from = pixels
			_before = _took
			_patience = minf(_patience * 2.0, 240.0) if _risen < 45.0 else 60.0
			if pixels > _found * 1.01:
				_top = pixels
				_best = maxf(_found, pixels * STEP)
		_steps = mini(_steps + 1, 3)
		_draw(minf(pixels, _whole()) * (clampf(_goal * 0.9 / _busy, 0.55, STEP) if _busy > _goal else pow(STEP, _steps)))
	elif not helped and pixels < _best * 0.9:
		_compare(pixels, _best)                      # as few as can be, and slow all the same
		_draw(_best)
	else:
		_smooth = smooth                             # nothing to be done; that must not put off the way up


## Two sizes, of which the other one will be drawn now.
func _compare(small: float, large: float) -> void:
	_small = small
	_from = large
	_before = _took
	_first = INF
	_again = 0


## One of two sizes has been drawn for a moment. Do fewer pixels help, or are the pictures slow for another reason?
func _judge() -> void:
	var smooth := _took < _goal * LATE
	# so many times as long a picture takes at the small size, at most, if it is the pixels that take the time
	var less := lerpf(1.0, minf(_small, _whole()) / minf(_from, _whole()), 0.4)
	_look_again(3.0)
	if pixels > _small:
		if smooth:
			_settle(_from)                           # whatever it was, it is over
		elif _busy > 0.0 and _busy < _goal * 0.95:
			_settle(_from, _leave)
		else:
			_first = _before
			_before = _took                          # what slowed the small one down may be over by now: that one once more
			_draw(_small)
	elif _busy > 0.0 or minf(_took, _first) < _before * less or _took - _goal < 0.5 * (_before - _goal):
		_doubt = _doubt or smooth
		_settle(_small, 0.0 if smooth or _small > LEAST else maxf(_leave, 60.0))
	elif _took > _before * 1.1 and _again < 3:
		_again += 1                                  # slower with fewer pixels: something else has come in between
	elif _from < _best * 0.9:
		_compare(_from, _best)                       # then the steps before this one were perhaps no help either
		_draw(_best)
	else:
		_settle(_from, _leave)


## The comparison is over: this size it is, and no other one for so many seconds.
func _settle(size: float, seconds := 0.0) -> void:
	if size > _small:
		_doubt = true
		_best = maxf(_best, size)
		_top = MOST
	if pixels != size:
		_draw(size)
	else:
		_before = _took                              # so slow they are at the size that is put up with
	_small = 0.0
	_steps = 0
	if seconds > 0.0:
		_sleep = seconds
		_calm = 0.0
		_leave = minf(_leave * 2.0, 240.0)


## The pixels of the window.
func _whole() -> float:
	return get_window().size.x * get_window().size.y


## All is smooth. Every ten seconds: would more pixels do as well? Yes, if the graphics chip has time to spare. But it hurries only
## when it has to, and does not always tell; so after a longer while a step back up to what has gone well before is tried all the same,
## and one further if the picture is less than fine and fit() could not be sure.
func _listen(delta: float) -> void:
	_heard += delta
	_chip.append(_chip_took())
	if _heard < 10.0:
		return
	_goal = minf(_goal, goal())                      # another screen, that shows more pictures
	_chip.sort()
	var took := _chip[_chip.size() * 9 / 10]
	_heard = 0.0
	_chip.clear()
	var room := _goal * SHARE / took if took > 0.0 else 0.0       # so many times as many
	var spare := room > 1.0 / STEP and _smooth > _patience / 3.0
	var many := pixels * clampf(room, 1.0 / STEP, 1.5)
	if pixels < _best * 0.99:
		if spare or _smooth > _patience:
			_up(minf(many, _best))
	elif pixels > _top * 0.8:
		if _smooth > _patience:
			_top = MOST                              # that is long ago
	elif pixels < MOST and (spare or (_smooth > _patience / 3.0 and pixels < PIXELS.medium and took < _goal * 0.95 and (took == 0.0 or not _sure))):
		_best = minf(many, _top * STEP if _top < MOST else MOST)
		_up(_best)


func _up(many: float) -> void:
	_draw(many)
	_steps = 0
	_risen = 0.0
	_smooth = _patience - 9.0                        # once it goes up, one step may follow the other


## The print and lettering stay on the window when Post draws the world separately.
static func scene_view(view: Viewport) -> Viewport:
	if is_instance_valid(World.current) and is_instance_valid(World.current.post):
		var picture := World.current.post.picture
		if is_instance_valid(picture) and view == World.current.get_window():
			return picture
	return view


## A missing 3D timing must not look like a very fast frame.
static func gpu_time(view: Viewport) -> float:
	var elapsed := RenderingServer.viewport_get_measured_render_time_gpu(view.get_viewport_rid())
	var scene := scene_view(view)
	if scene == view or elapsed <= 0.0:
		return elapsed
	var rendered := RenderingServer.viewport_get_measured_render_time_gpu(scene.get_viewport_rid())
	return elapsed + rendered if rendered > 0.0 else 0.0


## Milliseconds the graphics chip took for the last picture; 0 where it does not tell.
func _chip_took() -> float:
	return gpu_time(get_viewport())
