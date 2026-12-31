extends Node
## Autoload "Sound". Plays sound/<name>.ogg, or one of sound/<name>_1.ogg, _2 … picked at random.
## A name without a file is silent, so code can call sounds before they are made. The list of names is in docs/MAKING.md.
##
## Everything runs through two buses, Music and Effects; ambience has its own, Air, inside Effects, so the Hush can muffle it.
## Tuned sounds (n_*) are sung on C and exist in three octaves: n_bell, n_bell_up, n_bell_top.

const VOICES := 24
const FLAT_VOICES := 8
const SAME := 4                          ## how many of one name may sound at once
const SAME_TUNED := 8                    ## and of one that is sung on notes: a fifth note must not cut the first, which still rings
const LOOP_FADE := 0.4                   ## seconds from silent to full
const OPEN := 20000.0                    ## the low-pass when nothing is muffled, Hz
const MUFFLED := 520.0

## Steps in semitones from C for the music of each world: the root, then the notes above it.
## The motif 1 5 4 8 is in all of them, and so are D, G and A, the notes of level, vista and lamp.
const SCALES := {
	title = [2, [0, 2, 5, 7, 9]],
	isles = [2, [0, 2, 5, 7, 9]],
	celadon = [0, [0, 2, 5, 7, 9]],
	sandfall = [-3, [0, 3, 5, 7, 10]],
	clockmoon = [-5, [0, 2, 4, 7, 9]],
	inkcloud = [2, [0, 2, 5, 7, 10]],
	candlestar = [2, [0, 2, 5, 7, 9]],
	mote = [-3, [0, 2, 5, 7, 9]],
	warden = [2, [0, 3, 5, 7, 10]],
	ascent = [2, [0, 2, 5, 7, 9]],
}

## How far things carry: [metres at full loudness, metres to silence]. Everything else is REACH.
const REACH := [7.0, 120.0]
const REACHES := {
	step_ = [5.0, 45.0], swim = [6.0, 60.0], shade_ = [7.0, 60.0], talk = [6.0, 40.0], n_glimmer = [8.0, 80.0],
	n_bell = [12.0, 260.0], beacon_ = [22.0, 600.0], lamp_kindle = [10.0, 160.0], hush_clear = [16.0, 300.0],
	gull = [16.0, 320.0], crane = [22.0, 420.0], whale = [45.0, 1200.0], manta = [35.0, 900.0], moth = [26.0, 600.0],
	dragon = [50.0, 1400.0], peng = [60.0, 1600.0], buffalo = [10.0, 180.0], camel = [10.0, 180.0], monkey = [10.0, 180.0],
	fox = [9.0, 160.0], songbird = [8.0, 110.0], thunder = [60.0, 1600.0], glass_ = [30.0, 900.0], ring_all = [30.0, 900.0],
	waterfall = [16.0, 260.0], sandfall = [22.0, 420.0], waves = [12.0, 180.0], river = [9.0, 120.0], gears = [10.0, 160.0],
	fire = [3.5, 40.0], updraft = [8.0, 110.0], boat_ = [6.0, 70.0], giant_ = [500.0, 6000.0],
}

## Sounds the music bows to: [decibels down, seconds].
const DIPS := {
	talk = [3.0, 1.6], level = [6.0, 2.6], ability = [8.0, 4.5], favour = [4.0, 2.0], vista = [5.0, 4.0], ring_all = [6.0, 4.0],
	lamp_kindle = [3.0, 1.8], beacon_open = [4.0, 2.5], beacon_kindle = [8.0, 5.0], hush_clear = [4.0, 2.5], glass_break = [9.0, 3.0],
	glass_ring = [6.0, 4.0], whale = [4.0, 5.0], dragon = [4.0, 4.0], peng = [4.0, 5.0], faint = [8.0, 3.0], keepsake_in = [5.0, 2.5],
	keepsake_out = [5.0, 2.5],
}

## Names that wander less in pitch than the rest, or not at all.
const STEADY: Array[String] = [
	"level", "boon", "ability", "favour", "vista", "ring_all", "lamp_kindle", "beacon_kindle", "ui_", "keepsake_", "umbrella_",
	"pickup", "ascent_rise", "glass_ring", "wake", "hush_clear",
]


