extends RefCounted
## Makes the land of a mote world from a seed: one of twelve shapes, its ways, its places and what grows where.
##   var maker := MoteLand.new(seed);  var land := maker.make("crater", Moods.ALL.pine)
## Runs on a thread. x is to the right and -z ahead of someone arriving; every shape may also come mirrored.
## Places: arrival, landmark, nest (the next keepsake), out (the thread of light), look (a view), open (room for things), spot_0 .. spot_n (all within reach).

const SPAN := 320.0
const SIZE := 513
const ROUGH := 257                    ## samples of the first shape, before it is drawn finer
const STEP := SPAN / (ROUGH - 1)
const SHAPES: Array[String] = ["peak", "twins", "bay", "gorge", "table", "ring", "isles", "crater", "terraces", "pillars", "spiral", "hollow"]
const RISE := 0.40                    ## the steepest a way gets
const SPOTS := 15
const OPEN := Vector2(6.6, 15.0)      ## the open place is level so far out, and the ground is its own again from there
const SHORE := 1.9                    ## metres above the water at which one arrives: grass grows there, and no stones

class Path:
	var points := PackedVector2Array()
	var heights := PackedFloat32Array()   ## NAN where the ground decides
	var half := 2.0
	var bank := 1.05                      ## how steeply the ground beside it is cut away or heaped up

var rng := RandomNumberGenerator.new()
var shape := ""
var wet := true                       ## has water or cloud at y 0 round it
var bed := -7.0                       ## how deep the ground lies outside

var _h := PackedFloat32Array()        # ROUGH x ROUGH heights
var _near := PackedFloat32Array()     # metres to the nearest way
var _way_y := PackedFloat32Array()
var _way_bank := PackedFloat32Array()
var _paths: Array[Path] = []
var _pads: Array[Vector4] = []        # x, z, radius, height
var _mirror := 1.0
var _coast := FastNoiseLite.new()
var _grain := FastNoiseLite.new()
var _r := 70.0                        # how wide the land is
var _c := Vector2.ZERO                # the middle of what rises
var _tall := 30.0
var _discs: Array[Vector4] = []       # x, z, radius, height
var _landmark := Vector2.ZERO
var _look := Vector2.ZERO
var _grown := 1.0                     # how much larger than usual all plants are
var _land: LandData


func _init(seed_value: int) -> void:
	rng.seed = seed_value
	_coast.seed = rng.randi() & 0xFFFF
	_coast.frequency = 0.017
	_coast.fractal_octaves = 3
	_grain.seed = rng.randi() & 0xFFFF
	_grain.frequency = 0.06
	_grain.fractal_octaves = 3


func make(shape_name: String, mood: Dictionary, wide := 1.0) -> LandData:
	shape = shape_name
	_grown = wide
	var around: String = mood.get("around", "water")
	wet = around != "land"
	bed = -2.4 if around == "cloud" else -7.0
	_mirror = 1.0 if rng.randf() < 0.5 else -1.0
	call("_plan_" + shape)
	_raise_ground(mood)
	for p in _paths:
		_level(p)
	_cut_ways()
	_set_pads()
	_land = LandData.new()
	_land.span = SPAN
	_land.size = SIZE
	_land.cell = SPAN / (SIZE - 1)
	_refine(mood)
	_name_places()
	_level_open()
	_finish()
	_cover(mood)
	_plant(mood, wide)
	return _land


## ------------------------------------------------------------------ twelve shapes: what they are made of and how one walks there

func _plan_peak() -> void:
	_r = rng.randf_range(64, 74)
	_c = Vector2(rng.randf_range(4, 14), -14)
	_tall = rng.randf_range(27, 36)
	_landmark = _c
	_look = _c + Vector2(-26, 20)
	_way([Vector2(-6, 60), Vector2(-2, 46)] + _round(_c, 37.0, 8.0, 75.0, 1.45, 18) + [_c])


func _plan_twins() -> void:
	_r = rng.randf_range(68, 76)
	_c = Vector2(-20, -20)
	_tall = rng.randf_range(24, 31)
	_landmark = _c
	_look = Vector2(28, -6)
	_way([Vector2(8, 62), Vector2(2, 40), Vector2(4, 14)] + _round(_c, 28.0, 8.0, 40.0, 1.05, 13) + [_c])
	_way([Vector2(4, 14), Vector2(22, 24), Vector2(42, 8), Vector2(38, -14), Vector2(24, -18), _look])


func _plan_bay() -> void:
	_r = 74.0
	_c = Vector2(46, 38)
	_tall = rng.randf_range(9, 14)
	_landmark = _c
	_look = Vector2(-6, -62)
	var p: Array = [Vector2(-47, 47)]
	for i in 11:
		p.append(Vector2.from_angle(PI * (0.86 + 0.128 * i)) * 55.0 + Vector2(0, 4))
	_way(p + [_c])
	_way([Vector2(-22, -45), _look])


