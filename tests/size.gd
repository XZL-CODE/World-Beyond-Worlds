extends Node
## How large the world is drawn, over an hour of play on machines that are only numbers: the graphics chip is a formula here, and a
## screen shows what it has finished at its next beat. Do the pictures come in time, and are they as fine as they could be?
##   godot --headless --path . --fixed-fps 60 res://tests/size.tscn -- [part of a name]         about a minute; 1 when one of them does badly

## x, y: milliseconds the chip needs whatever the size, and for a million pixels
const MEDIUM := Vector2(4.0, 4.0)
const SLOW := Vector2(4.0, 6.0)
const FAST := Vector2(2.5, 1.6)

var _wrong := 0


class Machine:
	extends Quality
	var speed := MEDIUM
	var load := func(_t: float) -> float: return 1.0       ## so many times as much to draw as when the world opened
	var rest := func(_t: float) -> float: return 5.0       ## milliseconds everything but the chip takes
	var tells := 1.0                                       ## 0: it does not say how long it works. Below 1: it works no faster than to need that much of the time
	var wish := 60.0
	var beat := 120.0
	var t := 0.0

	func chip() -> float:
		return (speed.x + speed.y * minf(pixels, _whole()) / 1.0e6) * load.call(t)

	## What fit() would find with nothing in its way.
	func right() -> float:
		return clampf((goal() * SHARE - speed.x) / speed.y * 1.0e6, LEAST, MOST)

	func goal() -> float:
		return 1000.0 / wish

	func _chip_took() -> float:
		return 0.0 if tells == 0.0 else clampf(tells * goal() if tells < 1.0 else 0.0, chip(), chip() * 3.3)

	func _played() -> bool:
		return true

	func _whole() -> float:
		return 5.9e6


