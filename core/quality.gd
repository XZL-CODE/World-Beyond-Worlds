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

var _said := ""                       ## the preference in force
var _late := 0.0                      ## seconds the picture has been slow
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
	_said = Save.prefs.quality
	use(PIXELS.get(_said, PIXELS.medium))


## Draws the world with this many pixels, and with as much grass and shadow as goes with that.
func use(many: float) -> void:
	pixels = clampf(many, LEAST, MOST)
	var w := get_window()
	var full := maxf(1.0, w.size.x * w.size.y)
	w.scaling_3d_mode = scaler()
	w.scaling_3d_scale = clampf(sqrt(pixels / full), 0.4, 1.0)
	var rich := 0 if pixels < 1.3e6 else (1 if pixels < 3.2e6 else 2)
	w.mesh_lod_threshold = [2.0, 1.0, 0.8][rich]
	RenderingServer.directional_shadow_atlas_set_size([2048, 4096, 4096][rich], true)
	RenderingServer.directional_soft_shadow_filter_set_quality([RenderingServer.SHADOW_QUALITY_SOFT_LOW, RenderingServer.SHADOW_QUALITY_SOFT_MEDIUM, RenderingServer.SHADOW_QUALITY_SOFT_HIGH][rich])
	var world := World.current
	if world and is_instance_valid(world) and world.grass:
		world.grass.amount = [0.6, 1.0, 1.25][rich]


## The preferences have changed; perhaps this one.
func prefer() -> void:
	if _said != Save.prefs.quality:
		fit()


## Settles on a size for the world that is open now.
func fit() -> void:
	_said = Save.prefs.quality
	_rest = 4.0
	_late = 0.0
	if PIXELS.has(Save.prefs.quality):
		use(PIXELS[Save.prefs.quality])
		return
	if DisplayServer.get_name() == "headless" or OS.has_environment("WBW_STAY"):
		return
	var sync := DisplayServer.window_get_vsync_mode()
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	var few := await _try(0.9e6)
	var many := await _try(2.2e6)
	DisplayServer.window_set_vsync_mode(sync)
	Engine.max_fps = Save.prefs.fps
	var each := maxf((many.y - few.y) / maxf(many.x - few.x, 1.0), 1.0e-7)       # milliseconds for one more pixel
	var bare := few.y - each * few.x
	use((goal() * SHARE - bare) / each)


## Milliseconds there are for one picture.
func goal() -> float:
	return 1000.0 / float(Save.prefs.fps if Save.prefs.fps > 0 else 60)


## x: pixels, y: milliseconds a picture takes with them, the middle one of many.
func _try(many: float) -> Vector2:
	use(many)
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
	_late = _late + delta if delta * 1000.0 > goal() * 1.2 else maxf(0.0, _late - delta * 0.7)
	if _late > 2.5:
		_late = 0.0
		_rest = 5.0
		if pixels > LEAST:
			use(pixels * STEP)
