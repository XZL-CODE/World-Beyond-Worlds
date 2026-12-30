class_name FigureBuild
extends RefCounted
## Turns a look (see Figure.LOOK) into a skinned mesh. Everything is laid out standing, arms hanging, facing -z, at size 1.
## Angles round the body start in front and go to the figure's right.

enum {
	HIPS, CHEST, HEAD, HAT, EYES,
	ARM_L, FORE_L, HAND_L, ARM_R, FORE_R, HAND_R,
	THIGH_L, SHIN_L, FOOT_L, THIGH_R, SHIN_R, FOOT_R,
	HOLD, SWING, SKIRT,
}
const FOLDS := 8                        ## columns of the skirt, two bones each
const BONES := SKIRT + FOLDS * 2

const PLEAT := 0.088                    ## depth of the skirt's folds at the hem

const HIP := Vector3(0, 0.56, 0)
const WAIST := Vector3(0, 0.76, 0)
const NECK := Vector3(0, 1.045, 0)
const SKULL := Vector3(0, 1.215, -0.005)
const HEAD_R := Vector3(0.172, 0.178, 0.165)
const SHOULDER := Vector3(0.15, 0.975, 0.0)
const UPPER := 0.175
const FORE := 0.165
const LEG := Vector3(0.082, 0.56, 0.0)
const THIGH := 0.24
const SHIN := 0.24
const ANKLE := 0.08
const TIP := Vector3(0, 0.13, -0.27)    ## where the lantern hangs from its stick, from the hand
const FLAME := Vector3(0, -0.17, 0)     ## its flame, from there

## The robe from neck to hem: half width, height, half depth.
const BODY: Array[Vector3] = [
	Vector3(0.082, 1.052, 0.078), Vector3(0.122, 1.030, 0.098), Vector3(0.158, 0.998, 0.118), Vector3(0.176, 0.955, 0.132),
	Vector3(0.186, 0.90, 0.142), Vector3(0.188, 0.84, 0.148), Vector3(0.184, 0.78, 0.150), Vector3(0.188, 0.73, 0.156),
	Vector3(0.208, 0.66, 0.182), Vector3(0.236, 0.57, 0.216), Vector3(0.268, 0.46, 0.252), Vector3(0.298, 0.35, 0.285),
	Vector3(0.322, 0.26, 0.312), Vector3(0.338, 0.19, 0.328),
]

var m := FigureMesh.new()
var l: Dictionary
var girth := 1.0
var hem := 0.19
var rest: Array[Vector3] = []           ## where each bone sits when standing
var top := 1.4                          ## height of the crown

static var _made: Dictionary = {}


## The finished body for a look, shared by all who look alike.
static func of(look: Dictionary) -> FigureBuild:
	var key := look.hash()
	if not _made.has(key):
		_made[key] = FigureBuild.new(look)
	return _made[key]


var mesh: ArrayMesh
var skin: Skin


func _init(look: Dictionary) -> void:
	l = look
	girth = l.girth
	hem = {robe = 0.225, long = 0.15, short = 0.41}.get(l.cut, 0.225)
	_rest()
	_robe()
	_collar()
	_sash()
	for s in [-1, 1]:
		_arm(s)
		_leg(s)
	_head()
	_hat()
	if l.beard:
		_beard()
	if l.scarf:
		_wrap()
	if l.pack:
		_pack()
	if l.hold:
		_hold()
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/figure.gdshader")
	mat.set_shader_parameter("u_pattern", ["", "stripe", "check", "dots", "waves"].find(l.pattern))
	mat.set_shader_parameter("u_ink", _lin(l.trim))
	mesh = m.mesh(mat)
	mesh.custom_aabb = AABB(Vector3(-1.1, -0.9, -1.1), Vector3(2.2, 3.0, 2.2))
	skin = Skin.new()
	for i in BONES:
		skin.add_bind(i, Transform3D(Basis(), -rest[i]))
	m = null


static func _lin(hex: int) -> Vector3:
	var c := Color.hex((hex << 8) | 0xFF).srgb_to_linear()
	return Vector3(c.r, c.g, c.b)


static func _mix(a: int, b: int, k: float) -> int:
	return Color.hex((a << 8) | 0xFF).lerp(Color.hex((b << 8) | 0xFF), k).to_html(false).hex_to_int()


static func dir(a: float) -> Vector3:
	return Vector3(sin(a), 0, -cos(a))


func _rest() -> void:
	rest.resize(BONES)
	rest[HIPS] = HIP
	rest[CHEST] = WAIST
	rest[HEAD] = NECK
	rest[HAT] = SKULL
	rest[EYES] = SKULL + Vector3(0, l.eye_y, -HEAD_R.z)
	for s in 2:
		var x := Vector3(-1.0 + 2.0 * s, 1, 1)
		rest[ARM_L + s * 3] = shoulder(s)
		rest[FORE_L + s * 3] = shoulder(s) - Vector3(0, UPPER, 0)
		rest[HAND_L + s * 3] = shoulder(s) - Vector3(0, UPPER + FORE, 0)
		rest[THIGH_L + s * 3] = LEG * x
		rest[SHIN_L + s * 3] = (LEG - Vector3(0, THIGH, 0)) * x
		rest[FOOT_L + s * 3] = Vector3(LEG.x, ANKLE, 0) * x
	rest[HOLD] = Vector3.ZERO
	rest[SWING] = Vector3.ZERO
	for i in FOLDS:
		var a := TAU * i / FOLDS
		rest[SKIRT + i * 2] = body(a, 0.72)
		rest[SKIRT + i * 2 + 1] = body(a, fold_y())


func shoulder(s: int) -> Vector3:
	return Vector3((SHOULDER.x + (girth - 1.0) * 0.10) * (s * 2 - 1), SHOULDER.y, SHOULDER.z)


## Height of the joint between the two bones of the skirt.
func fold_y() -> float:
	return lerpf(0.72, hem, 0.48)


## A point on the robe: angle, height, and how far off the cloth.
func body(a: float, y: float, off := 0.0) -> Vector3:
	var i := 0
	while i < BODY.size() - 2 and BODY[i + 1].y > y:
		i += 1
	var q := BODY[i].lerp(BODY[i + 1], clampf(inverse_lerp(BODY[i].y, BODY[i + 1].y, y), 0.0, 1.25))
	var g := 1.0 + (girth - 1.0) * smoothstep(1.03, 0.85, y) * lerpf(1.0, 0.55, smoothstep(0.7, 0.25, y))
	var belly := maxf(girth - 1.0, 0.0) * 0.10 * exp(-pow((y - 0.76) / 0.12, 2.0)) * maxf(cos(a), 0.0)
	return dir(a) * Vector3(q.x * g + off, 0, q.z * g + off + belly) + Vector3(0, y, 0)


## Cloth folds: they gather at the sash and open towards the hem. 0 in a valley, 1 on a ridge.
static func pleat(a: float, seed_ := 0.0) -> float:
	var b := a + 0.22 * sin(a * 2.0 + 1.0 + seed_) + 0.12 * sin(a * 3.0 + seed_ * 2.0)
	return pow(absf(cos(b * 5.0 + seed_)), 0.8) * (0.76 + 0.24 * sin(a * 3.0 + 0.6 + seed_))


