extends Node3D
## The poem on the rock by the pool. Three words have fallen out of it and swim about with others that would like to be in a poem.
## Walk into one and it comes along; put it into the gap. A wrong one shakes itself and swims off for good.

signal solved
signal placed(gap: int)

const ZH_AT: Array[int] = [1, 2, 3]   ## the gap of the rock that each missing word belongs to
const EN_AT: Array[int] = [1, 3, 2]
const NEAR := 2.2
const SWAP := 1.1                     ## with a word at one's side already, another has to be meant
const INK := Color(0.035, 0.036, 0.045)
const PAPER := Color(0.93, 0.90, 0.83)
const FISH := 7
const CLEAR: Array[float] = [0.10, -0.12, 0.0]   ## how far a line in English stands off the middle of its gap, clear of the next one's

class Word:
	var sign: Label3D
	var right := false
	var at := 0.0                     ## its place in the round, radians
	var far := 1.0                    ## how wide its round is
	var hurry := 0.0                  ## let go or offended: seconds of swimming fast
	var gone := false                 ## it has been tried here and will not come back for this gap
	var from := Vector3.ZERO
	var show := 0.0

var gap := 0                          ## the one to be filled now, 0..3
var held: Word
var middle := Vector3.ZERO            ## of the round the words swim

var _rock: Prop
var _words: Array[Word] = []
var _written: Array[Node] = []        ## what stands on the rock
var _spot: Spot
var _ask: Label3D                     ## stands in the gap that is to be filled now
var _lang := ""
var _busy := false
var _fish: Array[Prop] = []
var _t := 0.0


## rock: the prop with the marks gap_1..3. swim: the middle of their round. done: how many gaps are filled already.
func setup(rock: Prop, swim: Vector3, done: int) -> void:
	_rock = rock
	middle = swim
	gap = done
	_spot = Spot.new("inkcloud.use.set", 4.6, _set_in)
	_spot.rank = 2
	_spot.enabled = false
	var foot := rock.at("gap_2").origin - rock.global_basis.z * 0.9
	foot.y = World.current.land.y_at(foot.x, foot.z) + 0.4
	_spot.position = foot
	add_child(_spot)
	for i in FISH:
		var f := Prop.make("koi", false)
		f.scale = Vector3.ONE * (1.5 + 0.13 * (i * 3 % 5))
		f.visible = false
		f.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF      # and so do they
		add_child(f)
		_fish.append(f)
	_write()
	_let_swim()
	Text.changed.connect(_again)


## In front of the rock, where the gap can be reached.
func foot() -> Vector3:
	return _spot.global_position


## Where the word is that belongs into the gap.
func right_word() -> Vector3:
	for w in _words:
		if w.right:
			return w.sign.global_position
	return middle


func _again() -> void:
	if not _busy:
		held = null
		_write()
		_let_swim()


func _exit_tree() -> void:
	if Text.changed.is_connected(_again):
		Text.changed.disconnect(_again)


## ------------------------------------------------------------------ what is written

func _label(text: String, high: float, font := "brush") -> Label3D:
	var l := Label3D.new()
	l.font = Ink.face(font)
	l.font_size = 96
	l.pixel_size = high / 96.0
	l.outline_size = 0
	l.text = text
	l.modulate = INK
	l.shaded = false
	l.double_sided = false
	l.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	return l


## Puts a label on the face of the rock: across to the reader's right, up from the ground, metres.
func _on_rock(text: String, across: float, up: float, high: float, align := HORIZONTAL_ALIGNMENT_CENTER, font := "brush") -> Label3D:
	var l := _label(text, high, font)
	l.horizontal_alignment = align
	# the rock is dark in most hours: ink needs a pale edge there, and small letters have to be pale themselves
	l.outline_size = 12
	l.outline_modulate = Color(PAPER, 0.75)
	if font != "brush":
		l.modulate = PAPER
		l.outline_modulate = Color(INK, 0.6)
	var face := _rock.at("gap_1").origin
	var local := _rock.global_transform.affine_inverse() * face
	_rock.add_child(l)
	l.position = Vector3(-across, up, local.z - 0.03)
	l.rotation.y = PI
	_written.append(l)
	return l


func _marks() -> Array[int]:
	return ZH_AT if Text.lang == "zh" else EN_AT


