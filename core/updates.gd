extends Node
## Autoload "Updates". Looks for a newer version among the releases on GitHub, fetches it, proves it and puts it in the place of this one.
##
## Every release carries a small file, latest.json, and GitHub always leads to the newest one. It says which version it is, what is new
## and where the packages are, with the size and the SHA-256 of each. It is signed: a changed file, or one of somebody else, is not
## believed. How the releases are made is told in docs/MAKING.md.
## The package comes in pieces, so a download that was cut off goes on where it stopped. The new version is laid next to this one, and
## only when the game closes do the two change places, by renaming: there is never half a game.

signal changed

enum Now { QUIET, ASKING, NEWEST, FOUND, LOADING, PROVING, READY, GOING, FAILED }

const HOME := "https://github.com/XZL-CODE/World-Beyond-Worlds/releases/"
const KEY := "RWSr9Nko9zQ9rlhMI5EytMCojW/GRYsBmuhZQWjmm3MBel010gXTFaQ2"     ## the public half of the author's key
const APP := "com.worldbeyondworlds.game"                                  ## the same key signs other programs as well
const DEN := "user://update"
const DAY := 86400
const PATIENCE := 25000                ## milliseconds without a single new byte
const PIECE := Vector2i(1 << 20, 32 << 20)

var now := Now.QUIET
var why := ""                          ## why it failed: net, bad, disk, place, moved or self
var found := {}                        ## the newer version: version, date, notes, url, size, sha256
var have := 0                          ## bytes of it that are here

# a test puts its own in place of these
var home := HOME
var key := KEY
var system := {"macOS": "macos-arm64", "Windows": "windows-x86_64"}.get(OS.get_name(), "") as String
var place := ""                        ## what is replaced: the .app on a Mac, the .exe on Windows. "" when this is no packed game
var trust: TLSOptions

var _ways: Array = []                  ## proxies to try, [host, port], the last one is none at all
var _stopped := false
var _swap := false                     ## the two change places when the game closes
var _tasks: Array[int] = []            ## what runs on threads for this
var _gone := false                     ## the game is closing: they come to an end


func _init() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	if OS.has_feature("template") and system != "":
		place = OS.get_executable_path()
		if system.begins_with("macos"):
			place = place.get_base_dir().get_base_dir().get_base_dir()


static func version() -> String:
	return ProjectSettings.get_setting("application/config/version", "0.0.0")


static func newer(a: String, b: String) -> bool:
	var x := a.split(".")
	var y := b.split(".")
	for i in 3:
		var d := (x[i].to_int() if i < x.size() else 0) - (y[i].to_int() if i < y.size() else 0)
		if d != 0:
			return d > 0
	return false


## At every start: what an update has left behind goes, and once a day there is a look for a new version, unless somebody does not want it.
func greet() -> void:
	_aside(_tidy)
	await get_tree().create_timer(6.0).timeout        # the start has enough to do
	var p: Dictionary = Save.prefs
	var today := int(Time.get_unix_time_from_system())
	if p.updates and (absi(today - p.updates_at) >= DAY or newer(p.updates_found, version())):
		await ask()
		if now in [Now.NEWEST, Now.FOUND]:
			p.updates_at = today
			p.updates_found = found.get("version", "")
			Save.write_prefs()


## Is there a newer one?
func ask() -> void:
	if now in [Now.ASKING, Now.LOADING, Now.PROVING, Now.READY, Now.GOING]:
		return
	_stopped = false
	_turn(Now.ASKING)
	var r := await _fetch(home + "latest/download/latest.json", [], 1 << 18)
	if r.code != 200:
		return _fail("net")
	var said: Dictionary = {}
	await _aside(func() -> void: said.merge(read((r.body as PackedByteArray).get_string_from_utf8())))
	if said.is_empty():
		return _fail("bad")
	found = said if newer(said.version, version()) else {}
	_turn(Now.FOUND if found else Now.NEWEST)


## What latest.json says, for this kind of computer. Nothing if it is not signed by the author or not about this game.
func read(text: String) -> Dictionary:
	var j := JSON.new()
	if j.parse(text) != OK or not j.data is Dictionary or not j.data.get("manifest") is String or not j.data.get("signature") is String:
		return {}
	var manifest: String = j.data.manifest
	if not Minisign.good(manifest.to_utf8_buffer(), Marshalls.base64_to_raw(j.data.signature).get_string_from_utf8(), key):
		return {}
	if j.parse(manifest) != OK or not j.data is Dictionary or j.data.get("app") != APP:
		return {}
	var m: Dictionary = j.data
	var number := RegEx.create_from_string("^\\d{1,5}\\.\\d{1,5}\\.\\d{1,5}$")
	if not m.get("version") is String or number.search(m.version) == null or not m.get("packages") is Dictionary:
		return {}
	var out := {version = m.version, date = str(m.get("date", "")), notes = m.get("notes", {}) if m.get("notes") is Dictionary else {}, url = "", size = 0, sha256 = ""}
	var p: Variant = m.packages.get(system)
	if p is Dictionary and p.get("url") is String and p.url.begins_with(home + "download/") and p.get("size") is float and p.size > 0 \
			and p.get("sha256") is String and p.sha256.length() == 64:
		out.merge({url = p.url, size = int(p.size), sha256 = p.sha256}, true)
	return out


