class_name Words
extends Label
## A line of text by its key. Follows the language and the text size by itself.
## Tones: "ink" on paper, "faint" on paper, "seal", and "paper" straight on the picture, with a soft ink shadow.

var key := "": set = _set_key
var args: Dictionary = {}: set = _set_args
var points := 26.0: set = _set_points
var face := "text"
var tone := "ink": set = _set_tone


static func make(text_key: String, size_in_points := 26.0, lettering := "text", colour := "ink", wide := 0.0) -> Words:
	var w := Words.new()
	w.face = lettering
	w.points = size_in_points
	w.tone = colour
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


func refresh() -> void:
	var s := label_settings
	s.font = Ink.face("strong" if face == "text" and tone == "paper" else face)
	s.font_size = Ink.size(points)
	s.line_spacing = points * (0.22 if Text.lang == "zh" else 0.02)
	if key != "":
		text = Text.t(key, args)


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


func _set_tone(t: String) -> void:
	tone = t
	var s := label_settings
	while s.stacked_shadow_count > 0:
		s.remove_stacked_shadow(0)
	match t:
		"paper":
			s.font_color = Ink.PAPER
			var far := clampf(points * 0.4, 9.0, 28.0)
			for i in 4:
				s.add_stacked_shadow(i)
				s.set_stacked_shadow_offset(i, Vector2(0, 1))
				s.set_stacked_shadow_color(i, Color(Ink.INK, [0.42, 0.24, 0.16, 0.1][i]))
				s.set_stacked_shadow_outline_size(i, int(far * [0.25, 0.7, 1.3, 2.1][i]))
		"seal": s.font_color = Ink.SEAL
		"faint": s.font_color = Color(Ink.INK, 0.62)
		_: s.font_color = Ink.INK
	refresh()