class MetalScreen:
	extends Machine
	var showing := true
	var playing := true
	var window := 12.0e6

	func _played() -> bool:
		return playing

	func drawn() -> bool:
		return showing

	func _whole() -> float:
		return window

	func _scale(_many: float) -> void:
		pass                                    # no Metal viewport in a headless test

	func frames(count: int, gpu: float, elapsed := 1.0 / 60.0) -> void:
		speed = Vector2(gpu, 0.0)
		for i in count:
			_process(elapsed)


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	Game.as_if("isles")
	Keys.bot = true
	OS.set_environment("WBW_STAY", "1")
	Save.prefs.quality = "auto"
	var part := " ".join(OS.get_cmdline_user_args())
	# name, chip, how it differs from an even hour, so much of the right size on the average, seconds of slow pictures, steps.
	# A larger size is tried every four minutes at least, which makes thirty steps in an hour that is a little too heavy all the time.
	var cases := [
		["an even hour", MEDIUM, {}, 1.0, 0, 1],
		["an even hour, slower chip", SLOW, {}, 1.0, 45, 36],
		["a place 1.45 times as heavy, from the fifth minute on", MEDIUM, {load = func(t: float) -> float: return 1.45 if t > 300.0 else 1.0}, 0.75, 50, 36],
		["warmer and slower for twenty minutes, then cool again", MEDIUM, {load = func(t: float) -> float: return 1.0 + 0.5 * clampf(t / 1200.0, 0.0, 1.0) - 0.5 * clampf((t - 2000.0) / 600.0, 0.0, 1.0)}, 0.8, 70, 24],
		["saving power for a quarter of an hour", MEDIUM, {load = func(t: float) -> float: return 1.8 if t > 600.0 and t < 1500.0 else 1.0}, 0.75, 100, 20],
		["four heavy spells of twelve seconds", MEDIUM, {load = func(t: float) -> float: return 2.2 if t < 1600.0 and fmod(t, 400.0) > 300.0 and fmod(t, 400.0) < 312.0 else 1.0}, 0.75, 60, 28],
		["heavy and light by turns", MEDIUM, {load = func(t: float) -> float: return 1.7 if fmod(t, 6.0) < 3.0 else 1.0}, 0.6, 55, 36],
		["now and then a long picture", MEDIUM, {rest = func(t: float) -> float: return 60.0 if fmod(t, 4.0) < 0.02 else (1300.0 if fmod(t, 60.0) < 0.02 else 5.0)}, 1.0, 9999, 1],
		["everything but the chip is slow for a minute", MEDIUM, {rest = func(t: float) -> float: return 25.0 if t > 120.0 and t < 180.0 else 5.0}, 0.75, 70, 16],
		["everything but the chip is slow all the time", MEDIUM, {rest = func(_t: float) -> float: return 25.0}, 0.75, 70, 40],
		["another program has the computer for 3.5 s every minute", MEDIUM, {rest = func(t: float) -> float: return 25.0 if fmod(t, 60.0) > 56.5 else 5.0}, 0.75, 70, 70],
		["another program has the computer for 3.5 s every 4 minutes", MEDIUM, {rest = func(t: float) -> float: return 25.0 if fmod(t, 240.0) > 236.5 else 5.0}, 0.75, 70, 40],
		["one picture in eighteen comes too late", MEDIUM, {rest = func(_t: float) -> float: return 33.0 if randf() < 0.055 else 5.0}, 0.75, 70, 60],
		["the same every 100 s, and a heavy place from the fourth minute on", MEDIUM, {rest = func(t: float) -> float: return 25.0 if fmod(t, 100.0) > 96.5 else 5.0, load = func(t: float) -> float: return 1.9 if t > 200.0 else 1.0}, 0.4, 70, 60],
		["the same every 4 minutes, and a heavy place after half an hour", MEDIUM, {rest = func(t: float) -> float: return 25.0 if fmod(t, 240.0) > 236.5 else 5.0, load = func(t: float) -> float: return 1.6 if t > 1800.0 else 1.0}, 0.6, 70, 60],
		["everything but the chip is slow for twenty minutes, then a heavy place", MEDIUM, {rest = func(t: float) -> float: return 25.0 if t > 300.0 and t < 1500.0 else 5.0, load = func(t: float) -> float: return 1.7 if t > 1600.0 else 1.0}, 0.6, 70, 60],
		["another program by turns, half a minute each, then a heavy place", MEDIUM, {rest = func(t: float) -> float: return 25.0 if t < 1800.0 and fmod(t, 60.0) > 30.0 else 5.0, load = func(t: float) -> float: return 1.6 if t > 1830.0 else 1.0}, 0.5, 70, 110],
		["slow moments at any time, light and heavy places by turns", MEDIUM, {rest = _moments(3), load = _places(3)}, 0.5, 200, 90],
		["the same with other luck", MEDIUM, {rest = _moments(7), load = _places(7)}, 0.5, 200, 90],
		["another program for 20 s every 5 minutes, in a heavy place", MEDIUM, {rest = func(t: float) -> float: return 30.0 if fmod(t, 300.0) > 280.0 else 5.0, load = func(t: float) -> float: return 1.6 if t > 300.0 else 1.0}, 0.5, 450, 130],
		["another program that is just as slow as the heavy place itself", MEDIUM, {rest = func(t: float) -> float: return 22.0 if fmod(t, 300.0) > 280.0 else 5.0, load = func(t: float) -> float: return 1.6 if t > 300.0 else 1.0}, 0.5, 450, 130],
		["places that get heavier and heavier, every ten minutes", MEDIUM, {load = func(t: float) -> float: return [1.0, 1.0, 1.0, 1.0, 1.0, 1.35, 1.75, 2.6, 2.6, 2.6, 2.6, 2.6, 1.0, 1.0, 1.0][int(fmod(t, 600.0) / 40.0)]}, 0.6, 9999, 100],
		["fit() met a busy moment", FAST, {begins = 0.9e6}, 0.5, 5, 8],
		["a wish for 120 pictures", FAST, {wish = 120.0}, 0.9, 30, 16],
	]
	for beat: float in [120.0, 60.0]:
		for tells: float in [1.0, 0.7, 0.0]:
			print("a screen of %d pictures a second; the chip %s" % [beat, "does not say how long it works" if tells == 0.0 else ("says how long it works" if tells == 1.0 else "saves power: it always works for most of the time")])
			for c: Array in cases:
				# a chip that saves power hides that it could do more, and the wish of 120 needs a screen for it
				if (not part.is_empty() and part not in c[0]) or (tells == 0.7 and c[2].has("begins")) or (beat < 120.0 and c[2].has("wish")):
					continue
				_hour(c, beat, tells)
				await get_tree().process_frame
	_high()
	_chosen()
	print("all in order" if _wrong == 0 else "WRONG: %d" % _wrong)
	get_tree().quit(1 if _wrong else 0)