## Why this copy cannot replace itself, "" if it can.
func barrier() -> String:
	if place == "" or found.get("url", "") == "":
		return "self"
	if "/AppTranslocation/" in place:
		return "moved"                    # macOS runs a downloaded app that was never moved from a hidden place that cannot be written to
	var probe := place.get_base_dir().path_join(".wbw-%d" % OS.get_process_id())
	if DirAccess.make_dir_absolute(probe) != OK:
		return "place"
	DirAccess.remove_absolute(probe)
	return ""


## Fetches the new version, proves it and lays it ready.
func load_it() -> void:
	if found.is_empty() or now in [Now.ASKING, Now.LOADING, Now.PROVING, Now.READY, Now.GOING]:
		return
	var no := barrier()
	if no != "":
		return _fail(no)
	_stopped = false
	DirAccess.make_dir_recursive_absolute(DEN)
	var path := "%s/%s-%s.part" % [DEN, found.version, (found.sha256 as String).left(12)]
	have = FileAccess.get_size(path) if FileAccess.file_exists(path) else 0
	if have > found.size:
		DirAccess.remove_absolute(path)
		have = 0
	if _room(DEN) < found.size * 2 - have or _room(place.get_base_dir()) < found.size * 2:
		return _fail("disk")
	_turn(Now.LOADING)
	var no_luck := 0
	var piece := PIECE.x * 4
	while have < found.size:
		var from := have
		var to := mini(from + piece, found.size)
		var began := Time.get_ticks_msec()
		var r := await _fetch(found.url, ["Range: bytes=%d-%d" % [from, to - 1]], to - from + 1)
		if _stopped:
			have = from
			return _turn(Now.FOUND)
		if r.code == 206 and r.body.size() == to - from or r.code == 200 and from == 0 and r.body.size() == found.size:
			have = from + r.body.size()
			no_luck = 0
			if not _append(path, r.body, from):
				return _fail("disk")
			if Time.get_ticks_msec() - began < 4000:
				piece = mini(piece * 2, PIECE.y)
			changed.emit()
			continue
		have = from
		no_luck += 1
		piece = maxi(piece / 4, PIECE.x)
		if no_luck > 4:
			return _fail("net")
		await get_tree().create_timer(no_luck * 1.5).timeout
		if _stopped:
			return _turn(Now.FOUND)
	_turn(Now.PROVING)
	var told: Array[String] = [""]
	await _aside(func() -> void: told[0] = _prepare(path))
	if told[0] != "":
		return _fail(told[0])
	_turn(Now.READY)


func stop() -> void:
	_stopped = now == Now.LOADING


## The new version is taken when the game has closed, and opens by itself. False if the two cannot change places.
func take() -> bool:
	if now != Now.READY:
		return false
	_turn(Now.GOING)
	# both there and back at once: when this works, it will work again in a moment
	var moved := false
	for i in 20:
		moved = _trade(_new(), _new() + ".try") and _trade(_new() + ".try", _new()) and _trade(place, _old()) and _trade(_old(), place)
		if moved:
			break
		await get_tree().create_timer(0.15).timeout          # something is just being read from it
		_mend()
	if not moved:
		_fail("place")
		return false
	_swap = true
	return true


## The very last thing before the game is gone, see Main.leave(): from here on nothing can be read from its own package any more.
## suddenly: the engine will not come to its own end.
func leave(suddenly := false) -> void:
	if not _swap:
		return
	_swap = false
	for i in 20:
		if _trade(place, _old()) and _trade(_new(), place):
			break
		_mend()
		OS.delay_msec(100)
	if system.begins_with("macos"):
		OS.create_process("/bin/sh", ["-c", 'n=0; while kill -0 "$0" 2>/dev/null && [ $n -lt 100 ]; do sleep 0.1; n=$((n+1)); done; exec /usr/bin/open "$1"', str(OS.get_process_id()), place])
	elif suddenly:
		OS.create_process(place, [])
	else:
		OS.set_restart_on_exit(true)