## Which bones carry a point of the robe.
func drape(p: Vector3) -> PackedFloat32Array:
	if p.y > 0.735:
		var c := smoothstep(0.735, 0.82, p.y)
		return PackedFloat32Array([HIPS, 1.0 - c, CHEST, c, 0, 0, 0, 0])
	var a := fposmod(atan2(p.x, -p.z), TAU) / TAU * FOLDS
	var i := int(a) % FOLDS
	var k := smoothstep(0.0, 1.0, a - floorf(a))
	var j := (i + 1) % FOLDS
	var y := fold_y()
	var low := smoothstep(y + 0.07, y - 0.07, p.y)
	return PackedFloat32Array([
		SKIRT + i * 2, (1.0 - k) * (1.0 - low), SKIRT + i * 2 + 1, (1.0 - k) * low,
		SKIRT + j * 2, k * (1.0 - low), SKIRT + j * 2 + 1, k * low])


func _skirt(y0: float, y1: float, rows: int, off: float, depth: float, seed_: float, sides := 72, wavy := 0.0) -> void:
	var rings: Array[PackedVector3Array] = []
	var ao := PackedFloat32Array()
	for i in rows + 1:
		var t := float(i) / rows
		var y := lerpf(y0, y1, t)
		var open := clampf((0.74 - y) / 0.5, 0.0, 1.1)
		var ring := PackedVector3Array()
		for j in sides:
			var a := TAU * j / sides
			var f := pleat(a, seed_)
			var p := body(a, y, off + (f - 0.62) * depth * pow(open, 0.8))
			p.y += wavy * (0.5 - f) * smoothstep(0.75, 1.0, t)
			ring.append(p)
			ao.append(lerpf(1.0, minf(0.26 + 0.92 * f, 1.0), minf(open * 1.8, 1.0)))
		rings.append(ring)
	m.loft(rings, ao, false)


func _robe() -> void:
	m.of(FigureMesh.Kind.CLOTH, l.robe, 0.95, 1.0).on(drape)
	# upper body, with a few soft creases running to the sash
	var rings: Array[PackedVector3Array] = []
	var ao := PackedFloat32Array()
	for y: float in [1.052, 1.03, 0.998, 0.955, 0.91, 0.86, 0.81, 0.765, 0.73]:
		var ring := PackedVector3Array()
		for j in 40:
			var a := TAU * j / 40
			var gather := smoothstep(0.93, 0.78, y)
			var f := 0.5 + 0.5 * cos(a * 13.0 + sin(a * 2.0) * 2.0 + y * 6.0)
			ring.append(body(a, y, gather * (f - 0.5) * 0.010 + sin(a * 3.0 + y * 19.0) * 0.002))
			ao.append(lerpf(1.0, 0.72 + 0.28 * f, gather) * lerpf(0.72, 1.0, smoothstep(1.05, 0.97, y)))
		rings.append(ring)
	m.loft(rings, ao, false)
	_skirt(0.735, hem, 9, 0.0, PLEAT, 0.0, 80, 0.014)
	m.of(FigureMesh.Kind.CLOTH, l.trim, 0.95)
	_skirt(hem + 0.030, hem - 0.004, 1, 0.0035, PLEAT, 0.0, 80, 0.014)
	# the edge where the robe laps over
	var path := PackedVector3Array()
	var normals := PackedVector3Array()
	for i in 9:
		var y := lerpf(0.74, hem + 0.01, i / 8.0)
		var a := 0.20 + 0.05 * i / 8.0
		path.append(body(a, y, 0.011 + (pleat(a) - 0.62) * PLEAT * pow(clampf((0.74 - y) / 0.5, 0.0, 1.1), 0.8)))
		normals.append(dir(a))
	m.strap(path, normals, 0.011, 0.004)
	m.of(FigureMesh.Kind.CLOTH, l.under, 0.95)
	_skirt(hem + 0.05, hem - 0.040, 2, -0.052, PLEAT * 0.8, 0.0, 60, 0.012)
	if l.vest:
		m.of(FigureMesh.Kind.CLOTH, l.vest, 0.95)
		_vest()
	if l.apron:
		m.of(FigureMesh.Kind.CLOTH, l.apron, 0.95)
		_apron()


## A sleeveless coat over the robe, open in front, to the top of the legs.
func _vest() -> void:
	var rings: Array[PackedVector3Array] = []
	for y: float in [1.035, 1.0, 0.95, 0.88, 0.80, 0.72, 0.64, 0.56, 0.47]:
		var ring := PackedVector3Array()
		var gap := lerpf(0.42, 0.30, smoothstep(1.0, 0.8, y))
		var off := 0.024 + 0.012 * smoothstep(0.8, 0.5, y)
		for j in 34:
			var a := lerpf(gap, TAU - gap, j / 33.0)
			ring.append(body(a, y, off + (pleat(a, 3.0) - 0.5) * 0.03 * smoothstep(0.75, 0.45, y)))
		for j in 34:
			var a := lerpf(TAU - gap, gap, j / 33.0)
			ring.append(body(a, y, off - 0.010 + (pleat(a, 3.0) - 0.5) * 0.03 * smoothstep(0.75, 0.45, y)))
		rings.append(ring)
	m.loft(rings)


func _apron() -> void:
	var rings: Array[PackedVector3Array] = []
	for i in 7:
		var y := lerpf(0.75, hem + 0.07, i / 6.0)
		var ring := PackedVector3Array()
		var w := lerpf(0.75, 0.86, i / 6.0)
		for k in [0.034, 0.024]:
			for j in 14:
				var a := lerpf(-w, w, j / 13.0) * (1.0 if k > 0.03 else -1.0)
				ring.append(body(a, y, k * smoothstep(0.76, 0.66, y) + 0.004 + sin(a * 9.0) * 0.004))
		rings.append(ring)
	m.loft(rings)


func _collar() -> void:
	# two crossed laps: the under-layer shows as a pale edge inside the trim
	for q: Array in [[l.under, 0.018, 0.010, 0.034], [l.trim, 0.0, 0.013, 0.014]]:
		m.of(FigureMesh.Kind.CLOTH, q[0], 0.95).on(drape)
		for s: int in [1, -1]:
			var path := PackedVector3Array()
			var normals := PackedVector3Array()
			for i in 13:
				var t := i / 12.0
				var a := s * lerpf(PI + 0.12, -0.42, pow(t, 0.92))
				var y: float = lerpf(1.052, 0.755, smoothstep(0.36, 1.0, t)) + q[1] * (1.0 - t * 0.4)
				var up := smoothstep(0.55, 0.3, t)
				path.append(body(a, minf(y, 1.05), (q[2] + (0.003 if s > 0 else 0.0)) * smoothstep(1.0, 0.86, t)) + Vector3(0, maxf(y - 1.05, 0.0) + 0.012 * up, 0))
				normals.append(dir(a) + Vector3(0, 0.5 * up, 0))
			m.strap(path, normals, q[3] if q[1] > 0.0 else 0.015, 0.005)