## Something endless: a loop in the world, a bed of ambience, a piece of music.
class Bed:
	var player: Node                     ## AudioStreamPlayer, or AudioStreamPlayer3D when it hangs on something
	var node: Node3D
	var held := false                    ## it was given a node, which may be gone by now
	var now := 0.0
	var to := 0.0
	var rate := 1.0                      ## per second


var _files: Dictionary = {}              ## name -> Array of paths, found once
var _cache: Dictionary = {}              ## path -> AudioStream
var _last: Dictionary = {}               ## name -> the variant played last
var _when: Dictionary = {}               ## name -> msec it was last played
var _warm: Array[String] = []            ## paths still to be loaded, one a frame
var _near: Array[AudioStreamPlayer3D] = []
var _flat: Array[AudioStreamPlayer] = []
var _near_name: Array[String] = []
var _near_at: PackedInt64Array = []
var _flat_name: Array[String] = []
var _flat_at: PackedInt64Array = []
var _loops: Dictionary = {}              ## name -> {id of the node, 0 for none -> Bed}
var _air: Dictionary = {}                ## name -> Bed
var _songs: Array[Bed] = []              ## the last one is the piece playing now
var _song := ""
var _song_path := ""                     ## being loaded
var _song_fade := 3.0
var _ear := Vector3.INF                  ## where the camera is
var _hush := 0.0
var _indoors := 0.0
var _roof := 0.0                      ## the same, eased
var _dip := 0.0
var _dip_to := 0.0
var _dip_left := 0.0
var _music_bus := 0
var _air_bus := 0
var _music_db := 0.0
var _music_low: AudioEffectLowPassFilter
var _air_low: AudioEffectLowPassFilter


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_make_buses()
	_find_files()
	for i in VOICES:
		var p := AudioStreamPlayer3D.new()
		p.bus = &"Effects"
		_shape(p, "")
		add_child(p)
		_near.append(p)
		_near_name.append("")
		_near_at.append(0)
	for i in FLAT_VOICES:
		var p := AudioStreamPlayer.new()
		p.bus = &"Effects"
		add_child(p)
		_flat.append(p)
		_flat_name.append("")
		_flat_at.append(0)
	volume(Save.prefs.music, Save.prefs.effects)


## One sound. at: where in the world, or Vector3.INF for everywhere. Returns nothing: fire and forget.
func play(name: String, at := Vector3.INF, db := 0.0, pitch := 1.0) -> void:
	var path := _pick(name)
	if path == "":
		return
	_voice(name, path, at, db, pitch * (1.0 if _is(name, STEADY) else randf_range(0.94, 1.06)))


## A note of the world's scale, 0 = its lowest: for glimmers that climb a tune, chimes, bells.
func note(name: String, degree: int, at := Vector3.INF, db := 0.0) -> void:
	var scale: Array = SCALES.get(_song, SCALES.get(Game.world, SCALES.isles))
	var steps: Array = scale[1]
	var half: int = scale[0] + steps[posmod(degree, steps.size())] + 12 * floori(float(degree) / steps.size())
	var octave := clampi(floori(half / 12.0), 0, 2)
	var path := _pick(name + ["", "_up", "_top"][octave])
	if path == "":
		octave = 0
		path = _pick(name)
	if path != "":
		_voice(name, path, at, db, pow(2.0, clampf(half / 12.0 - octave, -2.0, 2.0)))


## Fades to a piece of music (sound/music/<name>.ogg), "" for silence.
func music(name: String, seconds := 3.0) -> void:
	if name == _song:
		return
	_song = name
	_song_fade = maxf(seconds, 0.05)
	for b in _songs:
		b.to = 0.0
		b.rate = 1.0 / _song_fade
	_song_path = _pick("music/" + name) if name != "" else ""
	if _song_path != "" and not _cache.has(_song_path):
		ResourceLoader.load_threaded_request(_song_path)