## ---- files

static func _trade(from: String, to: String) -> bool:
	return (FileAccess.file_exists(from) or DirAccess.dir_exists_absolute(from)) and DirAccess.rename_absolute(from, to) == OK


## Whatever went wrong on the way: the game is where it was, and the new one where it was laid. What is open elsewhere, such as in a
## virus scanner, cannot be renamed for a moment, so this is asked for again.
func _mend() -> void:
	for p: Array in [[_old(), place], [_new() + ".try", _new()]]:
		for i in 20:
			if FileAccess.file_exists(p[1]) or DirAccess.dir_exists_absolute(p[1]) or not (FileAccess.file_exists(p[0]) or DirAccess.dir_exists_absolute(p[0])) or _trade(p[0], p[1]):
				break
			OS.delay_msec(20)


## Next to the game, so that changing places is only a change of names.
func _beside() -> String:
	return place.get_base_dir().path_join("." + place.get_file() + ".update")


func _new() -> String:
	return _beside().path_join("new").path_join(_inside) if system.begins_with("macos") else place + ".new"


func _old() -> String:
	return _beside().path_join("old.app") if system.begins_with("macos") else place + ".old"


var _inside := ""                      ## the name of the app in its package


## On a thread. Says what is wrong, "" if all is well.
func _prepare(path: String) -> String:
	var sum := _sum(path)
	if _gone:
		return "net"
	if sum != found.sha256:
		DirAccess.remove_absolute(path)
		return "bad"
	_forget_beside()
	if not system.begins_with("macos"):
		return "" if DirAccess.copy_absolute(path, _new()) == OK and FileAccess.get_size(_new()) == found.size else "disk"
	var to := _beside().path_join("new")
	if DirAccess.make_dir_recursive_absolute(to) != OK:
		return "place"
	if OS.execute("/usr/bin/ditto", ["-x", "-k", ProjectSettings.globalize_path(path), to]) != 0:
		return "disk"
	for d in DirAccess.get_directories_at(to):
		if d.ends_with(".app") and FileAccess.file_exists(to.path_join(d).path_join("Contents/Info.plist")):
			_inside = d
			return ""
	return "bad"


func _sum(path: String) -> String:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return ""
	var h := HashingContext.new()
	h.start(HashingContext.HASH_SHA256)
	while f.get_position() < f.get_length() and not _gone:
		h.update(f.get_buffer(1 << 20))
	return h.finish().hex_encode()


func _append(path: String, body: PackedByteArray, at: int) -> bool:
	var f := FileAccess.open(path, FileAccess.READ_WRITE if FileAccess.file_exists(path) else FileAccess.WRITE)
	if f == null:
		return false
	f.seek(at)
	var fine := f.store_buffer(body)
	f.close()
	return fine and FileAccess.get_size(path) == at + body.size()


func _room(dir: String) -> int:
	var d := DirAccess.open(dir)
	return d.get_space_left() if d and d.get_space_left() > 0 else 1 << 50      # unknown: try


## On a thread.
func _tidy() -> void:
	for f in DirAccess.get_files_at(DEN) if DirAccess.dir_exists_absolute(DEN) else PackedStringArray():
		if not newer(f.get_slice("-", 0), version()):
			DirAccess.remove_absolute(DEN.path_join(f))
	if place != "":
		for i in 20:                        # the last one may not be quite gone yet
			_forget_beside()
			if not FileAccess.file_exists(_old()):
				break
			for k in 10:
				if _gone:
					return
				OS.delay_msec(50)


## Never the last copy of the game: if the place is empty, the one laid aside goes back to it.
func _forget_beside() -> void:
	_mend()
	if not (FileAccess.file_exists(place) or DirAccess.dir_exists_absolute(place)):
		return
	if system.begins_with("macos"):
		_clear(_beside())
	else:
		for p: String in [_old(), _new(), _new() + ".try"]:
			if FileAccess.file_exists(p):
				DirAccess.remove_absolute(p)


func _clear(dir: String) -> void:
	var d := DirAccess.open(dir)
	if d == null:
		return
	d.include_hidden = true
	for f in d.get_files():
		d.remove(f)
	for s in d.get_directories():
		if d.is_link(s):
			d.remove(s)
		else:
			_clear(dir.path_join(s))
	DirAccess.remove_absolute(dir)


## ---- the net

