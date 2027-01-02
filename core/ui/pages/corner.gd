extends "res://core/ui/pages/settings.gd"
## The small map: in which corner of the picture it lies, how large, and whether it turns. Below, where that will be.

const SCREEN := Rect2(470, 430, 660, 412)
const CORNERS: Array[String] = ["br", "bl", "tr", "tl"]


func _init() -> void:
	super()
	name = "Corner"
	ROWS = [["small_map", ["br", "bl", "tr", "tl", "off"]], ["small_map_size", ["s", "m", "l"]], ["small_map_north", [false, true]]]


func _heading() -> String:
	return "ui.set.small_map"


func _ready() -> void:
	super()
	_marks.draw.connect(_draw_screen)


## The ring in the small picture, for a corner.
func _ring(corner: String) -> Rect2:
	var k := SCREEN.size.x / maxf(size.x, 1.0)
	var r: float = SmallMap.WIDE[Save.prefs.small_map_size] * k
	var edge := 40.0 * k
	var c := Vector2(SCREEN.position.x + edge + r if corner.ends_with("l") else SCREEN.end.x - edge - r,
			SCREEN.position.y + 146.0 * k + r if corner.begins_with("t") else SCREEN.end.y - edge - r)
	return Rect2(c - Vector2.ONE * r, Vector2.ONE * r * 2.0)


func _draw_screen() -> void:
	var s := SCREEN
	Ink.stroke(_marks, PackedVector2Array([s.position, Vector2(s.end.x, s.position.y), s.end, Vector2(s.position.x, s.end.y), s.position]), 2.0, Ink.INK)
	Ink.stroke(_marks, PackedVector2Array([s.position + Vector2(0, 300), s.position + Vector2(130, 210), s.position + Vector2(230, 262), s.position + Vector2(390, 160), s.position + Vector2(540, 270), s.position + Vector2(660, 236)]), 1.6, Color(Ink.INK, 0.4))
	for c in CORNERS:
		var q := _ring(c)
		if c == Save.prefs.small_map:
			Ink.disc(_marks, q.get_center(), q.size.x * 0.5, Color(Ink.SEAL, 0.16))
			Ink.ring(_marks, q.get_center(), q.size * 0.5, 2.4, Ink.SEAL)
			var tip := q.get_center() + Vector2(0, -9)
			Ink.fill(_marks, PackedVector2Array([tip, tip + Vector2(6, 16), tip + Vector2(0, 12), tip + Vector2(-6, 16)]), Ink.SEAL)
		else:
			Ink.ring(_marks, q.get_center(), q.size * 0.5, 1.0, Color(Ink.INK, 0.25))


func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
		for c in CORNERS:
			if _ring(c).has_point(e.position - leaf.position):
				_set_to("small_map", c)
				return
	super(e)