## Endless background sounds and their loudness 0..1: Sound.ambience({waves = 0.8, wind = 0.3}). Fades from what was.
func ambience(mix: Dictionary, seconds := 2.0) -> void:
	for k: String in _air:
		if not mix.has(k):
			_aim(_air[k], 0.0, seconds)
	for k: String in mix:
		var amount := clampf(mix[k], 0.0, 1.0)
		if not _air.has(k):
			if amount <= 0.0 or _pick(k) == "":
				continue
			_air[k] = _bed(k, &"Air", null, false)
		_aim(_air[k], amount, seconds)


## A loop bound to something in the world, or to the traveller when node is null: name, 0..1. 0 stops it.
## Sound.loop("hush", amount) also takes the brightness out of the music and the air.
func loop(name: String, amount: float, node: Node3D = null) -> void:
	amount = clampf(amount, 0.0, 1.0)
	if name == "hush":
		_hush = amount
	var id := node.get_instance_id() if node else 0
	var beds: Dictionary = _loops.get_or_add(name, {})
	if not beds.has(id):
		if amount <= 0.0 or _pick(name) == "":
			return
		beds[id] = _bed(name, &"Effects", node, node != null)
	_aim(beds[id], amount, LOOP_FADE)


## Under a roof the wind and the sea are quieter and duller: 0 or 1.
func indoors(amount: float) -> void:
	_indoors = amount


## Lets the music step back for a while: decibels, seconds.
func dip(db: float, seconds: float) -> void:
	if db >= _dip_to or _dip_left <= 0.0:
		_dip_to = db
	_dip_left = maxf(_dip_left, seconds)


## Stops every loop and sound of the world, quickly but without a click: for leaving it. Music stays.
func still(seconds := 0.6) -> void:
	ambience({}, seconds)
	_hush = 0.0
	_indoors = 0.0
	for beds: Dictionary in _loops.values():
		for b: Bed in beds.values():
			_aim(b, 0.0, seconds)


## Music and effects, 0..1.
func volume(music_amount: float, effects_amount: float) -> void:
	_set_volume(&"Music", music_amount)
	_set_volume(&"Effects", effects_amount)


func _process(delta: float) -> void:
	if not _warm.is_empty():
		_stream(_warm.pop_back())
	if _song_path != "":
		_start_song()
	var cam := get_viewport().get_camera_3d()
	_ear = cam.global_position if cam else Vector3.INF
	for i in range(_songs.size() - 1, -1, -1):
		if not _move(_songs[i], delta):
			_songs.remove_at(i)
		elif _song == "ascent":
			_songs[i].player.stream_paused = get_tree().paused        # the ride out of a world is played to this piece: both wait together
	_move_all(_air, delta)
	for beds: Dictionary in _loops.values():
		_move_all(beds, delta)
	_muffle(delta)


## ---------------------------------------------------------------- one sound

## A file for a name: one of its variants, never the same twice running. "" when there is none.
func _pick(name: String) -> String:
	if not _files.has(name):
		return ""
	var all: Array = _files[name]
	if all.size() == 1:
		return all[0]
	var i := randi() % all.size()
	if i == _last.get(name, -1):
		i = (i + 1 + randi() % (all.size() - 1)) % all.size()
	_last[name] = i
	return all[i]


func _stream(path: String) -> AudioStream:
	if not _cache.has(path):
		_cache[path] = load(path)
	return _cache[path]


func _voice(name: String, path: String, at: Vector3, db: float, pitch: float) -> void:
	var now := Time.get_ticks_msec()
	if now - _when.get(name, -1000) < 25:
		return
	var i := 0
	if DIPS.has(name) and (not at.is_finite() or _heard(name, at)):
		dip(DIPS[name][0], DIPS[name][1])
	if at.is_finite():
		if not _heard(name, at):
			return
		i = _free(_near, _near_name, _near_at, name)
		var p := _near[i]
		_shape(p, name)
		p.global_position = at
		p.reset_physics_interpolation()
		_near_name[i] = name
		_near_at[i] = now
		_start(p, path, db - 1.5 * mini(_count(_near, _near_name, name, i), SAME - 1), pitch)
	else:
		i = _free(_flat, _flat_name, _flat_at, name)
		_flat_name[i] = name
		_flat_at[i] = now
		_start(_flat[i], path, db - 1.5 * _count(_flat, _flat_name, name, i), pitch)
	_when[name] = now


