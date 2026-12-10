class_name SettingsPanel
extends Control
## Страница «Настройки» (главное меню и пауза): чувствительность мыши, громкость, яркость (Settings, сохраняются в
## user://settings.cfg сразу при изменении) и «Назад». Мышь: ползунки тянуть, «Назад» — ЛКМ / ПКМ, ПКМ мимо ползунков —
## назад. Клавиатура: W / S — строка, A / D — меньше / больше, Enter или ПКМ на «Назад» — назад.

signal back

const ROWS := [
	["Чувствительность мыши", "mouse"],
	["Громкость", "volume"],
	["Яркость", "gamma"],
]
const TOP := 62.0
const STEP := 34.0

var _sliders: Array[HSlider] = []
var _titles: Array[Label] = []
var _back: MenuList
## Выбранная строка: 0..2 — ползунки, 3 — «Назад».
var _row := 3


func _init() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	process_mode = Node.PROCESS_MODE_ALWAYS


func _ready() -> void:
	var head := Label.new()
	head.text = "Настройки"
	head.add_theme_font_size_override("font_size", UIFonts.HEAD)
	head.add_theme_color_override("font_color", UIFonts.BONE)
	head.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	head.position = Vector2(0.0, 30.0)
	head.size = Vector2(320.0, 20.0)
	head.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(head)
	for i in ROWS.size():
		var y := TOP + STEP * i
		var l := Label.new()
		l.text = ROWS[i][0]
		l.add_theme_font_size_override("font_size", UIFonts.TEXT)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.position = Vector2(40.0, y)
		l.size = Vector2(240.0, 12.0)
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(l)
		_titles.append(l)
		var sl := HSlider.new()
		match ROWS[i][1]:
			"mouse":
				sl.min_value = Settings.MOUSE_MIN
				sl.max_value = Settings.MOUSE_MAX
			"volume":
				sl.min_value = 0.0
				sl.max_value = 1.0
			"gamma":
				sl.min_value = Settings.GAMMA_MIN
				sl.max_value = Settings.GAMMA_MAX
		sl.step = 0.05
		sl.position = Vector2(80.0, y + 13.0)
		sl.size = Vector2(160.0, 16.0)
		sl.focus_mode = Control.FOCUS_NONE
		sl.value_changed.connect(_on_value.bind(i))
		add_child(sl)
		_sliders.append(sl)
	_back = MenuList.new()
	add_child(_back)
	_back.keyboard = false
	_back.eat_outside = false
	_back.setup(["Назад"], TOP + STEP * ROWS.size() + 6.0, 20.0)
	_back.activated.connect(func(_i: int) -> void: back.emit())
	_back.outside.connect(_on_outside)
	visibility_changed.connect(_refresh)
	_refresh()


## Значения — из Settings (могли поменяться на другой странице).
func _refresh() -> void:
	if not is_visible_in_tree() or _sliders.is_empty():
		return
	_sliders[0].set_value_no_signal(Settings.mouse)
	_sliders[1].set_value_no_signal(Settings.volume)
	_sliders[2].set_value_no_signal(Settings.gamma)
	_set_row(3)


func _on_value(v: float, i: int) -> void:
	match ROWS[i][1]:
		"mouse":
			Settings.mouse = v
		"volume":
			Settings.volume = v
		"gamma":
			Settings.gamma = v
	Settings.apply()
	Settings.save()


func _set_row(r: int) -> void:
	_row = posmod(r, ROWS.size() + 1)
	for i in _titles.size():
		_titles[i].add_theme_color_override("font_color", MenuList.COLOR_ON if i == _row else MenuList.COLOR)
	_back.items[0].add_theme_color_override("font_color", MenuList.COLOR_ON if _row == ROWS.size() else MenuList.COLOR)
	_back.set_flame_visible(_row == ROWS.size())


## Клик мимо «Назад»: ПКМ не по ползунку — назад (ЛКМ мимо — ничего; по ползунку его обрабатывает сам ползунок).
func _on_outside(button: int, p: Vector2) -> void:
	if button != MOUSE_BUTTON_RIGHT:
		return
	for sl in _sliders:
		if Rect2(sl.position - Vector2(4, 4), sl.size + Vector2(8, 8)).has_point(p):
			return
	# Клик дальше не идёт: иначе его тут же поймал бы список пунктов, который снова стал виден
	get_viewport().set_input_as_handled()
	back.emit()


func _input(event: InputEvent) -> void:
	if not is_visible_in_tree():
		return
	if event is InputEventMouseMotion and _back.item_at((event as InputEventMouseMotion).position) == 0 and _row != ROWS.size():
		_set_row(ROWS.size())
	if event is InputEventKey and (event as InputEventKey).pressed:
		var key := (event as InputEventKey).physical_keycode
		match key:
			KEY_W, KEY_UP:
				_set_row(_row - 1)
			KEY_S, KEY_DOWN:
				_set_row(_row + 1)
			KEY_A, KEY_LEFT, KEY_D, KEY_RIGHT:
				if _row < _sliders.size():
					var sl := _sliders[_row]
					sl.value += sl.step * 2.0 * (1.0 if key == KEY_D or key == KEY_RIGHT else -1.0)
			KEY_ENTER, KEY_KP_ENTER:
				if _row == ROWS.size():
					back.emit()
			_:
				return
		get_viewport().set_input_as_handled()