func _plan_gorge() -> void:
	_r = 77.0
	_tall = rng.randf_range(17, 24)
	_landmark = Vector2(0, -51)
	_look = Vector2(27, -4)
	var p: Array = [Vector2(4, 64)]
	for z in [46, 34, 22, 10, -2, -14, -26, -38]:
		p.append(Vector2(_bend(z), z))
	_way(p + [_landmark])
	_way([Vector2(4, 50), Vector2(26, 50), Vector2(50, 34), Vector2(54, 8), Vector2(44, -14), _look], 1.8)


func _plan_table() -> void:
	_r = rng.randf_range(66, 74)
	_c = Vector2(rng.randf_range(-6, 6), -13)
	_tall = rng.randf_range(13, 18)
	_landmark = _c + Vector2(0, -6)
	_look = _c + Vector2(-15, 9)
	var ramp := _round(_c, 35.0, 28.5, 60.0, 0.62, 12)
	var y := PackedFloat32Array([NAN, NAN])
	for i in ramp.size():
		y.append(lerpf(3.0, _tall + 2.6, i / 11.0))
	y.append_array([NAN, NAN])
	_way([Vector2(-10, 61), Vector2(4, 44)] + ramp + [_c + (ramp[11] - _c) * 0.55, _landmark], 2.1, y)
	_way([_landmark, _look], 1.6)


func _plan_ring() -> void:
	_r = 47.0
	_c = Vector2(0, -2)
	_tall = rng.randf_range(8, 13)
	_landmark = _c
	_look = _c + Vector2.from_angle(-PI * 0.5) * _r
	_way([Vector2(0, 60), Vector2(3, 46), Vector2(-3, 30), Vector2(1, 16), _c])
	_way([Vector2(3, 46)] + _round(_c, _r, _r, 78.0, 0.98, 26) + [Vector2(3, 46)], 1.8)


func _plan_isles() -> void:
	_discs = [Vector4(0, 57, 15, 0), Vector4(-32, 38, 14, 3), Vector4(-50, 4, 17, 6), Vector4(-26, -22, 13, 2), Vector4(4, 10, 17, 4), Vector4(38, 26, 14, 2), Vector4(52, -10, 15, 7), Vector4(12, -44, 22, 13)]
	for i in range(1, 8):
		_discs[i].x += rng.randf_range(-4, 4)
		_discs[i].y += rng.randf_range(-4, 4)
	var m: Array = _discs.map(func(d: Vector4) -> Vector2: return Vector2(d.x, d.y))
	_landmark = m[7]
	_look = m[6]
	_way([m[0], Vector2(-6, 34), m[4], Vector2(12, -14), m[7]])
	_way([m[0], m[1], m[2], m[3], m[4]])
	_way([m[4], m[5], m[6], m[7]])


func _plan_crater() -> void:
	_r = 71.0
	_c = Vector2(0, -8)
	_tall = rng.randf_range(12, 18)
	_landmark = _c
	_look = _c + Vector2.from_angle(-PI * 0.42) * 33.0
	_way([Vector2(-4, 60), Vector2(14, 48)] + _round(_c, 44.0, 33.0, 48.0, 0.2, 5) + _round(_c, 30.0, 16.0, 128.0, 0.34, 6) + [_c])
	_way(_round(_c, 33.0, 33.0, 118.0, 0.55, 12), 1.8)


func _plan_terraces() -> void:
	_r = 75.0
	_tall = rng.randf_range(2.3, 3.1)
	_landmark = Vector2(rng.randf_range(-8, 8), -46)
	_look = Vector2(-30, -26)
	_way([Vector2(0, 63), Vector2(-4, 48), Vector2(-30, 32), Vector2(-8, 22), Vector2(28, 12), Vector2(38, 0), Vector2(8, -6), Vector2(-28, -12), Vector2(-34, -24), Vector2(-14, -30), _landmark])


func _plan_pillars() -> void:
	_r = 73.0
	_c = Vector2(rng.randf_range(-6, 6), -18)
	_tall = rng.randf_range(16, 22)
	_landmark = _c
	_look = Vector2(-34, 14)
	_discs = [Vector4(_c.x, _c.y, 13.5, _tall)]
	for i in 40:
		var p := Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(20, 64)
		var r := rng.randf_range(3.0, 5.6)
		var clear := p.distance_to(_c) > r + 24.0 and p.distance_to(Vector2(0, 62)) > r + 13.0 and absf(p.x - 3.0) > r + 4.0 and p.distance_to(_look) > r + 8.0
		for d in _discs:
			clear = clear and p.distance_to(Vector2(d.x, d.y)) > r + d.z + 4.0
		if clear and _discs.size() < 11:
			_discs.append(Vector4(p.x, p.y, r, rng.randf_range(6, 21)))
	# the way winds up round the great one and bends in over its top while it still climbs: no sharp turn beside the drop
	var climb := _round(_c, 19.5, 16.2, 70.0, 0.86, 19) + _round(_c, 14.4, 5.0, 104.0, 0.16, 4)
	var y := PackedFloat32Array([NAN, NAN, NAN])
	for i in climb.size():
		y.append(lerpf(2.6, _tall + 2.8, minf(i / 19.0, 1.0)))
	y.append(NAN)
	_way([Vector2(0, 62), Vector2(3, 44), Vector2(4, 22)] + climb + [_c], 2.0, y, 4.5)
	_way([Vector2(3, 44), Vector2(-16, 30), _look], 1.6)