func _high() -> void:
	Save.prefs.quality = "high"
	var q := MetalScreen.new()
	q.wish = 120.0
	add_child(q)
	q.set_process(false)
	q._metal_high = true
	q._draw(Quality.PIXELS.high)
	q._look_again(0.0)
	q.frames(60, 14.0)
	q.frames(1, 50.0, 0.05)
	q.frames(60, 14.0)
	q.frames(60, 7.0, 0.03)
	q.showing = false
	q.frames(60, 28.0, 0.03)
	q.showing = true
	q.playing = false
	q.frames(60, 28.0, 0.03)
	q.playing = true
	q.frames(60, 0.0, 0.03)
	q.photograph(true)
	q.frames(60, 31.0, 0.032)
	q.photograph(false)
	_expect(q.pixels == Quality.PIXELS.high, "High ignores stalls, missing timings and hidden views")

	q.frames(70, 31.0, 0.032)
	var least := q.window * Quality.METAL_SCALE * Quality.METAL_SCALE
	_expect(q.pixels == least, "High respects the maximum enlargement of a large window")
	q.window = 3840.0 * 2160.0
	q._draw(q.pixels)
	q.frames(70, 31.0, 0.032)
	_expect(q.pixels == Quality.METAL_LEAST, "High reacts to sustained GPU load and stops at the minimum")
	_expect(q._shaded == 4096, "Changing the 3D size keeps High shadows")
	q.frames(90, 7.0)
	_expect(q.pixels == Quality.METAL_LEAST, "High waits before raising resolution")
	q.window = 1.6e6
	q.frames(480, 7.0)
	_expect(q.pixels == q.window, "High recovers to the window size")
	q.window = 5.9e6
	q.frames(720, 7.0)
	_expect(q.pixels == Quality.PIXELS.high, "High recovers to its full pixel budget")
	q.wish = 30.0
	q._draw(q.pixels)
	q.frames(90, 26.0, 1.0 / 30.0)
	_expect(q.pixels == Quality.PIXELS.high, "High respects a lower frame cap")
	q.wish = 60.0
	q.frames(90, 26.0, 1.0 / 30.0)
	_expect(q.pixels < Quality.PIXELS.high, "High follows a faster display after a move")
	Save.prefs.quality = "medium"
	q.use(Quality.PIXELS.medium)
	q.frames(90, 40.0, 0.04)
	_expect(not q._metal_high and q.pixels == Quality.PIXELS.medium, "Medium stays fixed after High")
	q.free()
	Save.prefs.quality = "auto"


func _expect(good: bool, what: String) -> void:
	print("ok    " if good else "WRONG ", what)
	if not good:
		_wrong += 1


