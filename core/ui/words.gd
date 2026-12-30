class_name Words
extends Label
## A line of text by its key. Follows the language and the text size by itself.
## Tones: "ink" on paper, "faint" on paper, "seal", and "paper" straight on the picture, with a soft ink shadow.

const SHADE: Array[float] = [0.74, 0.50, 0.30, 0.16]     ## colours are blended as light, so ink over a bright sky has to be this strong

var inked := 0.0: set = _set_inked   ## tone "paper" turns to ink when there is blank paper behind it
var key := "": set = _set_key
var args: Dictionary = {}: set = _set_args
var points := 26.0: set = _set_points
var face := "text"
var most := 0.0                      ## see fit()
var room := 0.0                      ## how wide it may be at most when it wraps, 0 when it does not, see even()
var tone := "ink": set = _set_tone


static func make(text_key: String, size_in_points := 26.0, lettering := "text", colour := "ink", wide := 0.0) -> Words:
	var w := Words.new()
	w.face = lettering
	w.points = size_in_points
	w.tone = colour
	w.room = wide
	w.key = text_key
	if wide > 0.0:
		w.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		w.custom_minimum_size.x = wide
		w.size.x = wide
	return w


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	label_settings = LabelSettings.new()
	add_to_group("inked")


func _ready() -> void:
	refresh()


## Words that are not in the text tables: numbers and the like.
func say(plain: String) -> Words:
	key = ""
	text = plain
	return self


## What the letters themselves fill, within the box.
func filled() -> Rect2:
	var s := label_settings
	var wide := s.font.get_multiline_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1.0 if autowrap_mode == TextServer.AUTOWRAP_OFF else size.x, s.font_size).x
	var room := size.x - wide
	return Rect2(room if horizontal_alignment == HORIZONTAL_ALIGNMENT_RIGHT else room * 0.5 if horizontal_alignment == HORIZONTAL_ALIGNMENT_CENTER else 0.0, 0.0, wide, get_combined_minimum_size().y)


## Never wider than this on one line: the letters grow smaller instead.
func fit(wide: float) -> Words:
	most = wide
	refresh()
	return self


## Never taller than this: the letters grow smaller instead. For places where something stands close below.
func low(tall: float) -> Words:
	while get_combined_minimum_size().y > tall and points > 12.0:
		points -= 1.0
	return self


## How wide a text is on one line.
static func width(text_key: String, size_in_points: float, lettering := "text") -> float:
	return Ink.face(lettering).get_string_size(Text.t(text_key), HORIZONTAL_ALIGNMENT_LEFT, -1, Ink.size(size_in_points)).x


func refresh() -> void:
	var s := label_settings
	s.font = Ink.face("strong" if face == "text" and tone == "paper" else face)
	s.font_size = Ink.size(points)
	s.line_spacing = points * (0.22 if Text.lang == "zh" else 0.02)
	if tone == "paper":
		_shade()
	if key != "":
		text = Text.t(key, args)
	if most > 0.0:
		var w := s.font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, s.font_size).x
		if w > most:
			s.font_size = int(s.font_size * most / w)
	if room > 0.0:
		even()


## Breaks a longer text where a reader would: at the end of a sentence or of a phrase if there is one near, inside a word only when there
## is no other way, and never so that one or two letters are left over for the last line.
func even() -> void:
	var s := label_settings
	var whole := Text.t(key, args) if key != "" else text
	var p := TextParagraph.new()
	p.break_flags = TextServer.BREAK_MANDATORY | TextServer.BREAK_WORD_BOUND | TextServer.BREAK_ADAPTIVE
	p.width = room
	p.add_string(whole, s.font, s.font_size)
	var lines := p.get_line_count()
	var out := whole
	if lines > 1 and lines < 7:
		var words := TextServerManager.get_primary_interface().string_get_word_breaks(whole, Text.lang) if Text.lang == "zh" else PackedInt32Array()
		var best := -INF
		var w := room
		while w > 0.6 * room:
			p.width = w
			if p.get_line_count() > lines:
				break
			var score := -2.5 * (room - w) / room - (3.0 if p.get_line_width(lines - 1) < 0.3 * room else 0.0)
			var cut: PackedStringArray = []
			for i in lines:
				var r := p.get_line_range(i)
				cut.append(whole.substr(r.x, r.y - r.x).strip_edges())
				if i < lines - 1:
					var end := _pause(cut[i].right(1))
					score += end if end > 0.0 else -0.8 if words.size() and not words.has(r.y) else 0.0
			if score > best:
				best = score
				out = "\n".join(cut)
			w -= s.font_size * 0.5
		if lines == 2:                # a sentence may also end well before the middle
			for i in range(1, whole.length() - 1):
				if _pause(whole[i]) > 0.0 and (whole[i + 1] == " " if Text.lang == "en" else not whole[i + 1] in "。！？；，、：—…”’」』）"):
					var parts: Array[String] = [whole.left(i + 1), whole.substr(i + 1).strip_edges()]
					var a := s.font.get_string_size(parts[0], HORIZONTAL_ALIGNMENT_LEFT, -1, s.font_size).x
					var b := s.font.get_string_size(parts[1], HORIZONTAL_ALIGNMENT_LEFT, -1, s.font_size).x
					var score := _pause(whole[i]) - 2.5 * (room - maxf(a, b)) / room - (3.0 if minf(a, b) < 0.3 * room else 0.0)
					if maxf(a, b) <= room and score > best:
						best = score
						out = "\n".join(parts)
	if text != out:
		text = out


## How well a line may end with this.
static func _pause(letter: String) -> float:
	return 1.5 if letter in "。！？；.!?;" else 1.0 if letter in "，、：,:—…" else 0.0


## How wide its longest line is.
func widest() -> float:
	var w := 0.0
	for l in text.split("\n"):
		w = maxf(w, label_settings.font.get_string_size(l, HORIZONTAL_ALIGNMENT_LEFT, -1, label_settings.font_size).x)
	return w


func _set_key(k: String) -> void:
	key = k
	if is_inside_tree() or k != "":
		refresh()


func _set_args(a: Dictionary) -> void:
	args = a
	refresh()


func _set_points(p: float) -> void:
	points = p
	refresh()


func _set_inked(k: float) -> void:
	if k != inked and tone == "paper":
		inked = k
		_shade()


func _shade() -> void:
	var s := label_settings
	s.font_color = Ink.light.lerp(Ink.INK, inked)
	for i in s.stacked_shadow_count:
		s.set_stacked_shadow_color(i, Color(Ink.dark, SHADE[i] * (1.0 - inked)))


func _set_tone(t: String) -> void:
	tone = t
	var s := label_settings
	while s.stacked_shadow_count > 0:
		s.remove_stacked_shadow(0)
	match t:
		"paper":
			var far := clampf(points * 0.4, 9.0, 28.0)
			for i in 4:
				s.add_stacked_shadow(i)
				s.set_stacked_shadow_offset(i, Vector2(0, 1))
				s.set_stacked_shadow_outline_size(i, int(far * [0.25, 0.7, 1.3, 2.1][i]))
		"seal": s.font_color = Ink.SEAL
		"faint": s.font_color = Color(Ink.INK, 0.76)
		_: s.font_color = Ink.INK
	refresh()
