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
	Engine.max_fps = p.fps
	if Main.it and Main.it.quality:
		Main.it.quality.prefer()


static func fullscreen(root: Window) -> void:
	root.mode = Window.MODE_FULLSCREEN if Save.prefs.fullscreen else Window.MODE_WINDOWED
