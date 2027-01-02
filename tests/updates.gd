extends Node
## A newer version is found, fetched over a bad line, proved and put in the place of the old one; and nothing that is not signed is believed.
##   godot --headless --path . res://tests/updates.tscn ; echo $?
## The releases in tests/updates.json are signed with a key made for this test alone. A small server in here plays GitHub.

const PORT := 47811

var _wrong := 0
var _said: Dictionary
var _tcp := TCPServer.new()
var _open: Array = []                  # [stream, what has been asked so far]
var _latest := ""                      # which of the releases the server shows, "" for none
var _pack := PackedByteArray()
var _breaks := 0                       # so many answers end in the middle
var _asked: Array[int] = []            # where the pieces began that were asked for
var _slow := false
var _mute := false
var _silent: Array[StreamPeerTCP] = []


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for v: String in ["HTTPS_PROXY", "https_proxy", "ALL_PROXY", "all_proxy"]:
		OS.unset_environment(v)
	_said = JSON.parse_string(FileAccess.get_file_as_string("res://tests/updates.json"))
	var block := PackedByteArray()
	block.resize(65536)
	for i in 65536:
		block[i] = i * i * 7 + (i >> 3) & 255
	for n in 160:
		block[0] = n
		_pack.append_array(block)
	_run.call_deferred()


func _run() -> void:
	_numbers()
	_known()
	Updates.key = _said.key
	Updates.home = "http://127.0.0.1:%d/" % PORT
	Updates.system = "windows-x86_64"                # one file, so that it can be tried on every system
	_belief()
	_proxies()
	for i in 30:
		if _tcp.listen(PORT, "127.0.0.1") == OK:
			break
		await get_tree().create_timer(0.5, true, false, true).timeout      # another run of this test may just be ending
	_is("the server", _tcp.is_listening(), true)
	await _way()
	await _pages()
	print("updates: %s" % ("all in order" if _wrong == 0 else "%d WRONG" % _wrong))
	Main.leave(get_tree(), 1 if _wrong else 0)


func _is(what: String, got: Variant, wanted: Variant) -> void:
	if got != wanted:
		_wrong += 1
		print("WRONG  %s: %s, not %s" % [what, got, wanted])


func _numbers() -> void:
	for t: Array in [["1.4.1", "1.4.0", true], ["1.4.0", "1.4.0", false], ["1.10.0", "1.9.9", true], ["2.0.0", "1.99.99", true], ["1.3.9", "1.4.0", false], ["", "1.4.0", false]]:
		_is("%s newer than %s" % [t[0], t[1]], Updates.newer(t[0], t[1]), t[2])
	var presets := FileAccess.get_file_as_string("res://export_presets.cfg")
	var v := Updates.version()
	for line: String in ['short_version="%s"' % v, 'application/version="%s"' % v, 'file_version="%s.0"' % v, 'product_version="%s.0"' % v]:
		_is("the same version in export_presets.cfg: " + line, presets.contains(line), true)


## Sums and signatures that other programs have made: RFC 8032, and the one of the key in the game.
func _known() -> void:
	_is("SHA-512", Minisign.sha512("abc".to_utf8_buffer()).hex_encode().left(32), "ddaf35a193617abacc417349ae204131")
	_is("BLAKE2b", Minisign.blake2b("abc".to_utf8_buffer()).hex_encode().left(32), "ba80a53f981c4d0d6a2797b69f12f6e9")
	var pub := "fc51cd8e6218a1a38da47ed00230f0580816ed13ba3303ac5deb911548908025".hex_decode()
	var sig := "6291d657deec24024827e69c3abe01a30ce548a284743a445e3680d7db5ac3ac18ff9b538d16f290ae67f760984dc6594a7c15e9716ed28dc027beceea1ec40a".hex_decode()
	_is("Ed25519", Minisign.ed25519("af82".hex_decode(), sig, pub), true)
	_is("Ed25519, another text", Minisign.ed25519("af83".hex_decode(), sig, pub), false)
	sig[40] ^= 1
	_is("Ed25519, another signature", Minisign.ed25519("af82".hex_decode(), sig, pub), false)