## Across and up of the place a missing word has on the rock.
func _gap_at(i: int) -> Vector2:
	var p := _rock.global_transform.affine_inverse() * _rock.at("gap_%d" % _marks()[i]).origin
	return Vector2(-p.x, p.y)


func _write() -> void:
	for l in _written:
		l.queue_free()
	_written.clear()
	var zh := Text.lang == "zh"
	if zh:
		_down(Text.t("inkcloud.poem.title"), 2.45, 3.12, 0.34, -1)
	else:
		_on_rock(Text.t("inkcloud.poem.title"), 0.0, 3.3, 0.20, HORIZONTAL_ALIGNMENT_CENTER, "soft")
	var missing := 0
	for r in 6:
		var row := Text.t("inkcloud.poem.row.%d" % (r + 1))
		var here := -1
		if row.contains("_"):
			here = missing
			missing += 1
		if zh:
			_down(row, 1.75 - r * 0.70, 3.12, 0.56, here)
		elif row.length() > 2:
			_across(row, [3.0, 2.45, 2.10, 1.55, 1.05, 0.0][r], here)
	for i in gap:
		_fill(i)


## One line in Chinese, from the top down; the signs above and below a gap keep clear of it.
func _down(row: String, across: float, top: float, high: float, missing: int) -> void:
	var step := high * 0.98
	var y := top
	if missing >= 0:
		y = _gap_at(missing).y + 0.60 + (row.find("_") - 1) * step
	for i in row.length():
		if row[i] == "_":
			y = _gap_at(missing).y - 0.60
			continue
		_on_rock(row[i], across, y, high)
		y -= step


func _across(row: String, up: float, missing: int) -> void:
	if missing < 0:
		_on_rock(row, 0.0, up, 0.285, HORIZONTAL_ALIGNMENT_CENTER, "text")
		return
	var g := _gap_at(missing)
	var parts := row.split("_")
	if parts[0].strip_edges() != "":
		_on_rock(parts[0].strip_edges(), g.x - 0.40, g.y + CLEAR[missing], 0.285, HORIZONTAL_ALIGNMENT_RIGHT, "text")
	if parts[1].strip_edges() != "":
		_on_rock(parts[1].strip_edges(), g.x + 0.40, g.y + CLEAR[missing], 0.285, HORIZONTAL_ALIGNMENT_LEFT, "text")


func _fill(i: int) -> Label3D:
	var g := _gap_at(i)
	return _on_rock(Text.t("inkcloud.poem.gap.%d" % (i + 1)), g.x, g.y, 0.60 if Text.lang == "zh" else 0.30)


## ------------------------------------------------------------------ what swims

func _let_swim() -> void:
	for w in _words:
		w.sign.queue_free()
	_words.clear()
	if _ask:
		_ask.queue_free()
		_ask = null
	if gap >= 3:
		return
	var g := _gap_at(gap)
	_ask = _on_rock(Text.t("inkcloud.poem.ask"), g.x, g.y, 0.52)
	_ask.modulate = Color(Ink.SEAL)
	_written.erase(_ask)
	var keys := Text.keys("inkcloud.poem.gap.%d" % (gap + 1))
	for i in keys.size():
		var w := Word.new()
		w.sign = _label(Text.t(keys[i]), 1.25 if Text.lang == "zh" else 0.85)
		w.sign.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
		w.sign.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF      # it swims in _process
		w.sign.outline_size = 14
		w.sign.outline_modulate = PAPER
		w.right = i == 0
		w.at = TAU * ((i * 2 + gap) % keys.size()) / keys.size() + gap
		w.far = 0.82 + 0.30 * (i % 2)
		w.sign.position = _swims(w)
		add_child(w.sign)
		_words.append(w)


func _swims(w: Word) -> Vector3:
	var p := middle + Vector3(cos(w.at) * 7.4, 0, sin(w.at) * 5.4) * w.far
	p.y = maxf(World.current.land.y_at(p.x, p.z), middle.y - 0.4) + 1.35 + 0.16 * sin(_t * 1.7 + w.at * 3.0)
	return p