## {code, body}; the code is 0 when nothing came.
func _fetch(url: String, headers: PackedStringArray, most: int) -> Dictionary:
	if _ways.is_empty():
		await _aside(func() -> void: _ways = _proxies())
	var out := {code = 0, body = PackedByteArray()}
	for way: Array in _ways.duplicate():
		var q := HTTPRequest.new()
		q.use_threads = false            # a thread waits for a silent server as long as the server likes, and everything here waits for the thread
		q.download_chunk_size = 1 << 20
		q.body_size_limit = most
		q.accept_gzip = false
		if trust:
			q.set_tls_options(trust)
		if way[0] != "":
			q.set_http_proxy(way[0], way[1])
			q.set_https_proxy(way[0], way[1])
		add_child(q)
		var got := []
		q.request_completed.connect(func(result: int, code: int, _h: PackedStringArray, body: PackedByteArray) -> void:
			got.append_array([code if result == HTTPRequest.RESULT_SUCCESS else 0, body]))
		var start := have
		var seen := 0
		var since := Time.get_ticks_msec()
		if q.request(url, headers) == OK:
			while got.is_empty():
				await get_tree().process_frame
				var n := q.get_downloaded_bytes()
				if n != seen:
					seen = n
					since = Time.get_ticks_msec()
					if now == Now.LOADING:
						have = start + n
				if _stopped or Time.get_ticks_msec() - since > PATIENCE:
					q.cancel_request()
					break
		q.queue_free()
		have = start
		if got and got[0] != 0:
			_ways = [way]                     # this way works, no need to try the others again
			return {code = got[0], body = got[1]}
		if _stopped:
			break
	_ways = []                                # the net may be another one by the next time
	return out


## The engine does not know the proxy of the system. On a thread, because it asks other programs.
static func _proxies() -> Array:
	var said: Array[String] = []
	for v: String in ["HTTPS_PROXY", "https_proxy", "ALL_PROXY", "all_proxy"]:
		said.append(OS.get_environment(v))
	var out := []
	match OS.get_name():
		"macOS":
			OS.execute("/usr/sbin/scutil", ["--proxy"], out)
			said.append(_mac_proxy("\n".join(out)))
		"Windows":
			OS.execute("reg", ["query", "HKCU\\Software\\Microsoft\\Windows\\CurrentVersion\\Internet Settings"], out)
			said.append(_windows_proxy("\n".join(out)))
	var ways := []
	for s in said:
		var w := _way(s)
		if w and not ways.has(w):
			ways.append(w)
	ways.append(["", 0])
	return ways


static func _mac_proxy(said: String) -> String:
	var v := {}
	for l in said.split("\n"):
		if " : " in l:
			v[l.get_slice(" : ", 0).strip_edges()] = l.get_slice(" : ", 1).strip_edges()
	return "%s:%s" % [v.HTTPSProxy, v.HTTPSPort] if v.get("HTTPSEnable") == "1" and v.has("HTTPSProxy") and v.has("HTTPSPort") else ""


static func _windows_proxy(said: String) -> String:
	var v := {}
	for l in said.split("\n"):
		var parts := l.strip_edges().replace("\t", "    ").split("    ", false)
		if parts.size() == 3:
			v[parts[0].strip_edges()] = parts[2].strip_edges()
	if v.get("ProxyEnable", "0x0") == "0x0":
		return ""
	var server: String = v.get("ProxyServer", "")
	for s in server.split(";"):                # one for all, or "http=a:1;https=b:2"
		if s.begins_with("https="):
			return s.trim_prefix("https=")
	return "" if "=" in server else server


## "http://host:port" as [host, port], nothing for what the engine cannot use.
static func _way(s: String) -> Array:
	var r := RegEx.create_from_string("^(?:http://)?([A-Za-z0-9._-]+):(\\d{1,5})/?$").search(s.strip_edges())
	return [r.get_string(1), r.get_string(2).to_int()] if r else []


## ---- small things

func _turn(to: Now) -> void:
	now = to
	if to != Now.FAILED:
		why = ""
	changed.emit()


func _fail(reason: String) -> void:
	why = reason
	_turn(Now.FAILED)


## Does this on a thread and waits for it, while the pictures go on.
func _aside(what: Callable) -> void:
	var t := WorkerThreadPool.add_task(what)
	_tasks.append(t)
	while not WorkerThreadPool.is_task_completed(t):
		await get_tree().process_frame
	_tasks.erase(t)
	WorkerThreadPool.wait_for_task_completion(t)


## Asked while the game closes: is anything still running on a thread? It hurries from now on.
func busy() -> bool:
	_gone = true
	return _tasks.any(func(t: int) -> bool: return not WorkerThreadPool.is_task_completed(t))


func _exit_tree() -> void:
	_gone = true
	for t in _tasks:
		WorkerThreadPool.wait_for_task_completion(t)     # no thread may outlive what it works on