func _plan_spiral() -> void:
	_r = 60.0
	_c = Vector2(0, -2)
	_tall = rng.randf_range(17, 24)
	_landmark = _c
	_look = _c + Vector2(-37, -2)
	var p := _round(_c, _r, 7.0, 90.0, 1.5, 32)
	var y := PackedFloat32Array()
	for i in p.size():
		y.append(lerpf(1.3, _tall, pow(i / 31.0, 1.25)))
	y.append(_tall)
	_way(p + [_c], 3.0, y, 0.85)


func _plan_hollow() -> void:
	_c = Vector2(0, -6)
	_tall = rng.randf_range(17, 25)
	_landmark = _c
	_look = Vector2(-50, -34)
	_way([Vector2(8, 78), Vector2(20, 66), Vector2(42, 48), Vector2(38, 26), Vector2(18, 24), Vector2(4, 14), _c])
	_way([Vector2(18, 24), Vector2(-22, 26), Vector2(-44, 6), _look], 1.7)


## Where the gorge runs.
func _bend(z: float) -> float:
	return 8.5 * sin(z * 0.062)


## x: metres from the shore inwards, y: how much higher than the low ground
func _at(x: float, z: float) -> Vector2:
	match shape:
		"peak":
			var d := Vector2(x - _c.x, z - _c.y).length()
			return Vector2(_r - Vector2(x, z).length(), _tall * exp(-pow(d / 20.0, 1.7)))
		"twins":
			var d := Vector2(x - _c.x, z - _c.y).length()
			var e := Vector2(x - 28.0, z + 6.0).length()
			return Vector2(_r - Vector2(x, z).length(), maxf(_tall * exp(-pow(d / 17.0, 1.7)), _tall * 0.62 * exp(-pow(e / 13.0, 1.8))))
		"bay":
			var d := Vector2(x - _c.x, z - _c.y).length()
			var r := Vector2(x, z).length()
			var back := 10.0 * exp(-pow((r - 62.0) / 9.0, 2.0)) * smoothstep(10.0, -30.0, z)
			return Vector2(minf(_r - r, Vector2(x, z - 36.0).length() - 37.0), maxf(_tall * exp(-pow(d / 15.0, 2.0)), back))
		"gorge":
			var w := absf(x - _bend(z))
			return Vector2(_r - Vector2(x, z).length(), _tall * smoothstep(4.0, 12.0, w) * smoothstep(50.0, 26.0, w) * smoothstep(52.0, 36.0, z) * smoothstep(-40.0, -26.0, z))
		"table":
			var d := Vector2(x - _c.x, z - _c.y).length()
			return Vector2(_r - Vector2(x, z).length(), _tall * smoothstep(28.0, 23.5, d))
		"ring":
			var p := Vector2(x - _c.x, z - _c.y)
			var d := p.length()
			var north := 0.55 - 0.5 * p.y / maxf(d, 1.0)
			return Vector2(maxf(15.5 - absf(d - _r), 15.0 - d), _tall * north * exp(-pow((d - _r) / 8.0, 2.0)))
		"isles":
			var f := -60.0
			var up := 0.0
			for q in _discs:
				var d := sqrt((x - q.x) * (x - q.x) + (z - q.y) * (z - q.y))
				if d < q.z * 1.6:
					up = maxf(up, q.w * smoothstep(q.z, q.z * 0.2, d))
				f = maxf(f, q.z - d)
			return Vector2(f, up)
		"crater":
			var p := Vector2(x - _c.x, z - _c.y)
			var d := p.length()
			var high := _tall * (0.8 - 0.25 * p.y / maxf(d, 1.0))
			return Vector2(_r - Vector2(x, z).length(), high * exp(-pow((d - 33.0) / 10.5, 2.0)) - 7.0 * smoothstep(25.0, 17.0, d))
		"terraces":
			var t := (40.0 - z + x * 0.12) / 11.5
			var i := floorf(t)
			return Vector2(_r - Vector2(x, z).length(), _tall * clampf(i + smoothstep(0.74, 1.0, t - i), 0.0, 7.0))
		"pillars":
			var up := 0.0
			for q in _discs:
				var d := (x - q.x) * (x - q.x) + (z - q.y) * (z - q.y)
				if d < (q.z + 3.0) * (q.z + 3.0):
					up = maxf(up, q.w * smoothstep(q.z + 1.8, q.z - 0.8, sqrt(d)))
			return Vector2(_r - Vector2(x, z).length(), up)
		"spiral":
			return Vector2(minf(68.0 - Vector2(x, z).length(), 6.0) - 11.0, 0.0)
	var r := Vector2(x - _c.x, z - _c.y).length()
	return Vector2(40.0, _tall * smoothstep(24.0, 92.0, r) - 6.0 * smoothstep(26.0, 17.0, r))