func _process(delta: float) -> void:
	_t += delta
	var p := World.current.player if World.current else null
	if p == null or p.global_position.distance_squared_to(middle) > 14400.0:
		return
	for i in _fish.size():
		if _fish[i].visible:
			_glide(_fish[i], i)
	if _ask:
		_ask.scale = Vector3.ONE * (1.0 + 0.12 * sin(_t * 3.0))
	for w in _words:
		w.show = move_toward(w.show, 0.0 if w.gone and w.hurry < 1.2 else 1.0, delta * 1.2)
		w.sign.modulate.a = w.show
		w.sign.outline_modulate.a = w.show * 0.9
		w.hurry = maxf(0.0, w.hurry - delta)
		if _busy and w == held:
			continue
		var to: Vector3
		if w == held:
			to = p.global_position + p.facing().cross(Vector3.UP) * 0.95 + Vector3.UP * (2.05 + 0.06 * sin(_t * 3.0)) - p.facing() * 0.2
		else:
			w.at += delta * (0.13 + 1.1 * minf(w.hurry, 1.0)) * (1.0 if w.far > 0.9 else -1.0)
			to = _swims(w)
		w.sign.position = w.sign.position.lerp(to, 1.0 - exp(-delta * (7.0 if w == held else 2.6)))
		w.sign.scale = w.sign.scale.lerp(Vector3.ONE * (0.6 if w == held else 1.0), 1.0 - exp(-delta * 6.0))
		w.sign.rotation.z = 0.10 * sin(_t * 1.3 + w.at * 5.0)
		if w != held and not w.gone and w.hurry <= 0.0 and w.show >= 1.0 and not _busy and not p.held:
			var d := p.global_position + Vector3.UP * 1.0 - w.sign.position
			if Vector2(d.x, d.z).length() < (SWAP if held else NEAR) and absf(d.y) < 2.4:
				_catch(w)
	_spot.enabled = held != null and not _busy


func _catch(w: Word) -> void:
	if held:
		held.hurry = 1.2
	held = w
	Sound.play("swim", w.sign.position, -6.0, 1.3)
	Sound.note("n_pluck", 4 + _words.find(w), w.sign.position)
	Fx.burst("ink", w.sign.position, {size = 0.8, amount = 0.6})


func _set_in() -> void:
	var w := held
	if w == null:
		return
	_busy = true
	var p := World.current.player
	p.figure.play("point")
	var g := _gap_at(gap)
	var to := _rock.global_transform * Vector3(-g.x, g.y, (_rock.global_transform.affine_inverse() * _rock.at("gap_1").origin).z - 0.25)
	var from := w.sign.position
	var t := create_tween()
	t.tween_method(func(k: float) -> void:
		w.sign.position = from.lerp(to, k) + Vector3.UP * sin(PI * k) * 0.7
		w.sign.scale = Vector3.ONE * lerpf(0.6, 0.5, k), 0.0, 1.0, 0.65).set_trans(Tween.TRANS_SINE)
	await t.finished
	held = null
	if w.right:
		_fill(gap)
		gap += 1
		Sound.note("n_bell", [0, 4, 7][gap - 1], to)
		Sound.play("splash", to, -8.0, 0.7)
		Fx.burst("ink", to, {size = 1.1})
		Fx.burst("light", to, {size = 0.7})
		_let_swim()
		_busy = false
		placed.emit(gap)
		if gap >= 3:
			solved.emit()
		return
	Sound.note("n_drum", 1, to, -3.0)
	var home := w.sign.position
	t = create_tween()
	t.tween_method(func(k: float) -> void: w.sign.position = home + _rock.global_basis.x * 0.16 * sin(k * 34.0) * (1.0 - k), 0.0, 1.0, 0.55)
	await t.finished
	Sound.play("splash", to, -10.0, 1.5)
	w.hurry = 2.6
	w.gone = true
	Ui.toast("inkcloud.toast.hint.%d" % (gap + 1))
	_busy = false


## ------------------------------------------------------------------ afterwards

## The words that were left over become fish. at: the pool.
func let_fish(at: Vector3) -> void:
	for f in _fish:
		f.set_meta("pool", at)
		f.visible = true
	Sound.play("splash", at, -4.0)


func _glide(f: Prop, i: int) -> void:
	var pool: Vector3 = f.get_meta("pool")
	var way := 1.0 if i % 3 else -1.0
	var a := _t * (0.16 + 0.035 * (i % 4)) * way + i * 2.4
	var r := 3.0 + 0.85 * i + 0.8 * sin(_t * 0.37 + i)
	f.position = pool + Vector3(cos(a) * r, -0.10 + 0.05 * sin(_t * 0.8 + i), sin(a) * r)
	f.rotation.y = -a + (PI if way > 0.0 else 0.0) + 0.16 * sin(_t * 5.0 + i * 2.0)