func _start(p: Node, path: String, db: float, pitch: float) -> void:
	p.stream = _stream(path)
	p.volume_db = db
	p.pitch_scale = pitch
	p.play()


## The place for a new sound: the oldest of its own name if there are too many, else an idle one, else the oldest of all.
func _free(pool: Array, names: Array[String], since: PackedInt64Array, name: String) -> int:
	var idle := -1
	var oldest := 0
	var twin := -1
	var twins := 0
	for i in pool.size():
		if not pool[i].playing:
			idle = i
			continue
		if since[i] < since[oldest] or not pool[oldest].playing:
			oldest = i
		if names[i] == name:
			twins += 1
			if twin < 0 or since[i] < since[twin]:
				twin = i
	if twins >= (SAME_TUNED if name.begins_with("n_") and pool.size() > SAME_TUNED else SAME):
		return twin
	return idle if idle >= 0 else oldest


## How many others of this name are sounding.
func _count(pool: Array, names: Array[String], name: String, but: int) -> int:
	var n := 0
	for i in pool.size():
		if i != but and names[i] == name and pool[i].playing:
			n += 1
	return n


func _heard(name: String, at: Vector3) -> bool:
	return not _ear.is_finite() or _ear.distance_to(at) < _reach(name)[1]


## Fall-off for a wide outdoor world: full loudness close by, then thinner and duller with distance.
func _shape(p: AudioStreamPlayer3D, name: String) -> void:
	var r := _reach(name)
	p.unit_size = r[0]
	p.max_distance = r[1]
	p.max_db = 0.0
	p.panning_strength = 0.8
	p.attenuation_filter_cutoff_hz = 6500.0
	p.attenuation_filter_db = -14.0


func _reach(name: String) -> Array:
	if REACHES.has(name):
		return REACHES[name]
	for k: String in REACHES:
		if name.begins_with(k):
			return REACHES[k]
	return REACH


static func _is(name: String, list: Array[String]) -> bool:
	for k in list:
		if name.begins_with(k):
			return true
	return false


## ---------------------------------------------------------------- what goes on and on

func _bed(name: String, bus: StringName, node: Node3D, held: bool) -> Bed:
	var b := Bed.new()
	b.node = node
	b.held = held
	if held:
		b.player = AudioStreamPlayer3D.new()
		_shape(b.player, name)
	else:
		b.player = AudioStreamPlayer.new()
	b.player.bus = bus
	b.player.volume_db = -80.0
	var s := _stream(_pick(name))
	if s is AudioStreamOggVorbis:
		s.loop = true
	b.player.stream = s
	add_child(b.player)
	if held:
		b.player.global_position = node.global_position if node.is_inside_tree() else Vector3.ZERO
	b.player.play(randf() * s.get_length() if bus != &"Music" else 0.0)
	return b


func _aim(b: Bed, to: float, seconds: float) -> void:
	b.to = to
	b.rate = 1.0 / maxf(seconds, 0.05)


## Moves a bed towards its loudness. False when it has faded away and is gone.
func _move(b: Bed, delta: float) -> bool:
	if b.held:
		if is_instance_valid(b.node) and b.node.is_inside_tree():
			b.player.global_position = b.node.global_position
			b.player.stream_paused = _ear.is_finite() and _ear.distance_to(b.player.global_position) > b.player.max_distance
		else:
			b.to = 0.0
	if b.now != b.to:
		b.now = move_toward(b.now, b.to, delta * b.rate)
		b.player.volume_db = linear_to_db(maxf(pow(b.now, 1.5), 0.0001))
	if b.now <= 0.0 and b.to <= 0.0 or not (b.player.playing or b.player.stream_paused):
		b.player.queue_free()
		return false
	return true


func _move_all(beds: Dictionary, delta: float) -> void:
	for k: Variant in beds.keys():
		if not _move(beds[k], delta):
			beds.erase(k)