func _sash() -> void:
	m.of(FigureMesh.Kind.CLOTH, l.sash, 0.92).on(drape)
	var rings: Array[PackedVector3Array] = []
	for i in 8:
		var t := i / 7.0
		var ring := PackedVector3Array()
		for j in 36:
			var a := TAU * j / 36
			var wrap := 0.0035 * sin(t * 15.0 + sin(a + 0.6) * 2.2)
			ring.append(body(a, lerpf(0.798, 0.712, t) + 0.008 * cos(a), 0.014 * sin(PI * clampf(t, 0.06, 0.94)) + 0.004 + wrap))
		rings.append(ring)
	m.loft(rings, 0.95, false)
	# the knot sits off to the left, its ends hang down
	var a := -0.62
	var k := body(a, 0.752, 0.026)
	m.ball(k, Vector3(0.026, 0.022, 0.020), 10, 6)
	for e: Array in [[-0.05, 0.17, 0.4], [0.04, 0.13, 1.4]]:
		var path := PackedVector3Array()
		for i in 5:
			var t := i / 4.0
			path.append(body(a + e[0] * t * 2.4, 0.75 - e[1] * t, 0.028 + 0.012 * sin(t * 3.0 + e[2])))
		m.rod(path, Vector2(0.019, 0.004), 6, dir(a + PI * 0.5), 1.15)
	# a small pouch on the right
	if l.pouch:
		m.of(FigureMesh.Kind.CLOTH, l.pouch, 0.8).on(HIPS)
		a = 1.18
		k = body(a, 0.665, 0.040)
		m.ball(k, Vector3(0.036, 0.046, 0.036), 12, 7)
		m.ball(k + Vector3(0, 0.044, 0), Vector3(0.017, 0.016, 0.017), 8, 5)
		m.of(FigureMesh.Kind.CLOTH, l.trim, 0.8)
		m.stick(k + Vector3(0, 0.05, 0), body(a, 0.76, 0.02), 0.005)
		m.of(FigureMesh.Kind.WOOD, 0xD8CBA8, 0.4)
		m.ball(body(a, 0.775, 0.022), Vector3(0.012, 0.010, 0.012), 8, 5)


func _arm(s: int) -> void:
	var i := 0 if s < 0 else 1
	var b0 := ARM_L + i * 3
	var sh := shoulder(i)
	var elbow := sh.y - UPPER
	var bend := func(p: Vector3) -> PackedFloat32Array:
		var k := smoothstep(elbow + 0.05, elbow - 0.05, p.y)
		return PackedFloat32Array([b0, 1.0 - k, b0 + 1, k, 0, 0, 0, 0])
	# the sleeve widens to a hanging mouth
	var sleeve := func(prof: Array, mouth: float) -> void:
		var rings: Array[PackedVector3Array] = []
		var ao := PackedFloat32Array()
		for q: Array in prof:
			var ring := PackedVector3Array()
			var t := inverse_lerp(0.03, -0.33, q[0])
			for j in 18:
				var a := TAU * j / 18
				var d := dir(a)
				var drop := maxf(d.z, 0.0) * mouth * pow(clampf((t - 0.35) / 0.65, 0.0, 1.0), 1.4)
				var f := 0.5 + 0.5 * cos(a * 7.0 + t * 5.0)
				ring.append(sh + Vector3(d.x * q[1], q[0] - drop * 0.30, d.z * (q[1] + (f - 0.5) * 0.006) + drop))
				ao.append((0.78 + 0.22 * f) * (1.0 if d.x * s > -0.3 else 0.72))
			rings.append(ring)
		m.loft(rings, ao, false)
	m.of(FigureMesh.Kind.CLOTH, l.robe, 0.95, 1.0).on(bend)
	var wide: float = l.sleeve
	sleeve.call([[0.035, 0.012], [0.028, 0.040], [0.008, 0.060], [-0.03, 0.068], [-0.08, 0.066], [-0.13, 0.062], [-0.175, 0.060], [-0.22, 0.061], [-0.265, 0.064], [-0.305, 0.066]], wide)
	m.of(FigureMesh.Kind.CLOTH, l.trim, 0.95).on(bend)
	sleeve.call([[-0.296, 0.069], [-0.318, 0.070], [-0.318, 0.060], [-0.27, 0.056]], wide)
	m.of(FigureMesh.Kind.CLOTH, l.under, 0.95).on(bend)
	sleeve.call([[-0.24, 0.036], [-0.29, 0.040], [-0.333, 0.044], [-0.333, 0.036], [-0.29, 0.032]], wide * 0.35)
	# a mitten: palm, thumb
	m.of(FigureMesh.Kind.PAPER, _mix(l.skin, 0xB08A66, 0.18), 0.8).on(b0 + 2)
	var w := rest[b0 + 2]
	m.ball(w + Vector3(0, -0.030, -0.002), Vector3(0.024, 0.046, 0.031), 10, 7)
	m.at = Transform3D(Basis(Vector3.RIGHT, 0.55), w + Vector3(-0.004 * s, -0.018, -0.030))
	m.ball(Vector3(0, -0.012, 0), Vector3(0.012, 0.024, 0.013), 8, 5)
	m.at = Transform3D()


func _leg(s: int) -> void:
	var i := 0 if s < 0 else 1
	var b0 := THIGH_L + i * 3
	var hip := rest[b0]
	var bend := func(p: Vector3) -> PackedFloat32Array:
		var k := smoothstep(0.37, 0.27, p.y)
		var f := smoothstep(0.13, 0.085, p.y)
		return PackedFloat32Array([b0, 1.0 - k, b0 + 1, k * (1.0 - f), b0 + 2, k * f, 0, 0])
	m.of(FigureMesh.Kind.CLOTH, l.legs, 0.95).on(bend, Transform3D(Basis(), Vector3(hip.x, 0, 0)))
	m.lathe([Vector3(0.062, 0.56, 0.066), Vector3(0.064, 0.44, 0.066), Vector3(0.058, 0.36, 0.060), Vector3(0.056, 0.32, 0.058), Vector3(0.054, 0.27, 0.057), Vector3(0.050, 0.19, 0.052)], 12, 0.7)
	m.of(FigureMesh.Kind.WOOD, l.boots, 0.72)
	m.lathe([Vector3(0.049, 0.225, 0.053), Vector3(0.056, 0.222, 0.060), Vector3(0.055, 0.205, 0.059), Vector3(0.049, 0.15, 0.054), Vector3(0.046, 0.10, 0.054), Vector3(0.047, 0.05, 0.056)], 14, 0.9)
	# the foot: a loaf with a turned-up toe
	var rings: Array[PackedVector3Array] = []
	for q: Array in [[0.058, 0.030, 0.050], [0.045, 0.043, 0.075], [0.0, 0.048, 0.098], [-0.045, 0.050, 0.082], [-0.09, 0.050, 0.068], [-0.125, 0.041, 0.060], [-0.142, 0.022, 0.048]]:
		var ring := PackedVector3Array()
		var lift := 0.012 * smoothstep(-0.08, -0.142, q[0])
		for j in 12:
			var a := TAU * j / 12
			var x := sin(a)
			var y := cos(a)
			ring.append(Vector3(signf(x) * pow(absf(x), 0.75) * q[1], lift + 0.010 + (q[2] - lift) * (0.5 + 0.5 * signf(y) * pow(absf(y), 0.7)), q[0]))
		rings.append(ring)
	m.on(b0 + 2, Transform3D(Basis(Vector3.UP, -0.10 * s), Vector3(hip.x, 0, 0)))
	m.loft(rings, 0.9)
	m.of(FigureMesh.Kind.WOOD, _mix(l.boots, 0x9A7B52, 0.45), 0.9)
	var sole := PackedVector3Array()
	for j in 14:
		var a := TAU * j / 14
		sole.append(Vector3(sin(a) * 0.053, 0, -cos(a) * 0.103 - 0.042))
	var low := PackedVector3Array()
	for p in sole:
		low.append(p + Vector3(0, 0.014 + 0.012 * smoothstep(-0.08, -0.142, p.z), 0))
	var flat: Array[PackedVector3Array] = [sole, low]
	m.loft(flat, 0.7)
	m.at = Transform3D()


## ------------------------------------------------------------------ head