## ------------------------------------------------------------------ ways

## Points on a winding line round c: from a radius to a radius, starting at an angle in degrees (90 is towards the arrival).
func _round(c: Vector2, from: float, to: float, angle: float, turns: float, n: int) -> Array:
	var out: Array = []
	for i in n:
		var k := i / (n - 1.0)
		out.append(c + Vector2.from_angle(deg_to_rad(angle) - k * turns * TAU) * lerpf(from, to, k))
	return out


func _way(points: Array, half := 2.0, heights := PackedFloat32Array(), bank := 1.05) -> void:
	var p := Path.new()
	p.half = half
	p.bank = bank
	var free := heights.is_empty()
	# drawn as one curve, a point every two metres
	for i in points.size() - 1:
		var a: Vector2 = points[maxi(i - 1, 0)]
		var b: Vector2 = points[i]
		var c: Vector2 = points[i + 1]
		var d: Vector2 = points[mini(i + 2, points.size() - 1)]
		var n := maxi(ceili(b.distance_to(c) / 2.0), 1)
		for k in n:
			var t := float(k) / n
			p.points.append(b.cubic_interpolate(c, a, d, t))
			p.heights.append(NAN if free else lerpf(heights[i], heights[i + 1], t))
	p.points.append(points[-1])
	p.heights.append(NAN if free else heights[-1])
	_paths.append(p)


## Gives a way its heights: the ground's own, smoothed, never steeper than feet like it, never under water.
func _level(p: Path) -> void:
	var n := p.points.size()
	var least := 0.55 if wet else -1.0
	var free := PackedByteArray()
	var y := PackedFloat32Array()
	for i in n:
		free.append(1 if is_nan(p.heights[i]) else 0)
		y.append(maxf(_rough_y(p.points[i]), least) if free[i] else p.heights[i])
	for turn in 6:
		for i in range(1, n - 1):
			if free[i]:
				y[i] = (y[i - 1] + y[i] * 2.0 + y[i + 1]) * 0.25
	if p == _paths[0] and wet:
		y[0] = maxf(y[0], SHORE)
	# it begins and ends level, as wide as the places there, and a side way crosses the others at their height
	var level := 9.6 if p == _paths[0] else 3.4
	var pin := PackedByteArray()
	pin.resize(n)
	for q: Path in _paths.slice(0, _paths.find(p)):
		for i in n:
			var near := 2.6
			for k in q.points.size():
				var d := q.points[k].distance_to(p.points[i])
				if d < near:
					near = d
					pin[i] = 1
					y[i] = q.heights[k]
	for i in n:
		if p == _paths[0]:
			if p.points[i].distance_to(p.points[0]) < 5.0:
				pin[i] = 1
				y[i] = y[0]
		elif p.points[i].distance_to(_landmark) < 9.6:
			pin[i] = 1
			y[i] = _paths[0].heights[-1]
	for turn in 4:
		for i in range(1, n):
			if not pin[i]:
				var most := RISE * p.points[i].distance_to(p.points[i - 1])
				y[i] = maxf(clampf(y[i], y[i - 1] - most, y[i - 1] + most), least)
		if not pin[n - 1]:
			for i in n:
				if p.points[i].distance_to(p.points[n - 1]) < level and not pin[i]:
					y[i] = y[n - 1]
		for i in range(n - 2, -1, -1):
			if not pin[i]:
				var most := RISE * p.points[i].distance_to(p.points[i + 1])
				y[i] = maxf(clampf(y[i], y[i + 1] - most, y[i + 1] + most), least)
	p.heights = y


func _rough_y(p: Vector2) -> float:
	var i := clampi(roundi((p.x + SPAN * 0.5) / STEP), 0, ROUGH - 1)
	var j := clampi(roundi((p.y + SPAN * 0.5) / STEP), 0, ROUGH - 1)
	return _h[j * ROUGH + i]


## ------------------------------------------------------------------ ground

