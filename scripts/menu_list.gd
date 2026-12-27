class_name MenuList
extends Control
## Пункты меню (главное меню, пауза, подтверждение): строки Public Pixel по центру экрана, выбранная — тёплым цветом
## огня, слева мерцает огонёк (MenuFlame). Мышь: наведение выбирает, ЛКМ / ПКМ по пункту — выбрать.
## Клавиатура: W / S (и стрелки) — выше / ниже, Enter или ПКМ — выбрать. Esc и F-клавиши не используются (браузер).
## Клик мимо пунктов — сигнал outside (пауза: вернуться в игру, настройки: назад).

signal activated(index: int)
signal outside(button: int, pos: Vector2)

const COLOR := Color(0.62, 0.58, 0.52)
const COLOR_ON := Color(1.0, 0.72, 0.38)

var left := -1.0
var selected := 0
var items: Array[Label] = []
## Клавиатура (W / S / Enter) — у этого списка (на странице настроек ею ведает сама страница).
var keyboard := true
## false — мышь только взгляд: выбор W / S, выбрать — ПКМ где угодно (вопросы сотнику, camp_opening.gd).
var mouse := true
## Клик мимо пунктов не пропускать дальше (на странице настроек — пропускать к ползункам).
var eat_outside := true
var _flame: MenuFlame


func _init() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	process_mode = Node.PROCESS_MODE_ALWAYS


## texts — пункты; y0 — верх первого, step — шаг по вертикали, font — размер (кратно 8).
func setup(texts: Array, y0: float, step: float, font := UIFonts.HEAD) -> void:
	for l in items:
		l.queue_free()
	items.clear()
	for i in texts.size():
		var l := Label.new()
		l.text = texts[i]
		l.add_theme_font_size_override("font_size", font)
		l.add_theme_color_override("font_outline_color", Color(0, 0, 0))
		l.add_theme_constant_override("outline_size", 2)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER if left < 0 else HORIZONTAL_ALIGNMENT_LEFT
		l.position = Vector2(maxf(left, 0), y0 + step * i)
		l.size = Vector2(320.0 - maxf(left, 0), float(font) + 4.0)
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(l)
		items.append(l)
	if _flame == null:
		_flame = MenuFlame.new()
		add_child(_flame)
	select(0)


func select(i: int) -> void:
	selected = clampi(i, 0, items.size() - 1)
	for k in items.size():
		items[k].add_theme_color_override("font_color", COLOR_ON if k == selected else COLOR)
	_place_flame()


## Игрок сдвинул выбор: щелчок уголька (программный select — молча).
func _move(i: int) -> void:
	select(i)
	_sound("menu_move")


## Меню живёт и на паузе — звук тоже.
func _sound(id: String) -> void:
	AudioManager.play_2d(id, {"always": true})


func set_flame_visible(on: bool) -> void:
	if _flame:
		_flame.visible = on


func _place_flame() -> void:
	if items.is_empty():
		return
	var l := items[selected]
	var font: Font = l.get_theme_font("font")
	var fs := l.get_theme_font_size("font_size")
	var w := font.get_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	_flame.position = Vector2((160.0 - w * 0.5 if left < 0 else left) - 12.0, l.position.y + fs * 0.5 - 7.0)


## Пункт под точкой экрана (−1 — мимо).
func item_at(p: Vector2) -> int:
	for k in items.size():
		var l := items[k]
		if not l.visible:
			continue
		var font: Font = l.get_theme_font("font")
		var fs := l.get_theme_font_size("font_size")
		var w := font.get_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x + 24.0
		var r := Rect2(160.0 - w * 0.5 if left < 0 else left - 12.0, l.position.y - 2.0, w, fs + 6.0)
		if r.has_point(p):
			return k
	return -1


func _input(event: InputEvent) -> void:
	if not GameState.clicked_once or not is_visible_in_tree() or items.is_empty():
		return
	if not mouse and (event is InputEventMouse or event.is_action("interact")):
		if event.is_action_pressed("interact"):
			get_viewport().set_input_as_handled()
			_sound("menu_select")
			activated.emit(selected)
		return
	if event is InputEventMouseMotion:
		var k := item_at((event as InputEventMouseMotion).position)
		if k >= 0 and k != selected:
			_move(k)
	elif event is InputEventMouseButton and (event as InputEventMouseButton).pressed:
		var mb := event as InputEventMouseButton
		if mb.button_index != MOUSE_BUTTON_LEFT and mb.button_index != MOUSE_BUTTON_RIGHT:
			return
		var k := item_at(mb.position)
		if k >= 0:
			get_viewport().set_input_as_handled()
			select(k)
			_sound("menu_select")
			activated.emit(k)
		else:
			if eat_outside:
				get_viewport().set_input_as_handled()
			outside.emit(mb.button_index, mb.position)
	elif keyboard and event is InputEventKey and (event as InputEventKey).pressed and not (event as InputEventKey).echo:
		var key := (event as InputEventKey).physical_keycode
		match key:
			KEY_W, KEY_UP:
				_move(posmod(selected - 1, items.size()))
				get_viewport().set_input_as_handled()
			KEY_S, KEY_DOWN:
				_move(posmod(selected + 1, items.size()))
				get_viewport().set_input_as_handled()
			KEY_ENTER, KEY_KP_ENTER:
				get_viewport().set_input_as_handled()
				_sound("menu_select")
				activated.emit(selected)