## A point on the head: `a` from straight ahead (0) to the back (PI), `b` round that axis from the crown.
static func skull(a: float, b: float, off := 0.0) -> Vector3:
	var d := Vector3(sin(a) * sin(b), sin(a) * cos(b), -cos(a))
	var chin := 1.0 - 0.10 * smoothstep(0.2, 1.0, -d.y)
	return SKULL + d * (HEAD_R + Vector3.ONE * off) * Vector3(chin, 1, 1)


## The front of the mask at x, y from the middle of the face.
static func face(x: float, y: float, off := 0.0) -> Vector3:
	var u := x / HEAD_R.x
	var v := y / HEAD_R.y
	var n := Vector3(x / (HEAD_R.x * HEAD_R.x), y / (HEAD_R.y * HEAD_R.y), -sqrt(maxf(1.0 - u * u - v * v, 0.01)) / HEAD_R.z).normalized()
	return SKULL + Vector3(x, y, -sqrt(maxf(1.0 - u * u - v * v, 0.01)) * HEAD_R.z) + n * (0.006 + off)


## A shell over the head from an edge to the back. edge(b) is the angle of its rim, drop(d) moves its points.
func _shell(edge: Callable, off: float, drop := Callable(), sides := 28, rows := 9) -> void:
	var rings: Array[PackedVector3Array] = []
	for i in rows + 1:
		var t := i / float(rows)
		var ring := PackedVector3Array()
		for j in sides:
			var b := TAU * j / sides
			var a := lerpf(edge.call(b), PI - 0.02, pow(t, 0.9))
			var p := skull(a, b, off * (0.25 + 0.75 * smoothstep(0.0, 0.12, t)))
			ring.append(drop.call(p, a, b) if drop.is_valid() else p)
		rings.append(ring)
	m.loft(rings)


func _stroke(points_: Array, w: float, t := 0.0025, off := 0.001) -> void:
	var path := PackedVector3Array()
	for p: Vector2 in points_:
		path.append(face(p.x, p.y, off))
	m.rod(path, Vector2(t, w), 6, Vector3.FORWARD, 0.7)


func _head() -> void:
	m.on(HEAD)
	m.of(FigureMesh.Kind.PAPER, _mix(l.skin, 0x8A6A50, 0.25), 0.85)
	m.lathe([Vector3(0.052, 1.02, 0.052), Vector3(0.050, 1.07, 0.050), Vector3(0.056, 1.10, 0.056)], 12, 0.6)
	# the mask, a little proud of the head, with a rounded rim
	m.of(FigureMesh.Kind.PAPER, l.skin, 0.72)
	var rings: Array[PackedVector3Array] = []
	var ao := PackedFloat32Array()
	for q: Array in [[0.02, 0.006], [0.25, 0.006], [0.5, 0.006], [0.75, 0.006], [0.98, 0.006], [1.12, 0.005], [1.18, 0.001], [1.20, -0.010]]:
		var ring := PackedVector3Array()
		for j in 28:
			ring.append(skull(q[0], TAU * j / 28, q[1]))
			ao.append(lerpf(1.0, 0.80, smoothstep(0.8, 1.2, q[0])))
		rings.append(ring)
	m.loft(rings, ao)
	var bare: bool = l.hat == "bald"
	var fine: bool = l.get("fine", false)      # for those who are seen as large as a mountain
	m.of(FigureMesh.Kind.PAPER if bare else FigureMesh.Kind.HAIR, _mix(l.skin, 0x9A7A60, 0.12) if bare else int(l.hair), 0.6)
	_shell(func(_b: float) -> float: return 1.10, 0.0 if bare else -0.002, Callable(), 48 if fine else 24, 10 if fine else 6)
	if bare:
		for s: int in [-1, 1]:
			m.ball(skull(1.62, PI * 0.5 * s + 0.12 * s, 0.004), Vector3(0.012, 0.030, 0.020), 8, 5)
	if not bare and not l.hat in ["hood", "scarf"]:
		_hair()
	_face()


func _face() -> void:
	var gap: float = l.eye_gap
	var y: float = l.eye_y
	m.on(EYES).of(FigureMesh.Kind.WOOD, 0x14110F, 0.22)
	for s: int in [-1, 1]:
		var c := face(gap * s, y, -0.001)
		var turn := Basis(Vector3.UP, -asin(gap * s / HEAD_R.x) * 0.9)
		m.at = Transform3D(turn, c)
		match l.eyes:
			"wide": m.ball(Vector3.ZERO, Vector3(0.020, 0.026, 0.008), 14, 8)
			"narrow": m.ball(Vector3.ZERO, Vector3(0.022, 0.0095, 0.007), 14, 6)
			"smile", "droop":
				var up := 1.0 if l.eyes == "smile" else -1.0
				var path := PackedVector3Array()
				for i in 7:
					var u := i / 3.0 - 1.0
					path.append(Vector3(u * 0.023, up * (0.010 - 0.017 * u * u) , 0.0))
				m.rod(path, Vector2(0.004, 0.0055), 6, Vector3.FORWARD)
			_: m.ball(Vector3.ZERO, Vector3(0.0165, 0.0215, 0.008), 14, 8)
	m.on(HEAD)
	var brow_ink := _mix(l.hair, l.skin, 0.25)
	m.of(FigureMesh.Kind.HAIR, brow_ink, 0.9)
	for s: int in [-1, 1]:
		match l.brows:
			"soft": _stroke([Vector2(gap - 0.018, y + 0.050) * Vector2(s, 1), Vector2(gap, y + 0.057) * Vector2(s, 1), Vector2(gap + 0.020, y + 0.050) * Vector2(s, 1)], 0.0045)
			"thick": _stroke([Vector2(gap - 0.024, y + 0.044) * Vector2(s, 1), Vector2(gap, y + 0.056) * Vector2(s, 1), Vector2(gap + 0.026, y + 0.046) * Vector2(s, 1)], 0.0095, 0.006)
			"stern": _stroke([Vector2(gap - 0.024, y + 0.036) * Vector2(s, 1), Vector2(gap + 0.004, y + 0.052) * Vector2(s, 1), Vector2(gap + 0.028, y + 0.056) * Vector2(s, 1)], 0.0065, 0.004)
			"worried": _stroke([Vector2(gap - 0.022, y + 0.062) * Vector2(s, 1), Vector2(gap, y + 0.056) * Vector2(s, 1), Vector2(gap + 0.022, y + 0.042) * Vector2(s, 1)], 0.005)
			"dots": _stroke([Vector2(gap * 0.72, y + 0.066) * Vector2(s, 1), Vector2(gap * 0.72 + 0.012, y + 0.066) * Vector2(s, 1)], 0.0085)
	if l.cheeks:
		m.of(FigureMesh.Kind.PAPER, _mix(l.skin, l.cheeks, 0.42), 0.8)
		for s: int in [-1, 1]:
			var c := face(0.092 * s, y - 0.048, -0.0045)
			m.at = Transform3D(Basis.looking_at(c - SKULL, Vector3.UP), c)
			m.ball(Vector3.ZERO, Vector3(0.020, 0.014, 0.0065), 14, 6)
		m.at = Transform3D()
	if l.nose:
		m.of(FigureMesh.Kind.PAPER, _mix(l.skin, 0xB07A5A, 0.16), 0.75)
		m.at = Transform3D(Basis(Vector3.RIGHT, 0.35), face(0.0, y - 0.034, 0.002))
		m.ball(Vector3.ZERO, Vector3(0.012, 0.018, 0.013), 8, 6)
		m.at = Transform3D()
	if l.freckles:
		m.of(FigureMesh.Kind.PAPER, _mix(l.skin, 0x6A3F22, 0.55), 0.8)
		for s: int in [-1, 1]:
			for d: Vector2 in [Vector2(0.060, -0.044), Vector2(0.080, -0.036), Vector2(0.097, -0.047), Vector2(0.073, -0.060), Vector2(0.044, -0.056)]:
				m.ball(face(d.x * s, y + d.y, 0.0), Vector3(0.0042, 0.0042, 0.0022), 6, 4)
	if l.wrinkles:
		m.of(FigureMesh.Kind.PAPER, _mix(l.skin, 0x6E5138, 0.45), 0.85)
		for s: int in [-1, 1]:
			var f := Vector2(s, 1)
			_stroke([Vector2(gap - 0.014, y - 0.034) * f, Vector2(gap + 0.006, y - 0.040) * f, Vector2(gap + 0.022, y - 0.033) * f], 0.0022, 0.0018, 0.0)
			_stroke([Vector2(gap + 0.036, y + 0.010) * f, Vector2(gap + 0.050, y + 0.018) * f], 0.0022, 0.0018, 0.0)
			_stroke([Vector2(gap + 0.036, y - 0.004) * f, Vector2(gap + 0.052, y - 0.006) * f], 0.0022, 0.0018, 0.0)
		_stroke([Vector2(-0.030, y + 0.088), Vector2(0.0, y + 0.094), Vector2(0.030, y + 0.088)], 0.0022, 0.0018, 0.0)


