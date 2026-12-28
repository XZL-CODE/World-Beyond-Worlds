class_name Prefs
extends RefCounted
## Puts the preferences into effect.

const FULL := 1800.0 * 1169.0          ## pixels the world is drawn with on "medium"


static func use(root: Window) -> void:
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
	quality(root)


## The world is drawn smaller than the screen when the screen has very many pixels; the interface never is.
static func quality(root: Window) -> void:
	var pixels := FULL * float({low = 0.55, medium = 1.0, high = 1.9}.get(Save.prefs.quality, 1.0))
	root.scaling_3d_scale = clampf(sqrt(pixels / maxf(1.0, root.size.x * root.size.y)), 0.4, 1.0)


static func fullscreen(root: Window) -> void:
	root.mode = Window.MODE_FULLSCREEN if Save.prefs.fullscreen else Window.MODE_WINDOWED
