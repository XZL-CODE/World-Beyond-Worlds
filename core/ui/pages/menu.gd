extends Page
## The pause: a sheet of paper at the left, the world standing still beside it.

const DOING: Array[String] = ["resume", "map", "picture", "guide", "help", "settings", "leave", "quit"]

var _sheet: Sheet
var _list: Choices
var _where: Words
var _round: Words
var _wakes: Words                    ## where one will be next time


func _init() -> void:
	super()
	name = "Menu"


func _ready() -> void:
	var veil := ColorRect.new()
	veil.color = Color(Ink.INK, 0.22)
	veil.set_anchors_preset(Control.PRESET_FULL_RECT)
	veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(veil)
	_sheet = Sheet.make(Vector4(0, 0, 1, 0), Ink.PAPER, 1.7)
	add_child(_sheet)
	_where = Words.make(Game.here(), 62, "brush").fit(400)
	_where.position = Vector2(110, 110)
	add_child(_where)
	var rule := Rule.make(330, 1.6)
	rule.position = Vector2(112, 204)
	add_child(rule)
	_round = Words.make("ui.menu.where", 23, "text", "faint").fit(420)
	_round.args = {n = Game.level, r = Game.cycle, t = _clock()}
	_round.position = Vector2(112, 222)
	add_child(_round)
	_list = Choices.new(16)
	_list.position = Vector2(82, 290)
	add_child(_list)
	for d in DOING:
		_list.add("ui.menu." + d, 33)
	_list.picked.connect(_on_pick)
	if Game.mote.get("lamp", Game.lamp) != "":
		_wakes = Words.make("ui.menu.wakes", 21, "text", "faint").fit(430)
		add_child(_wakes)
		_list.resized.connect(_lay)
	resized.connect(_lay)
	_lay()


func _clock() -> String:
	var m := int(Game.seconds / 60.0)
	return "%d:%02d" % [m / 60, m % 60]


func _lay() -> void:
	_sheet.cover(Rect2(Vector2(-10, -10), Vector2(570, size.y + 20)))
	# eight lines in large letters are as tall as the leaf
	var bare := 0.0
	for c in _list.lines:
		bare += c.get_combined_minimum_size().y
	var room := size.y - _list.position.y - (_wakes.get_combined_minimum_size().y + 14.0 if _wakes else 0.0) - 36.0
	_list.add_theme_constant_override("separation", clampi(floori((room - bare) / (_list.lines.size() - 1)), -14, 16))
	if _wakes:
		_wakes.position = Vector2(112, _list.position.y + _list.size.y + 14)


func _on_pick(i: int) -> void:
	match DOING[i]:
		"resume": back()
		"leave", "quit": asked.emit(DOING[i], "")
		_: asked.emit("open", DOING[i])


func move(by: Vector2i) -> void:
	if by.y != 0:
		_list.move(by.y)


func accept() -> void:
	_list.accept()