func _raise_ground(mood: Dictionary) -> void:
	_h.resize(ROUGH * ROUGH)
	var dunes: float = mood.get("dunes", 0.0)
	var warp := 9.0 if shape != "isles" else 4.0
	for j in ROUGH:
		var z := j * STEP - SPAN * 0.5
		for i in ROUGH:
			var x := i * STEP - SPAN * 0.5
			var far := x * x + z * z
			if wet and far > 10800.0 and shape != "hollow":
				_h[j * ROUGH + i] = bed
				continue
			var n := _coast.get_noise_2d(x, z)
			var a := _at(x, z)
			var f := a.x + n * warp
			var y := a.y * (1.0 + n * 0.22)
			if wet:
				if f < 0.0:
					y = maxf(f * 0.34, bed) + minf(a.y, 0.0)
				else:
					y = minf(f * 0.15, 1.1) + smoothstep(4.0, 17.0, f) * (2.0 + n * 1.6) + y * smoothstep(1.0, 12.0, f)
			else:
				y = y * smoothstep(-4.0, 10.0, f) + 1.6 * smoothstep(-10.0, 12.0, f) + n * 1.2
			if dunes > 0.0:
				var w := 1.0 - absf(_coast.get_noise_2d(x * 1.7 + 500.0, z * 0.8))
				y += dunes * w * w * w * (1.0 - 0.8 * smoothstep(2.0, 12.0, a.y)) * (smoothstep(0.0, 10.0, f) if wet else 1.0)
			_h[j * ROUGH + i] = y


func _cut_ways() -> void:
	_near.resize(ROUGH * ROUGH)
	_near.fill(99.0)
	_way_y.resize(ROUGH * ROUGH)
	_way_bank.resize(ROUGH * ROUGH)
	for p in _paths:
		var wide := 26.0 if p.bank < 1.0 else 8.0
		for s in p.points.size() - 1:
			var a := p.points[s]
			var b := p.points[s + 1]
			var ab := b - a
			var long := maxf(ab.length_squared(), 0.01)
			for j in range(maxi(int((minf(a.y, b.y) - wide + SPAN * 0.5) / STEP), 0), mini(int((maxf(a.y, b.y) + wide + SPAN * 0.5) / STEP) + 2, ROUGH)):
				var z := j * STEP - SPAN * 0.5
				for i in range(maxi(int((minf(a.x, b.x) - wide + SPAN * 0.5) / STEP), 0), mini(int((maxf(a.x, b.x) + wide + SPAN * 0.5) / STEP) + 2, ROUGH)):
					var q := Vector2(i * STEP - SPAN * 0.5, z)
					var t := clampf((q - a).dot(ab) / long, 0.0, 1.0)
					var d := q.distance_to(a + ab * t) - p.half
					var k := j * ROUGH + i
					if d < _near[k]:
						_near[k] = d
						_way_y[k] = lerpf(p.heights[s], p.heights[s + 1], t)
						_way_bank[k] = p.bank
	for k in _h.size():
		if _near[k] < 30.0:
			var give := maxf(_near[k] - 0.6, 0.0) * _way_bank[k]
			_h[k] = clampf(_h[k], _way_y[k] - give, _way_y[k] + give)


## Level places to stand: where one arrives, where the landmark is, where one looks from.
func _set_pads() -> void:
	var main := _paths[0]
	var least := 1.0 if wet else -1.0
	_pads.append(Vector4(main.points[0].x, main.points[0].y, 4.5, maxf(main.heights[0], least)))
	_pads.append(Vector4(_landmark.x, _landmark.y, 9.0, maxf(main.heights[-1], least + 0.4)))
	if shape != "isles":
		_pads.append(Vector4(_look.x, _look.y, 3.0, maxf(_rough_y(_look), least + 0.4)))
	for p in _pads:
		# round the arrival it falls and rises gently: the first look goes over a meadow, not up a bank
		var bank := 0.32 if p == _pads[0] else 1.1
		var soft := 22.0 if p == _pads[0] else 12.0
		var wide := p.z + soft
		for j in range(maxi(int((p.y - wide + SPAN * 0.5) / STEP), 0), mini(int((p.y + wide + SPAN * 0.5) / STEP) + 2, ROUGH)):
			for i in range(maxi(int((p.x - wide + SPAN * 0.5) / STEP), 0), mini(int((p.x + wide + SPAN * 0.5) / STEP) + 2, ROUGH)):
				var d := Vector2(i * STEP - SPAN * 0.5 - p.x, j * STEP - SPAN * 0.5 - p.y).length() - p.z
				if d < soft:
					var k := j * ROUGH + i
					var give := maxf(d, 0.0) * bank * (1.0 + 2.5 * smoothstep(10.0, 22.0, d))
					if _near[k] > 5.0 or d < 0.0:
						_h[k] = clampf(_h[k], p.w - give, p.w + give)
						_near[k] = minf(_near[k], maxf(d, 0.5))


