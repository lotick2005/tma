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
var _row := 4
var _controls: Label


func _init() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	process_mode = Node.PROCESS_MODE_ALWAYS


func _ready() -> void:
	var shade := ColorRect.new()
	shade.name = "Shade"
	shade.color = Color(0.012, 0.008, 0.012, 0.71)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(shade)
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
	_back.setup(["Управление", "Назад"], 166.0, 26.0)
	_back.activated.connect(_action)
	_controls = Label.new()
	_controls.text = """УПРАВЛЕНИЕ

W A S D     идти      мышь   смотреть
Shift       бежать    C      присесть
Q / E       выглянуть (держать)
ПКМ         взять, открыть, читать,
            дальше, закрыть
ЛКМ         бросить
F           светильник
Пробел      закрыть глаза (держать)
E           пропуск сцены (держать)
Tab         журнал    Esc    пауза

        Назад — клик или Enter"""
	_controls.position = Vector2(10, 22)
	_controls.add_theme_constant_override("line_spacing", 5)
	_controls.add_theme_constant_override("outline_size", 2)
	_controls.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_controls.hide()
	add_child(_controls)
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
	_action(-1)


func _action(i: int) -> void:
	if i == 1:
		back.emit()
		return
	for node in get_children():
		node.visible = node.name == "Shade" or (node == _controls) == (i == 0)
	_set_row(4 if i < 0 else 3)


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
	_row = posmod(r, ROWS.size() + 2)
	for i in _titles.size():
		_titles[i].add_theme_color_override("font_color", MenuList.COLOR_ON if i == _row else MenuList.COLOR)
	_back.select(maxi(0, _row - ROWS.size()))
	_back.set_flame_visible(_row >= ROWS.size())
	if _row < ROWS.size():
		_back.items[0].add_theme_color_override("font_color", MenuList.COLOR)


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
	if _controls.visible:
		if event.is_pressed() and (event is InputEventMouseButton or (event is InputEventKey and event.physical_keycode in [KEY_ENTER, KEY_KP_ENTER])):
			get_viewport().set_input_as_handled()
			_action(-2)
		return
	if event is InputEventMouseMotion:
		var hit := _back.item_at(event.position)
		if hit >= 0:
			_set_row(ROWS.size() + hit)
	if event is InputEventKey and (event as InputEventKey).pressed:
		var key := (event as InputEventKey).physical_keycode
		match key:
			KEY_W, KEY_UP:
				_set_row(_row - 1)
				AudioManager.play_2d("menu_move", {"always": true})
			KEY_S, KEY_DOWN:
				_set_row(_row + 1)
				AudioManager.play_2d("menu_move", {"always": true})
			KEY_A, KEY_LEFT, KEY_D, KEY_RIGHT:
				if _row < _sliders.size():
					var sl := _sliders[_row]
					sl.value += sl.step * 2.0 * (1.0 if key == KEY_D or key == KEY_RIGHT else -1.0)
			KEY_ENTER, KEY_KP_ENTER:
				if _row >= ROWS.size():
					AudioManager.play_2d("menu_select", {"always": true})
					_action(_row - ROWS.size())
			_:
				return
		get_viewport().set_input_as_handled()