func _belief() -> void:
	_is("a good one", Updates.read(_said.good).get("version"), "99.0.0")
	_is("its package", Updates.read(_said.good).get("size"), _pack.size())
	_is("one without a package for this computer", Updates.read(_said.no_package).get("url"), "")
	_is("a package from elsewhere", Updates.read(_said.elsewhere).get("url"), "")
	var good: Dictionary = JSON.parse_string(_said.good)
	var older: Dictionary = JSON.parse_string(_said.older)
	for t: Array in [["of another program", _said.other_app], ["an odd version", _said.odd_version], ["nothing", ""], ["a web page", "<html></html>"], ["a list", "[1]"],
			["no signature", JSON.stringify({manifest = good.manifest})], ["the signature of another", JSON.stringify({manifest = good.manifest, signature = older.signature})],
			["a changed letter", JSON.stringify({manifest = (good.manifest as String).replace("99.0.0", "99.0.1"), signature = good.signature})],
			["a broken signature", JSON.stringify({manifest = good.manifest, signature = (good.signature as String).left(80)})]]:
		_is(t[0], Updates.read(t[1]), {})
	var k := Updates.key
	Updates.key = Updates.KEY
	_is("another key", Updates.read(_said.good), {})
	Updates.key = k


func _proxies() -> void:
	_is("the proxy of a Mac", Updates._mac_proxy("<dictionary> {\n  HTTPEnable : 1\n  HTTPSEnable : 1\n  HTTPSPort : 7890\n  HTTPSProxy : 127.0.0.1\n}"), "127.0.0.1:7890")
	_is("none on a Mac", Updates._mac_proxy("<dictionary> {\n  HTTPSEnable : 0\n  HTTPSPort : 7890\n  HTTPSProxy : 127.0.0.1\n}"), "")
	var w := "\r\nHKEY_CURRENT_USER\\Software\r\n    ProxyEnable    REG_DWORD    0x%d\r\n    ProxyServer    REG_SZ    %s\r\n"
	_is("the proxy of Windows", Updates._windows_proxy(w % [1, "127.0.0.1:7890"]), "127.0.0.1:7890")
	_is("one of several", Updates._windows_proxy(w % [1, "http=a:1;https=b:2"]), "b:2")
	_is("none on Windows", Updates._windows_proxy(w % [0, "127.0.0.1:7890"]), "")
	_is("read", [Updates._way("http://127.0.0.1:7890/"), Updates._way("socks5://a:1"), Updates._way("")], [["127.0.0.1", 7890], [], []])