## Whoever has chosen a size that is too much is told so once, after a while; nobody else is.
func _chosen() -> void:
	for c: Array in [["high", 1.0, 34.0, 0.0, true], ["high", 1.0, 17.0, 0.0, false], ["high", 1.0, 17.0, 4.0, false], ["medium", 1.0, 25.0, 0.0, true], ["low", 1.0, 34.0, 0.0, false], ["auto", 1.0, 34.0, 0.0, false]]:
		var q := Machine.new()
		add_child(q)
		q.set_process(false)
		Save.prefs.quality = c[0]
		var t := 0.0
		var when := -1.0
		while t < 300.0:
			var d: float = (34.0 if fmod(t, 30.0) < c[3] else c[2]) / 1000.0
			q._process(d)
			t += d
			if q._told and when < 0.0:
				when = t
		var good := (when > 15.0 and when < 60.0) if c[4] else when < 0.0
		print("%s %s, %d ms a picture, slow for %d s of every 30: %s" % ["ok   " if good else "WRONG", c[0], c[2], c[3], "told after %d s" % when if when > 0.0 else "nothing said"])
		_wrong += int(not good)
		q.free()
	Save.prefs.quality = "auto"


## Another program that has the computer for a few seconds, seldom for a minute, every few minutes.
func _moments(luck: int) -> Callable:
	var r := RandomNumberGenerator.new()
	r.seed = luck
	var from := PackedFloat32Array([0.0])
	var till := PackedFloat32Array([0.0])
	while from[-1] < 3600.0:
		from.append(till[-1] - log(maxf(r.randf(), 0.001)) * 150.0)
		till.append(from[-1] + clampf(-log(maxf(r.randf(), 0.001)) * 6.0, 0.5, 60.0))
	return func(t: float) -> float: return 30.0 if t < till[from.bsearch(t, false) - 1] else 5.0


## A light place, a heavy one, a light one, a few minutes in each.
func _places(luck: int) -> Callable:
	var r := RandomNumberGenerator.new()
	r.seed = luck
	var from := PackedFloat32Array([0.0])
	var load := PackedFloat32Array([1.0])
	while from[-1] < 3600.0:
		from.append(from[-1] + r.randf_range(60.0, 400.0))
		load.append(r.randf_range(0.85, 1.1) if from.size() % 2 else r.randf_range(1.25, 1.9))
	return func(t: float) -> float: return load[from.bsearch(t, false) - 1]


## Up to three pictures are under way at once: one is being made ready, one is with the chip, and one waits for the screen.
func _hour(c: Array, beat: float, tells: float) -> void:
	var q := Machine.new()
	seed(5)
	add_child(q)
	q.set_process(false)
	q.speed = c[1]
	q.beat = beat
	q.tells = tells
	for k: String in c[2]:
		if k != "begins":
			q.set(k, c[2][k])
	q.use(c[2].get("begins", q.right()))
	var tick := 1000.0 / beat
	var begun := 0.0                 # milliseconds: when the last picture was begun, when the chip was done with it, when it was shown,
	var done := Vector2.ZERO         # and the one before
	var shown := Vector2.ZERO
	var was := q.pixels
	var steps := 0
	var slow := 0.0
	var sum := 0.0
	while q.t < 3600.0:
		var begin := maxf(maxf(begun + q.rest.call(q.t), begun + 1000.0 / q.wish), maxf(done.y, shown.y))
		var ready := maxf(done.x, begin + q.rest.call(q.t)) + q.chip()
		var next := maxf(ready if beat > 100.0 else ceilf(ready / tick - 0.001) * tick, shown.x + tick)      # the faster screen waits for a picture
		done = Vector2(ready, done.x)
		shown = Vector2(next, shown.x)
		var took := (begin - begun) / 1000.0
		begun = begin
		q.t = begin / 1000.0
		q._process(took)
		sum += q.pixels * took
		if took * 1000.0 > q.goal() * 1.05 and q.chip() > q.goal():
			slow += took
		if q.pixels != was:
			was = q.pixels
			steps += 1
	var mean := sum / q.t
	var fine: bool = mean >= float(c[3]) * q.right() * 0.99 and slow <= float(c[4]) and steps <= int(c[5])
	_wrong += 0 if fine else 1
	print("  %s  %-54s %.2f million pixels would be right, %.2f on the average, %.2f in the end, %2d steps, too slow for %.0f s" % ["ok   " if fine else "WRONG", c[0], q.right() / 1.0e6, mean / 1.0e6, q.pixels / 1.0e6, steps, slow])
	q.free()