func _hair() -> void:
	m.of(FigureMesh.Kind.HAIR, l.hair, 0.55).on(HEAD)
	var fringe := func(b: float) -> float:
		var up := maxf(cos(b), 0.0)
		return lerpf(1.16, 0.80, up) + 0.05 * sin(b * 9.0) * up
	var bob: bool = l.hat in ["", "straw", "wide", "cap", "fur"]
	_shell(fringe, 0.014, func(p: Vector3, a: float, b: float) -> Vector3:
		var low := maxf(-cos(b), 0.0) * smoothstep(1.0, 1.5, a)
		if bob:
			p.y = maxf(p.y - low * 0.028, 1.075)
			p += Vector3(p.x, 0, maxf(p.z, 0.0)) * low * 0.10
		return p + (p - SKULL).normalized() * 0.004 * sin(b * 11.0 + a * 2.0) * sin(a), 72 if l.get("fine", false) else 32, 14 if l.get("fine", false) else 9)
	if l.braid:
		m.bone = func(p: Vector3) -> PackedFloat32Array:
			var k := smoothstep(1.10, 0.92, p.y)
			return PackedFloat32Array([HEAD, 1.0 - k, CHEST, k, 0, 0, 0, 0])
		var knots: Array[Vector3] = []
		for i in 10:
			var t := i / 9.0
			knots.append(Vector3(0.010 * (i % 2 * 2 - 1), lerpf(1.115, 0.70, t), lerpf(0.160, 0.200, sin(t * 2.2))))
		for i in 9:
			var w := lerpf(0.036, 0.024, i / 8.0)
			m.ball(knots[i], Vector3(w, 0.034, w * 0.8), 9, 5)
		m.of(FigureMesh.Kind.HAIR, l.hair, 0.55)
		m.stick(knots[8], knots[9] + Vector3(0, -0.05, 0), 0.016, 7, 0.5)
		m.of(FigureMesh.Kind.CLOTH, l.sash, 0.9)
		m.ball(knots[9] + Vector3(0, 0.012, 0), Vector3(0.022, 0.012, 0.022), 8, 5)
		m.on(HEAD)