## Draws the shape at its full size, with ledges in the rock and small unevenness off the ways.
func _refine(mood: Dictionary) -> void:
	var img := Image.create_from_data(ROUGH, ROUGH, false, Image.FORMAT_RF, _mirrored(_h).to_byte_array())
	img.resize(SIZE, SIZE, Image.INTERPOLATE_CUBIC)
	var h := img.get_data().to_float32_array()
	var ways := _mirrored(_near)
	_near = ways
	var ledge: float = mood.get("ledges", 0.6)
	var rough: float = mood.get("rough", 0.5)
	for j in SIZE:
		var z := j * _land.cell - SPAN * 0.5
		for i in SIZE:
			var k := j * SIZE + i
			var y := h[k]
			if y < -2.5:
				continue
			var off := clampf((ways[(j >> 1) * ROUGH + (i >> 1)] - 0.5) * 0.4, 0.0, 1.0)
			if off <= 0.0:
				continue
			var n := _grain.get_noise_2d(i * _land.cell, z)
			var up := y + n * 1.5
			if up > 3.5 and i > 1 and i < SIZE - 2:
				# only where it is steep already
				var steep := smoothstep(0.55, 1.1, (absf(h[k + 2] - h[k - 2]) + absf(h[mini(k + 2 * SIZE, h.size() - 1)] - h[maxi(k - 2 * SIZE, 0)])) / (4.0 * _land.cell))
				if steep > 0.0:
					var t := up / 3.3
					var base := floorf(t)
					y = lerpf(y, (base + smoothstep(0.5, 0.95, t - base)) * 3.3, ledge * off * steep)
			h[k] = y + n * rough * off
	_land.heights = h


func _mirrored(a: PackedFloat32Array) -> PackedFloat32Array:
	if _mirror > 0.0:
		return a
	var out := PackedFloat32Array()
	for j in ROUGH:
		var row := a.slice(j * ROUGH, (j + 1) * ROUGH)
		row.reverse()
		out.append_array(row)
	return out


## ------------------------------------------------------------------ places

func _name_places() -> void:
	var arrive := _spot_at(_paths[0].points[0])
	var mark := _spot_at(_landmark)
	_land.places.arrival = {p = arrive, yaw = atan2(arrive.x - mark.x, arrive.z - mark.z)}
	_land.places.landmark = {p = mark, yaw = atan2(mark.x - arrive.x, mark.z - arrive.z)}
	_land.places.look = {p = _spot_at(_look), yaw = 0.0}
	var line := _paths[0].points
	var back := Vector2(line[maxi(line.size() - 6, 0)].x * _mirror, line[maxi(line.size() - 6, 0)].y) - Vector2(mark.x, mark.z)
	for side: float in [-1.0, 1.0]:
		var d := back.normalized().rotated(side * 0.75) * 7.2
		_land.places["nest" if side < 0.0 else "out"] = {p = _land.ground(mark.x + d.x, mark.z + d.y), yaw = 0.0}
	var spots := _reached(arrive)
	# the most open of them, high but not far out, is kept clear for whatever needs room. The ground there is made level for fifteen metres
	# around, see _level_open(): that must not bite into a way that climbs past it, nor into the place the landmark stands on
	var firm := PackedVector3Array()
	for p in _paths:
		for q in p.points:
			firm.append(_spot_at(q))
	for i in 12:
		firm.append(_spot_at(_landmark + Vector2.from_angle(TAU * i / 12.0) * 8.0))
	var best := -INF
	var open := arrive
	for p in spots:
		var score := p.y * 0.12 - Vector2(p.x, p.z).length() * 0.05 + minf(p.distance_to(mark), 18.0) * 0.6 + minf(p.distance_to(arrive), 16.0) * 0.4
		for i in 8:
			var q := Vector2.from_angle(TAU * i / 8.0) * 6.0
			score -= absf(_land.y_at(p.x + q.x, p.z + q.y) - p.y) * 1.2
		var bite := 0.0
		for q in firm:
			bite = maxf(bite, absf(q.y - p.y) * smoothstep(OPEN.y, OPEN.x, Vector2(q.x - p.x, q.z - p.z).length()))
		score -= bite * 5.0
		if score > best:
			best = score
			open = p
	spots = spots.filter(func(p: Vector3) -> bool: return Vector2(p.x - open.x, p.z - open.z).length() > 13.5)      # see _level_open()
	_land.places.open = {p = open, yaw = 0.0}
	for i in spots.size():
		_land.places["spot_%d" % i] = {p = spots[i], yaw = 0.0}


func _spot_at(p: Vector2) -> Vector3:
	return _land.ground(p.x * _mirror, p.y)


## Good places to stand, far from each other, that one can walk to from here.
func _reached(from: Vector3) -> Array[Vector3]:
	const N := 256
	const CELL := SPAN / N
	var y := PackedFloat32Array()
	y.resize(N * N)
	for j in N:
		for i in N:
			y[j * N + i] = _land.y_at((i + 0.5) * CELL - SPAN * 0.5, (j + 0.5) * CELL - SPAN * 0.5)
	var seen := PackedByteArray()
	seen.resize(N * N)
	var start := int((from.z + SPAN * 0.5) / CELL) * N + int((from.x + SPAN * 0.5) / CELL)
	var open := PackedInt32Array([start])
	seen[start] = 1
	var dry := 0.35 if wet else -90.0
	var good: Array[Vector3] = []
	var at := 0
	while at < open.size():
		var c := open[at]
		at += 1
		var x := (c % N + 0.5) * CELL - SPAN * 0.5
		var z := (c / N + 0.5) * CELL - SPAN * 0.5
		if x * x + z * z > 7400.0:
			continue
		var steep := maxf(maxf(absf(y[c + 1] - y[c]), absf(y[c - 1] - y[c])), maxf(absf(y[c + N] - y[c]), absf(y[c - N] - y[c])))
		if steep > CELL * 0.75:
			continue
		var even := steep < 0.4
		for o: int in [1, -1, N, -N]:
			if seen[c + o] == 0 and y[c + o] > dry:
				seen[c + o] = 1
				open.append(c + o)
		if even and (not wet or y[c] > 0.9) and _land.normal_at(x, z, 1.4).y > 0.93:
			good.append(Vector3(x, y[c], z))
	var out: Array[Vector3] = []
	var keep := [from, _land.places.landmark.p, _land.places.look.p]
	for apart: float in [21.0, 16.0, 12.0, 9.0]:
		for turn in 260:
			if good.is_empty() or out.size() >= SPOTS:
				break
			var p := good[rng.randi() % good.size()]
			var clear := true
			for q: Vector3 in out + keep:
				clear = clear and Vector2(p.x - q.x, p.z - q.z).length() > apart
			if clear:
				out.append(p)
	return out