func _way() -> void:
	var den := OS.get_user_data_dir().path_join("game %d" % OS.get_process_id())
	DirAccess.make_dir_absolute(den)
	var game := den.path_join("World Beyond Worlds.exe")
	_write(game, "the old one")
	await Updates.ask()
	_is("no release yet", [Updates.now, Updates.why], [Updates.Now.FAILED, "net"])
	_latest = "older"
	await Updates.ask()
	_is("only an older one", [Updates.now, Updates.found], [Updates.Now.NEWEST, {}])
	_latest = "good"
	await Updates.ask()
	_is("a newer one", [Updates.now, Updates.found.get("version")], [Updates.Now.FOUND, "99.0.0"])

	await Updates.load_it()
	_is("run from the source", [Updates.now, Updates.why], [Updates.Now.FAILED, "self"])
	Updates.place = "/private/var/folders/x/AppTranslocation/y/d/Game.app"
	await Updates.load_it()
	_is("never moved", Updates.why, "moved")
	Updates.place = den.path_join("no such folder/game.exe")
	await Updates.load_it()
	_is("a folder that cannot be changed", Updates.why, "place")
	Updates.place = game

	# somebody stops it, and goes on later; then the line breaks three times
	_slow = true
	Updates.load_it()
	while Updates.now == Updates.Now.LOADING and Updates.have < 5 << 20:
		await get_tree().process_frame
	Updates.stop()
	while Updates.now == Updates.Now.LOADING:
		await get_tree().process_frame
	_is("stopped", [Updates.now, Updates.have], [Updates.Now.FOUND, 4 << 20])
	_slow = false
	_asked.clear()
	_breaks = 3
	await Updates.load_it()
	_is("goes on where it stopped", _asked.slice(0, 4), [4 << 20, 4 << 20, 4 << 20, 4 << 20])
	_is("all is here", [Updates.now, Updates.why, FileAccess.get_file_as_string(game)], [Updates.Now.READY, "", "the old one"])
	_is("they can change places", await Updates.take(), true)
	_is("and have not yet", FileAccess.get_file_as_string(game), "the old one")
	Updates.leave()
	OS.set_restart_on_exit(false)
	_is("now they have", FileAccess.get_sha256(game), Updates.found.sha256)
	Updates._tidy()
	_is("nothing is left behind", DirAccess.get_files_at(den), PackedStringArray(["World Beyond Worlds.exe"]))

	# an unlucky change of places has left the game under the name it was laid aside with: it must not be lost with the next try
	_write(game + ".old", "the only one")
	DirAccess.remove_absolute(game)
	Updates._forget_beside()
	_is("the only copy comes back", [FileAccess.get_file_as_string(game), FileAccess.file_exists(game + ".old")], ["the only one", false])
	Updates.now = Updates.Now.READY
	_is("nothing new lies there", [await Updates.take(), Updates.why, FileAccess.get_file_as_string(game)], [false, "place", "the only one"])

	# a server that takes the call and never says a word: one can stop at once, and ask again
	_mute = true
	for f in DirAccess.get_files_at(Updates.DEN):
		DirAccess.remove_absolute(Updates.DEN.path_join(f))
	Updates.now = Updates.Now.FOUND
	Updates.load_it()
	await get_tree().create_timer(1.0, true, false, true).timeout
	var began := Time.get_ticks_msec()
	Updates.stop()
	while Updates.now == Updates.Now.LOADING:
		await get_tree().process_frame
	_is("stopped at once", [Updates.now, Time.get_ticks_msec() - began < 1000], [Updates.Now.FOUND, true])
	_mute = false
	await Updates.ask()
	_is("and asked again", Updates.now, Updates.Now.FOUND)

	# a package that is not the one that was signed
	_write(game, "the old one")
	_latest = "wrong_sum"
	Updates.now = Updates.Now.QUIET
	await Updates.ask()
	await Updates.load_it()
	_is("another package", [Updates.now, Updates.why, FileAccess.get_file_as_string(game)], [Updates.Now.FAILED, "bad", "the old one"])
	_is("is thrown away", Array(DirAccess.get_files_at(Updates.DEN)).filter(func(f: String) -> bool: return "000000" in f), [])
	_is("and cannot be taken", await Updates.take(), false)
	for d: String in [Updates.DEN, den]:
		for f in DirAccess.get_files_at(d):
			DirAccess.remove_absolute(d.path_join(f))
		DirAccess.remove_absolute(d)


func _write(path: String, text: String) -> void:
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string(text)
	f.close()