func _hat() -> void:
	var hc: int = l.hat_col
	match l.hat:
		"straw", "wide":
			var wide: bool = l.hat == "wide"
			var r := 0.43 if wide else 0.365
			var y0 := 1.262 if wide else 1.240
			var y1 := 1.455 if wide else 1.515
			top = y1
			m.of(FigureMesh.Kind.STRAW, hc if hc else 0xC9A766, 0.9).on(HAT)
			var tilt := Transform3D(Basis(Vector3.RIGHT, 0.07) * Basis(Vector3.UP, PI), Vector3(0, y0, 0))      # the seam of the straw behind
			m.at = tilt
			var prof: Array[Vector3] = []
			var ao := PackedFloat32Array()
			for i in 15:
				var t := i / 14.0
				var q := pow(t, 0.94)
				var y := (y1 - y0) * (1.0 - q) - 0.016 * sin(PI * q) + 0.0032 * absf(sin(t * PI * 7.0))
				prof.append(Vector3(maxf(r * q, 0.004), y, maxf(r * q, 0.004)))
				for j in 40:
					ao.append(lerpf(0.86, 1.0, absf(sin(t * PI * 7.0))))
			m.lathe(prof, 40, ao, false)
			# its underside, and the bound rim
			m.of(FigureMesh.Kind.STRAW, _mix(hc if hc else 0xC9A766, 0x5A4526, 0.45), 0.95)
			m.lathe([Vector3(r * 0.985, -0.004, r * 0.985), Vector3(r * 0.62, (y1 - y0) * 0.33 - 0.022, r * 0.62), Vector3(r * 0.30, (y1 - y0) * 0.62 - 0.02, r * 0.30)], 32, 0.55, false)
			m.of(FigureMesh.Kind.STRAW, _mix(hc if hc else 0xC9A766, 0x6B4F2A, 0.5), 0.9)
			var rim := PackedVector3Array()
			for j in 41:
				rim.append(dir(TAU * j / 40) * r)
			m.rod(rim, Vector2(0.007, 0.007), 6)
			m.ball(Vector3(0, y1 - y0 + 0.002, 0), Vector3(0.018, 0.013, 0.018), 8, 5)
			m.at = Transform3D()
			# the cord under the chin
			m.of(FigureMesh.Kind.CLOTH, l.sash, 0.9)
			for s: int in [-1, 1]:
				m.rod(PackedVector3Array([skull(1.28, 1.05 * s, 0.030), skull(1.26, 1.57 * s, 0.014), skull(1.24, 2.2 * s, 0.012), skull(1.22, 2.9 * s, 0.012), skull(1.22, PI, 0.013)]), Vector2(0.0045, 0.0045), 5)
		"hood":
			top = 1.43
			var c := hc if hc else _mix(l.robe, 0x101418, 0.15)
			m.of(FigureMesh.Kind.CLOTH, c, 0.95, 0.0).on(HEAD)
			_shell(func(b: float) -> float: return 1.06 - 0.10 * cos(b), 0.030, func(p: Vector3, a: float, b: float) -> Vector3:
				var up := maxf(cos(b), 0.0)
				p.y += 0.035 * smoothstep(1.4, 2.0, a) * up * (1.0 - smoothstep(2.0, 2.8, a))
				p.z += 0.045 * smoothstep(1.6, 2.4, a) * smoothstep(3.1, 2.4, a) * up
				return p + (p - SKULL).normalized() * 0.005 * sin(b * 6.0 + a * 4.0), 32, 11)
			m.of(FigureMesh.Kind.CLOTH, l.trim, 0.95)
			var rim := PackedVector3Array()
			for j in 33:
				var b := TAU * j / 32
				rim.append(skull(1.06 - 0.10 * cos(b), b, 0.018))
			m.rod(rim, Vector2(0.010, 0.013), 6)
			# the cape of the hood
			m.of(FigureMesh.Kind.CLOTH, c, 0.95).on(func(p: Vector3) -> PackedFloat32Array:
				var k := smoothstep(1.10, 1.0, p.y)
				return PackedFloat32Array([HEAD, 1.0 - k, CHEST, k, 0, 0, 0, 0]))
			var rings: Array[PackedVector3Array] = []
			for q: Array in [[1.13, 0.125, 0.02], [1.07, 0.128, 0.01], [1.03, 0.165, 0.004], [0.98, 0.222, 0.0], [0.92, 0.250, 0.0], [0.885, 0.258, 0.0], [0.89, 0.246, 0.0]]:
				var ring := PackedVector3Array()
				for j in 40:
					var a := TAU * j / 40
					var f := cos(a * 7.0 + 1.0) * 0.010 * smoothstep(1.05, 0.9, q[0])
					ring.append(dir(a) * Vector3(q[1] + f, 0, (q[1] + f) * 0.82) + Vector3(0, q[0] - 0.03 * cos(a) * smoothstep(1.0, 0.9, q[0]), q[2]))
				rings.append(ring)
			m.loft(rings, 1.0, false)
		"scarf":
			top = 1.42
			m.of(FigureMesh.Kind.CLOTH, hc if hc else 0xB9B39F, 0.95).on(HEAD)
			_shell(func(b: float) -> float: return 1.20 - 0.38 * maxf(cos(b), 0.0) + 0.06 * maxf(-cos(b), 0.0), 0.022, func(p: Vector3, a: float, b: float) -> Vector3:
				return p + (p - SKULL).normalized() * 0.004 * sin(b * 8.0 + a * 3.0) + Vector3(0, 0, 0.018) * smoothstep(2.0, 2.8, a))
			var k := skull(2.35, PI, 0.036)
			m.ball(k, Vector3(0.030, 0.022, 0.022), 10, 6)
			for s: int in [-1, 1]:
				m.rod(PackedVector3Array([k, k + Vector3(0.035 * s, -0.012, 0.030), k + Vector3(0.062 * s, -0.060, 0.042), k + Vector3(0.070 * s, -0.115, 0.036)]), Vector2(0.020, 0.005), 6, Vector3.RIGHT, 1.4)
		"cap":
			top = 1.47
			m.of(FigureMesh.Kind.CLOTH, hc if hc else 0x2A3038, 0.85).on(HEAD)
			m.at = Transform3D(Basis(Vector3.RIGHT, 0.10), Vector3(0, 1.315, 0.012))
			m.lathe([Vector3(0.158, 0.0, 0.156), Vector3(0.164, 0.018, 0.162), Vector3(0.163, 0.058, 0.161), Vector3(0.150, 0.098, 0.148), Vector3(0.105, 0.128, 0.104), Vector3(0.04, 0.140, 0.04)], 24, 1.0)
			m.of(FigureMesh.Kind.CLOTH, l.trim, 0.85)
			m.lathe([Vector3(0.166, -0.004, 0.164), Vector3(0.171, 0.004, 0.169), Vector3(0.171, 0.028, 0.169), Vector3(0.165, 0.034, 0.163)], 24, 1.0, false)
			m.ball(Vector3(0, 0.148, 0), Vector3(0.018, 0.015, 0.018), 8, 5)
			m.at = Transform3D()
		"fur":
			top = 1.45
			m.of(FigureMesh.Kind.CLOTH, hc if hc else 0x5A4636, 0.95).on(HEAD)
			_shell(func(b: float) -> float: return 1.25 - 0.45 * maxf(cos(b), 0.0) + 0.1 * maxf(-cos(b), 0.0), 0.034)
			m.of(FigureMesh.Kind.HAIR, 0xCFC3AE, 1.0)
			var rings: Array[PackedVector3Array] = []
			for q: Array in [[-0.034, 0.176], [-0.040, 0.198], [-0.018, 0.222], [0.016, 0.224], [0.040, 0.204], [0.036, 0.178]]:
				var ring := PackedVector3Array()
				for j in 32:
					var a := TAU * j / 32
					ring.append(dir(a) * (q[1] + 0.005 * sin(j * 5.1 + q[0] * 90.0)) + Vector3(0, 1.312 + q[0] + 0.012 * cos(a), 0.004))
				rings.append(ring)
			m.loft(rings, 1.0, false)
			for s: int in [-1, 1]:
				m.ball(skull(1.62, 1.78 * s, 0.028), Vector3(0.024, 0.062, 0.045), 10, 7)
		"bun", "topknot":
			var high: bool = l.hat == "topknot"
			top = 1.50 if high else 1.46
			var c := Vector3(0, 1.425, 0.030) if high else Vector3(0, 1.372, 0.120)
			m.of(FigureMesh.Kind.HAIR, l.hair, 0.5).on(HEAD)
			if high:
				m.lathe([Vector3(0.030, 1.375, 0.030), Vector3(0.028, 1.40, 0.028), Vector3(0.050, 1.425, 0.048), Vector3(0.056, 1.452, 0.052), Vector3(0.040, 1.482, 0.038), Vector3(0.012, 1.495, 0.012)], 14)
			else:
				m.ball(c, Vector3(0.076, 0.064, 0.068), 16, 9)
			m.of(FigureMesh.Kind.CLOTH, l.trim, 0.8)
			if high:
				m.lathe([Vector3(0.034, 1.386, 0.034), Vector3(0.036, 1.394, 0.036), Vector3(0.036, 1.404, 0.036), Vector3(0.032, 1.410, 0.032)], 12)
			m.of(FigureMesh.Kind.WOOD, 0xC9B27C, 0.35)
			var y := c.y + (0.018 if high else 0.006)
			m.stick(Vector3(-0.125, y + 0.012, c.z), Vector3(0.115, y - 0.010, c.z - 0.012), 0.0055)
			m.ball(Vector3(-0.128, y + 0.012, c.z), Vector3(0.012, 0.012, 0.012), 8, 5)
		"buns":
			top = 1.44
			for s: int in [-1, 1]:
				m.of(FigureMesh.Kind.HAIR, l.hair, 0.5).on(HEAD)
				var c := Vector3(0.112 * s, 1.378, 0.026)
				m.ball(c, Vector3(0.056, 0.054, 0.054), 14, 8)
				m.of(FigureMesh.Kind.CLOTH, l.sash, 0.8)
				m.ball(c.lerp(SKULL, 0.18), Vector3(0.050, 0.030, 0.050), 12, 5)
		_:
			top = 1.41


func _beard() -> void:
	m.of(FigureMesh.Kind.HAIR, l.hair, 0.8).on(HEAD)
	var long: float = clampf(l.beard, 0.08, 0.40) if l.beard is float else 0.20
	var rings: Array[PackedVector3Array] = []
	for i in 9:
		var t := i / 8.0
		var w := lerpf(0.108, 0.010, pow(t, 1.25))
		var y := 1.135 - long * t - 0.030
		var z := -0.118 - 0.042 * sin(t * 2.4)
		var ring := PackedVector3Array()
		for j in 16:
			var a := TAU * j / 16
			var d := dir(a)
			ring.append(Vector3(d.x * w * (1.0 + 0.05 * sin(a * 5.0)), y + absf(d.x) * 0.085 * (1.0 - t) , z + d.z * lerpf(0.046, 0.010, t) + absf(d.x) * absf(d.x) * 0.075 * (1.0 - t)))
		rings.append(ring)
	m.loft(rings)
	for s: int in [-1, 1]:
		_stroke([Vector2(0.004 * s, l.eye_y - 0.066), Vector2(0.034 * s, l.eye_y - 0.070), Vector2(0.062 * s, l.eye_y - 0.094), Vector2(0.074 * s, l.eye_y - 0.125)], 0.0125, 0.009, 0.004)