## The open place is levelled, so that things can stand in a circle on it.
func _level_open() -> void:
	var o: Vector3 = _land.places.open.p
	var c := _land.cell
	var r := OPEN.y
	for j in range(int((o.z - r + SPAN * 0.5) / c), int((o.z + r + SPAN * 0.5) / c) + 2):
		for i in range(int((o.x - r + SPAN * 0.5) / c), int((o.x + r + SPAN * 0.5) / c) + 2):
			var d := Vector2(i * c - SPAN * 0.5 - o.x, j * c - SPAN * 0.5 - o.z).length()
			var k := j * SIZE + i
			_land.heights[k] = lerpf(o.y, _land.heights[k], smoothstep(OPEN.x, OPEN.y, d))


## Says how high it is, and lays the ways and places on it.
func _finish() -> void:
	var h := _land.heights
	var low := INF
	var high := -INF
	for y in h:
		low = minf(low, y)
		high = maxf(high, y)
	_land.low = low - 0.1
	_land.high = high + 0.1
	# the shaders read half as many bits; the collider keeps the floats
	var flat := PackedFloat32Array()
	flat.resize(h.size())
	var full := 1.0 / (_land.high - _land.low)
	for i in h.size():
		flat[i] = (h[i] - _land.low) * full
	_land.height = Image.create_from_data(SIZE, SIZE, false, Image.FORMAT_RF, flat.to_byte_array())
	for k: String in _land.places:
		_land.places[k].p = _land.ground(_land.places[k].p.x, _land.places[k].p.z)
	for i in _paths.size():
		var line := PackedVector3Array()
		for p in _paths[i].points:
			line.append(_land.ground(p.x * _mirror, p.y))
		_land.lines["way_%d" % i] = line


## ------------------------------------------------------------------ what covers it and what grows there

func _cover(mood: Dictionary) -> void:
	const N := 256
	var bytes := PackedByteArray()
	bytes.resize(N * N * 4)
	var h := _land.heights
	var lush: float = mood.get("lush", 0.8)
	var sand: float = mood.get("sand", 0.0)
	var worn: float = mood.get("worn", 0.9)
	var pools: float = mood.get("pools", 0.0)
	var wide := Image.create_from_data(SIZE, SIZE, false, Image.FORMAT_RF, h.to_byte_array())
	wide.resize(40, 40, Image.INTERPOLATE_BILINEAR)
	wide.resize(N, N, Image.INTERPOLATE_CUBIC)
	var round_it := wide.get_data().to_float32_array()
	for j in N:
		for i in N:
			var f := (j * 2 + 1) * SIZE + i * 2 + 1
			var y := h[f]
			var slope := (absf(h[f + 1] - h[f - 1]) + absf(h[f + SIZE] - h[f - SIZE])) / (2.0 * _land.cell)
			var x := (i + 0.5) * SPAN / N - SPAN * 0.5
			var z := (j + 0.5) * SPAN / N - SPAN * 0.5
			var near := _near[j * ROUGH + i]
			var n := _coast.get_noise_2d(x * 2.6 + 90.0, z * 2.6)
			var level := smoothstep(0.75, 0.30, slope)
			var way := smoothstep(0.4, -1.1, near + n * 1.6)
			var green := lush * level * clampf(0.74 + n * 1.3, 0.0, 1.0) * (1.0 - way) * (smoothstep(0.6, 1.8, y) if wet else 1.0)
			var k := (j * N + i) * 4
			bytes[k] = int(255.0 * way * worn)
			bytes[k + 1] = int(255.0 * green)
			bytes[k + 2] = int(255.0 * clampf(sand * smoothstep(1.1, 0.75, slope) + pools * level * level * smoothstep(0.08, 0.3, n) * (1.0 - way), 0.0, 1.0))
			bytes[k + 3] = int(255.0 * clampf(1.0 - maxf(round_it[j * N + i] - y, 0.0) * 0.055 - slope * 0.05, 0.42, 1.0))
	_land.mask = Image.create_from_data(N, N, false, Image.FORMAT_RGBA8, bytes)


