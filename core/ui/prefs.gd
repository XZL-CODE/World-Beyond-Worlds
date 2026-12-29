class_name Prefs
extends RefCounted
## Puts the preferences into effect.

static func use(_root: Window) -> void:
	var p: Dictionary = Save.prefs
	if p.lang != "":
		Text.set_lang(p.lang)
	Ink.speak(Text.lang == "zh")
	Ink.text_size = p.text_size
	Ink.calm = p.calm
	Sound.volume(p.music, p.effects)
	Keys.sensitivity = p.sensitivity
	Keys.invert = p.invert
	if Main.it and Main.it.quality:
		Main.it.quality.prefer()
	else:
		Engine.max_fps = p.fps if p.fps > 0 else Quality.FASTEST


## The whole screen, or a window in the middle of it that leaves some of the desk to be seen.
static func fullscreen(root: Window) -> void:
	if Save.prefs.fullscreen:
		root.mode = Window.MODE_FULLSCREEN
		return
	root.mode = Window.MODE_WINDOWED
	var room := DisplayServer.screen_get_usable_rect(root.current_screen)
	var high := minf(room.size.y * 0.86, room.size.x * 0.86 / 1.6)
	root.size = Vector2i(roundi(high * 1.6), roundi(high))
	root.position = room.position + (room.size - root.size) / 2