func _start_song() -> void:
	if not _cache.has(_song_path):
		if ResourceLoader.load_threaded_get_status(_song_path) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			return
		_cache[_song_path] = ResourceLoader.load_threaded_get(_song_path)
	_song_path = ""
	var b := _bed("music/" + _song, &"Music", null, false)
	b.player.stream.loop = _song != "ascent"
	_aim(b, 1.0, _song_fade if _songs.size() or _song_fade < 1.0 else minf(_song_fade, 1.5))
	_songs.append(b)


## ---------------------------------------------------------------- buses

func _make_buses() -> void:
	AudioServer.add_bus_effect(0, _limiter())
	_music_bus = _add_bus(&"Music", &"Master")
	_add_bus(&"Effects", &"Master")
	_air_bus = _add_bus(&"Air", &"Effects")
	_music_low = _add_low(_music_bus)
	_air_low = _add_low(_air_bus)


func _add_bus(bus: StringName, into: StringName) -> int:
	AudioServer.add_bus()
	var i := AudioServer.bus_count - 1
	AudioServer.set_bus_name(i, bus)
	AudioServer.set_bus_send(i, into)
	return i


func _limiter() -> AudioEffectHardLimiter:
	var l := AudioEffectHardLimiter.new()
	l.ceiling_db = -1.0
	l.release = 0.25
	return l


func _add_low(bus: int) -> AudioEffectLowPassFilter:
	var f := AudioEffectLowPassFilter.new()
	f.cutoff_hz = OPEN
	f.resonance = 0.3
	f.db = AudioEffectFilter.FILTER_12DB
	AudioServer.add_bus_effect(bus, f)
	AudioServer.set_bus_effect_enabled(bus, 0, false)
	return f


func _set_volume(bus: StringName, amount: float) -> void:
	var i := AudioServer.get_bus_index(bus)
	var db := linear_to_db(maxf(pow(clampf(amount, 0.0, 1.0), 1.6), 0.0001))
	AudioServer.set_bus_mute(i, amount <= 0.001)
	if bus == &"Music":
		_music_db = db
	else:
		AudioServer.set_bus_volume_db(i, db)


## The Hush closes over music and air; a dip lets something important through.
func _muffle(delta: float) -> void:
	_dip_left -= delta
	if _dip_left <= 0.0:
		_dip_to = 0.0
	_dip = lerpf(_dip, _dip_to, 1.0 - exp(-delta * (6.0 if _dip_to > _dip else 1.1)))
	var hush := smoothstep(0.0, 1.0, _hush)
	AudioServer.set_bus_volume_db(_music_bus, _music_db - _dip - 5.0 * hush)
	var want := OPEN * pow(MUFFLED / OPEN, hush)
	var cut := lerpf(_music_low.cutoff_hz, want, 1.0 - exp(-delta * 3.0))
	var on := cut < OPEN * 0.95
	_music_low.cutoff_hz = cut
	_roof = lerpf(_roof, _indoors, 1.0 - exp(-delta * 4.0))
	var air := cut * lerpf(1.0, 0.055, _roof)
	_air_low.cutoff_hz = air
	AudioServer.set_bus_volume_db(_air_bus, -5.0 * _roof)
	AudioServer.set_bus_effect_enabled(_music_bus, 0, on)
	AudioServer.set_bus_effect_enabled(_air_bus, 0, air < OPEN * 0.95)


## ---------------------------------------------------------------- files

func _find_files() -> void:
	for folder: String in ["", "music/"]:
		var dir := "res://sound/" + folder
		if not DirAccess.dir_exists_absolute(dir):
			continue
		for f in ResourceLoader.list_directory(dir):
			if f.get_extension() != "ogg":
				continue
			var name: String = folder + f.get_basename()
			_files.get_or_add(name, []).append(dir + f)              # one variant can also be asked for by its number
			var tail := name.get_slice("_", name.get_slice_count("_") - 1)
			if tail.is_valid_int():
				_files.get_or_add(name.trim_suffix("_" + tail), []).append(dir + f)
			if folder == "":
				_warm.append(dir + f)