## Fills the scatter lists the mood asks for: {name = {props, n, size = Vector2, on = "flat" | "steep" | "shore", apart, clump}}.
func _plant(mood: Dictionary, wide: float) -> void:
	var taken: Array[Vector3] = []        # x, z, room
	for k: String in _land.places:
		var p: Vector3 = _land.places[k].p
		taken.append(Vector3(p.x, p.z, {landmark = 11.0, arrival = 4.0, look = 4.5, open = 8.5}.get(k, 3.0)))
	var grows: Dictionary = mood.get("grows", {})
	for list: String in grows:
		var g: Dictionary = grows[list]
		var rows := PackedFloat32Array()
		var on: String = g.get("on", "flat")
		var size: Vector2 = g.get("size", Vector2(0.85, 1.2)) * wide
		var apart: float = g.get("apart", 5.0) * wide
		var clump: float = g.get("clump", 0.5)
		var kinds: int = g.props.size()
		var left: int = maxi(int(g.n / wide), 3)
		if on == "way":
			_land.lists[list] = _along_ways(left, g.get("apart", 13.0), size.y, taken)
			continue
		if on == "flat" and g.has("solid") and not g.has("bodiless"):
			# two that frame the first view
			for side: float in [-1.0, 1.0]:
				var a: Dictionary = _land.places.arrival
				var q: Vector3 = a.p + Basis(Vector3.UP, a.yaw) * Vector3(side * rng.randf_range(6.5, 9.5), 0, rng.randf_range(-11, -4))
				if _plant_one(rows, q.x, q.z, size, kinds, apart, taken, g, on):
					left -= 1
		for turn in left * 26:
			if left <= 0:
				break
			var a := rng.randf() * TAU
			var r := sqrt(rng.randf()) * 100.0
			var x := cos(a) * r
			var z := sin(a) * r
			if on != "steep" and _coast.get_noise_2d(x * 2.0 + 300.0, z * 2.0) < clump * 0.36 - 0.18:
				continue
			if _plant_one(rows, x, z, size, kinds, apart, taken, g, on):
				left -= 1
		_land.lists[list] = rows


## Beside the ways, now left and now right of them, all with their faces to the way.
func _along_ways(most: int, apart: float, size: float, taken: Array[Vector3]) -> PackedFloat32Array:
	var rows := PackedFloat32Array()
	var side := 1.0
	for p in _paths:
		var gone := apart * 0.5
		for i in range(1, p.points.size() - 4):
			gone += p.points[i].distance_to(p.points[i - 1])
			if gone < apart or rows.size() >= most * 8:
				continue
			var ahead := (p.points[i + 1] - p.points[i - 1]).normalized() * Vector2(_mirror, 1.0)
			var out := Vector2(-ahead.y, ahead.x) * side
			var at := p.points[i] * Vector2(_mirror, 1.0) + out * (p.half + 0.5)
			if taken.any(func(t: Vector3) -> bool: return Vector2(t.x, t.y).distance_to(at) < t.z * 0.6 + 1.0):
				continue
			gone = 0.0
			side = -side
			taken.append(Vector3(at.x, at.y, 1.5))
			rows.append_array([at.x, _land.y_at(at.x, at.y) - 0.05, at.y, atan2(out.x, out.y), size, 0.0, 0.0, 0.0])
	return rows


func _plant_one(rows: PackedFloat32Array, x: float, z: float, size: Vector2, kinds: int, apart: float, taken: Array[Vector3], g: Dictionary, on: String) -> bool:
	var i := clampi(int((x + SPAN * 0.5) / STEP), 0, ROUGH - 1)
	var j := clampi(int((z + SPAN * 0.5) / STEP), 0, ROUGH - 1)
	if _near[j * ROUGH + i] < float(g.get("off", 1.6)) * _grown:
		return false
	var y := _land.y_at(x, z)
	var up := _land.normal_at(x, z, 1.6).y
	match on:
		"flat":
			if up < 0.84 or (wet and y < 1.3):
				return false
		"steep":
			if up > 0.72 or y < 0.5:
				return false
		"shore":
			if up < 0.8 or not (y > -1.0 and y < 0.9):
				return false
	for t in taken:
		var room := t.z + apart * 0.5
		if (t.x - x) * (t.x - x) + (t.y - z) * (t.y - z) < room * room:
			return false
	taken.append(Vector3(x, z, apart * 0.5))
	var s := lerpf(size.x, size.y, pow(rng.randf(), 1.4))
	var tilt := 0.05 if on == "flat" else 0.25
	rows.append_array([x, y - (0.35 if on == "steep" else float(g.get("sink", 0.0))) * s, z, rng.randf() * TAU, s, rng.randf_range(-tilt, tilt), rng.randf_range(-tilt, tilt), rng.randi() % kinds])
	return true