## The scarf round the neck: two loose loops and a knot behind the left shoulder.
func _wrap() -> void:
	m.of(FigureMesh.Kind.CLOTH, l.scarf, 0.92).on(func(p: Vector3) -> PackedFloat32Array:
		var k := smoothstep(1.02, 1.11, p.y) * 0.6
		return PackedFloat32Array([CHEST, 1.0 - k, HEAD, k, 0, 0, 0, 0]))
	for q: Array in [[1.022, 0.148, 0.126, 0.036, 0.018, 0.0], [1.066, 0.122, 0.108, 0.034, -0.014, 1.7]]:
		var rings: Array[PackedVector3Array] = []
		for i in 33:
			var a := TAU * i / 32
			var d := dir(a)
			var c := d * Vector3(q[1], 0, q[2]) + Vector3(0, q[0] - 0.020 * cos(a) + q[4] * sin(a + q[5]), 0)
			var ring := PackedVector3Array()
			for j in 10:
				var b := TAU * j / 10
				var r: float = q[3] * (1.0 + 0.14 * sin(a * 5.0 + b * 2.0 + q[5]))
				ring.append(c + d * cos(b) * r * 0.82 + Vector3(0, sin(b) * r, 0))
			rings.append(ring)
		m.loft(rings, 0.95, false)
	m.on(CHEST)
	m.ball(TAILS + Vector3(0, 0.012, -0.012), Vector3(0.046, 0.038, 0.032), 12, 7)


const TAILS := Vector3(-0.055, 1.035, 0.150)     ## where the tails of the scarf begin


## ------------------------------------------------------------------ things

func _over(half: float, col: int, from := 1.0) -> void:
	# a strap from one shoulder to the other hip, front and back
	m.of(FigureMesh.Kind.CLOTH, col, 0.8).on(CHEST)
	var path := PackedVector3Array()
	var normals := PackedVector3Array()
	for i in 25:
		var a := TAU * i / 24.0 + PI * 0.5
		var y := 0.905 - 0.125 * sin(a) * from
		if y > 1.0:
			y = 1.0 + (y - 1.0) * 0.6
		var n := dir(a)
		path.append(body(a, y, 0.014))
		normals.append(n)
	m.strap(path, normals, half, 0.005)


func _pack() -> void:
	match l.pack:
		"umbrella":
			_over(0.013, 0x4A3423, -1.0)
		"basket":
			_over(0.014, 0x5B432B, 1.0)
			_over(0.014, 0x5B432B, -1.0)
			m.of(FigureMesh.Kind.STRAW, 0xA98955, 0.95).on(CHEST, Transform3D(Basis(Vector3.RIGHT, 0.06), Vector3(0, 0.62, 0.27)))
			var prof: Array[Vector3] = []
			for i in 13:
				var t := i / 12.0
				var r := lerpf(0.105, 0.158, t) + 0.004 * absf(sin(t * PI * 6.0))
				prof.append(Vector3(r, t * 0.38, r * 0.72))
			prof.append(Vector3(0.140, 0.375, 0.100))
			prof.append(Vector3(0.130, 0.30, 0.09))
			m.lathe(prof, 24, 0.95)
			m.of(FigureMesh.Kind.CLOTH, 0x8C9A6A, 0.9)
			for q: Vector3 in [Vector3(-0.05, 0.36, 0.01), Vector3(0.05, 0.37, -0.02), Vector3(0.01, 0.385, 0.04), Vector3(-0.01, 0.375, -0.05)]:
				m.ball(q, Vector3(0.058, 0.042, 0.050), 9, 6)
			m.at = Transform3D()
		"bundle":
			_over(0.016, _mix(l.pack_col, 0x20140C, 0.35), 1.0)
			m.of(FigureMesh.Kind.CLOTH, l.pack_col, 0.95).on(CHEST, Transform3D(Basis(Vector3.BACK, 0.18), Vector3(0, 0.88, 0.245)))
			var rings: Array[PackedVector3Array] = []
			for i in 11:
				var t := i / 10.0
				var ring := PackedVector3Array()
				for j in 16:
					var a := TAU * j / 16
					var r := 0.118 * pow(sin(PI * clampf(t, 0.045, 0.955)), 0.55)
					r *= 1.0 + 0.05 * sin(a * 4.0 + t * 9.0)
					ring.append(Vector3(lerpf(-0.235, 0.235, t), cos(a) * r, sin(a) * r * 0.86))
				rings.append(ring)
			m.loft(rings)
			for s: int in [-1, 1]:
				m.rod(PackedVector3Array([Vector3(0, 0.09, 0.05), Vector3(0.03 * s, 0.135, 0.045), Vector3(0.080 * s, 0.150, 0.03)]), Vector2(0.024, 0.009), 6, Vector3.RIGHT, 0.5)
			m.ball(Vector3(0, 0.112, 0.045), Vector3(0.030, 0.024, 0.024), 10, 6)
			m.at = Transform3D()
		"easel":
			_over(0.012, 0x5B432B, -1.0)
			m.on(CHEST, Transform3D(Basis(Vector3.BACK, 0.22), Vector3(0, 0.90, 0.20)))
			m.of(FigureMesh.Kind.WOOD, 0x8A6540, 0.7)
			for x: float in [-0.055, 0.0, 0.055]:
				m.stick(Vector3(x * 0.8, 0.42, 0.012 * absf(x) * 18.0), Vector3(x * 1.25, -0.44, 0.0), 0.011, 6)
			m.stick(Vector3(-0.085, 0.10, 0.018), Vector3(0.085, 0.10, 0.018), 0.010)
			m.of(FigureMesh.Kind.PAPER, 0xE4DAC2, 0.9)
			_board(Vector3(0, 0.02, 0.045), Vector3(0.165, 0.215, 0.010))
			m.of(FigureMesh.Kind.PAPER, 0xCDBF9F, 0.9)
			m.stick(Vector3(-0.19, 0.27, 0.05), Vector3(0.19, 0.27, 0.05), 0.030, 10)
			m.at = Transform3D()


## A flat board.
func _board(c: Vector3, h: Vector3) -> void:
	var rings: Array[PackedVector3Array] = []
	for q: Array in [[-1.0, 0.985], [-0.8, 1.0], [0.8, 1.0], [1.0, 0.985]]:
		var x := h.x * float(q[1])
		var y := h.y * float(q[1])
		rings.append(PackedVector3Array([c + Vector3(-x, -y, q[0] * h.z), c + Vector3(x, -y, q[0] * h.z), c + Vector3(x, y, q[0] * h.z), c + Vector3(-x, y, q[0] * h.z)]))
	m.loft(rings)