## Every state of the page in both languages and all sizes of letters: nothing lies on anything else, and the keys reach every line.
func _pages() -> void:
	_latest = ""
	var long := {zh = "- 这一版换了水面的画法，远处的湖也有了倒影，近处的浪花不再一格一格地跳。\n".repeat(7), en = "- Water is drawn in a new way: far lakes have reflections, and the foam close by no longer jumps.\n".repeat(7)}
	Updates.place = "/x"
	for lang: String in ["zh", "en"]:
		for points: float in [0.9, 1.3]:
			Save.prefs.lang = lang
			Save.prefs.text_size = points
			Prefs.use(get_tree().root)
			Ui.open("update")
			while Updates.now == Updates.Now.ASKING:
				await get_tree().process_frame
			for s: Updates.Now in Updates.Now.values():
				for reason: String in ["net", "bad", "disk", "place", "moved", "self"] if s == Updates.Now.FAILED else ["net"]:
					Updates.why = reason
					Updates.found = {version = "99.0.0", date = "2027-01-05", notes = long, url = "x", size = 263000000, sha256 = "0"} if s not in [Updates.Now.QUIET, Updates.Now.ASKING, Updates.Now.NEWEST] else {}
					Updates.now = s
					Updates.changed.emit()
					for i in 3:
						await get_tree().process_frame
					var p := Ui.page
					var at := "%s %.1f %s %s" % [lang, points, Updates.Now.keys()[s], reason]
					var low: float = p._small.position.y + p.high(p._small)
					if p._notes.visible:
						_is(at + ", notes below the small line", p._notes.position.y >= low, true)
						low = p._notes.position.y + p.high(p._notes)
						_is(at + ", letters one can read (%d)" % p._notes.points, p._notes.points * points >= 18.0, true)
						_is(at + ", the label thinks so too (%d, %d; %d lines, %d points)" % [p._notes.size.y, p.high(p._notes), p._notes.get_line_count(), p._notes.points], absf(p._notes.size.y - p.high(p._notes)) < 12.0, true)
					_is(at + ", choices below the rest (%d, %d)" % [low, p._list.position.y], p._list.position.y >= low, true)
					for w: Words in [p._big, p._small, p._notes]:
						_is(at + ", a text for everything: " + w.text.left(30), w.text.contains("ui.") or w.text.contains("{"), false)
			Updates.now = Updates.Now.NEWEST
			Updates.found = {}
			Ui.close()
			await get_tree().process_frame
	# the line on the title page comes by itself and leads here
	Ui.open("title")
	await get_tree().process_frame
	var t := Ui.page
	_is("no such line", t._doing.has("update"), false)
	Updates.found = {version = "99.0.0", notes = {}}
	Updates.changed.emit()
	_is("there it is", t._doing.has("update"), true)
	t._on_pick(t._doing.find("update"))
	_is("and leads to the page", Ui._stack, ["title", "update"] as Array[String])


## ---- the server

func _process(_delta: float) -> void:
	while _tcp.is_connection_available():
		_open.append([_tcp.take_connection(), ""])
	for c: Array in _open.duplicate():
		var s: StreamPeerTCP = c[0]
		s.poll()
		var n := s.get_available_bytes()
		if n > 0:
			c[1] += s.get_utf8_string(n)
		if c[1].contains("\r\n\r\n"):
			_open.erase(c)
			_answer(s, c[1])
		elif s.get_status() != StreamPeerTCP.STATUS_CONNECTED:
			_open.erase(c)


func _answer(s: StreamPeerTCP, asked: String) -> void:
	var path := asked.get_slice(" ", 1)
	if _mute:
		_silent.append(s)
		return
	if path == "/latest/download/latest.json" and _latest != "":
		_send(s, "200 OK", (_said[_latest] as String).to_utf8_buffer())
	elif path == "/download/v99.0.0/pack":
		_send(s, "302 Found", PackedByteArray(), "Location: http://127.0.0.1:%d/store/pack?once=1\r\n" % PORT)     # as GitHub does
	elif path.begins_with("/store/pack"):
		var r := RegEx.create_from_string("(?i)range: bytes=(\\d+)-(\\d+)").search(asked)
		var from := r.get_string(1).to_int()
		_asked.append(from)
		_send(s, "206 Partial Content", _pack.slice(from, r.get_string(2).to_int() + 1))
	else:
		_send(s, "404 Not Found", "no".to_utf8_buffer())


func _send(s: StreamPeerTCP, what: String, body: PackedByteArray, more := "") -> void:
	s.put_data(("HTTP/1.1 %s\r\nContent-Length: %d\r\n%sConnection: close\r\n\r\n" % [what, body.size(), more]).to_utf8_buffer())
	var end := body.size()
	if _breaks > 0 and end > 1000:
		_breaks -= 1
		end /= 3
	var at := 0
	while at < end:
		s.poll()
		if s.get_status() != StreamPeerTCP.STATUS_CONNECTED:
			return
		var sent := s.put_partial_data(body.slice(at, mini(at + (1 << 16), end)))
		if sent[0] != OK:
			return
		at += sent[1]
		if sent[1] == 0 or _slow:
			await get_tree().process_frame
	for i in 20:                          # what is under way must still arrive
		await get_tree().process_frame
	s.disconnect_from_host()