## Things in the hand are modelled round the fist: y up, -z away from the body.
func _hold() -> void:
	m.on(HOLD)
	match l.hold:
		"lantern":
			m.of(FigureMesh.Kind.WOOD, 0x4A3322, 0.6)
			m.rod(PackedVector3Array([Vector3(0, -0.040, 0.10), Vector3(0, 0.0, 0.0), Vector3(0, 0.055, -0.11), Vector3(0, 0.105, -0.21), TIP]), Vector2(0.0095, 0.0095), 8, Vector3.RIGHT, 0.7)
			m.ball(Vector3(0, -0.042, 0.105), Vector3(0.014, 0.014, 0.014), 8, 5)
			m.on(SWING)
			m.of(FigureMesh.Kind.CLOTH, l.scarf if l.scarf else l.sash, 0.9)
			m.stick(Vector3.ZERO, Vector3(0, -0.075, 0), 0.0035, 5)
			m.of(FigureMesh.Kind.WOOD, 0x2E2119, 0.5)
			m.lathe([Vector3(0.020, -0.070, 0.020), Vector3(0.044, -0.080, 0.044), Vector3(0.046, -0.094, 0.046), Vector3(0.040, -0.098, 0.040)], 16)
			m.lathe([Vector3(0.040, -0.242, 0.040), Vector3(0.046, -0.246, 0.046), Vector3(0.044, -0.260, 0.044), Vector3(0.018, -0.266, 0.018)], 16)
			m.of(FigureMesh.Kind.GLOW, 0xF3DDB0, 0.8)
			var prof: Array[Vector3] = []
			for i in 21:
				var t := i / 20.0
				var r := 0.042 + 0.034 * sin(PI * t) + 0.0032 * absf(sin(t * PI * 5.0))
				prof.append(Vector3(r, lerpf(-0.096, -0.244, t), r))
			m.lathe(prof, 20, 1.0, false)
			m.of(FigureMesh.Kind.CLOTH, l.scarf if l.scarf else l.sash, 0.9)
			m.stick(Vector3(0, -0.262, 0), Vector3(0, -0.325, 0), 0.009, 6, 1.5)
		"staff":
			m.of(FigureMesh.Kind.WOOD, 0x7A5C3C, 0.75)
			m.rod(PackedVector3Array([Vector3(0.004, -0.80, 0.010), Vector3(-0.006, -0.40, 0.0), Vector3(0, 0, 0), Vector3(0.010, 0.30, -0.006), Vector3(-0.004, 0.56, 0.004), Vector3(-0.030, 0.68, 0.0), Vector3(-0.012, 0.76, 0.0), Vector3(0.036, 0.74, 0.0)]), Vector2(0.015, 0.015), 8, Vector3.RIGHT, 1.25)
			m.of(FigureMesh.Kind.CLOTH, l.sash, 0.9)
			m.lathe([Vector3(0.019, 0.055, 0.019), Vector3(0.021, 0.03, 0.021), Vector3(0.021, -0.05, 0.021), Vector3(0.018, -0.07, 0.018)], 10)
		"broom":
			m.of(FigureMesh.Kind.WOOD, 0x9A7B4C, 0.75)
			m.stick(Vector3(0, 0.52, 0.02), Vector3(0, -0.52, -0.02), 0.012, 7)
			m.of(FigureMesh.Kind.STRAW, 0xB08C4E, 0.95)
			m.lathe([Vector3(0.022, -0.44, 0.022), Vector3(0.034, -0.49, 0.028), Vector3(0.050, -0.60, 0.034), Vector3(0.105, -0.76, 0.045), Vector3(0.118, -0.80, 0.045)], 16)
			m.of(FigureMesh.Kind.CLOTH, l.sash, 0.9)
			m.lathe([Vector3(0.036, -0.495, 0.030), Vector3(0.042, -0.50, 0.034), Vector3(0.045, -0.53, 0.036), Vector3(0.042, -0.545, 0.034)], 12)
		"fan":
			m.of(FigureMesh.Kind.PAPER, 0xE8DDC4, 0.85)
			var rings: Array[PackedVector3Array] = []
			for i in 25:
				var a := lerpf(-1.25, 1.25, i / 24.0)
				var d := Vector3(sin(a), cos(a), 0)
				var z := 0.007 if i % 2 else -0.007
				rings.append(PackedVector3Array([d * 0.075 + Vector3(0, 0, z * 0.4 - 0.0015), d * 0.215 + Vector3(0, 0, z - 0.0015), d * 0.215 + Vector3(0, 0, z + 0.0015), d * 0.075 + Vector3(0, 0, z * 0.4 + 0.0015)]))
			m.loft(rings)
			m.of(FigureMesh.Kind.CLOTH, l.trim, 0.85)
			rings = []
			for i in 25:
				var a := lerpf(-1.25, 1.25, i / 24.0)
				var d := Vector3(sin(a), cos(a), 0)
				var z := 0.007 if i % 2 else -0.007
				rings.append(PackedVector3Array([d * 0.175 + Vector3(0, 0, z - 0.003), d * 0.196 + Vector3(0, 0, z - 0.003), d * 0.196 + Vector3(0, 0, z + 0.003), d * 0.175 + Vector3(0, 0, z + 0.003)]))
			m.loft(rings)
			m.of(FigureMesh.Kind.WOOD, 0x3A2A1E, 0.5)
			for i in 7:
				var a := lerpf(-1.25, 1.25, i / 6.0)
				m.stick(Vector3(0, -0.01, 0), Vector3(sin(a), cos(a), 0) * 0.14, 0.005, 5)
		"brush":
			m.of(FigureMesh.Kind.WOOD, 0xA98A58, 0.5)
			m.stick(Vector3(0, 0.20, 0.07), Vector3(0, -0.055, -0.045), 0.0095, 8)
			m.of(FigureMesh.Kind.HAIR, 0xD8CDB4, 0.9)
			m.stick(Vector3(0, -0.050, -0.043), Vector3(0, -0.088, -0.060), 0.013, 8, 0.7)
			m.of(FigureMesh.Kind.HAIR, 0x1A1818, 0.6)
			m.stick(Vector3(0, -0.085, -0.058), Vector3(0, -0.125, -0.076), 0.011, 8, 0.15)
		"cup":
			m.of(FigureMesh.Kind.WOOD, 0x9DB5A6, 0.25)
			m.at = Transform3D(Basis(), Vector3(0, 0.012, -0.036))
			m.lathe([Vector3(0.020, -0.030, 0.020), Vector3(0.022, -0.024, 0.022), Vector3(0.036, -0.010, 0.036), Vector3(0.042, 0.022, 0.042), Vector3(0.039, 0.022, 0.039), Vector3(0.033, 0.004, 0.033)], 16)
			m.at = Transform3D()
		"basket":
			m.on(SWING).of(FigureMesh.Kind.STRAW, 0xB0925E, 0.95)
			var arc := PackedVector3Array()
			for i in 13:
				var a := lerpf(-PI * 0.5, PI * 0.5, i / 12.0)
				arc.append(Vector3(0, cos(a) * 0.155 - 0.155, sin(a) * 0.105))
			m.rod(arc, Vector2(0.010, 0.006), 6, Vector3.RIGHT)
			var prof: Array[Vector3] = []
			for i in 9:
				var t := i / 8.0
				var r := lerpf(0.118, 0.085, t * t) + 0.004 * absf(sin(t * PI * 4.0))
				prof.append(Vector3(r * 0.82, -0.150 - 0.115 * t, r))
			prof.push_front(Vector3(0.080, -0.165, 0.100))
			m.lathe(prof, 20, 0.95)
			m.of(FigureMesh.Kind.PAPER, 0xD8B45A, 0.6)
			for q: Vector3 in [Vector3(-0.03, -0.155, 0.04), Vector3(0.035, -0.152, 0.02), Vector3(0.0, -0.150, -0.045), Vector3(0.01, -0.138, 0.0)]:
				m.ball(q, Vector3(0.034, 0.030, 0.034), 9, 6)
