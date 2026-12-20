class_name NotesUI
extends CanvasLayer
## Чтение записок и журнал (этап 5б, CLAUDE.md §6). Экран в низком разрешении (как вся игра, 320×240),
## тёмная подложка, игра на паузе.
##  • open_note(id) — прочитать записку из мира (зовёт HeroHands по ПКМ). ПКМ — дальше по страницам, на последней — закрыть.
##    Прочитанная попадает в журнал: GameState.read_notes (id в порядке прочтения).
##  • Лист — материал записки (свиток, восковая табличка, дощечка, черепок; у надписей — камень, свинец, дерево), фон
##    рисует NoteMaterials кодом. Текст лежит внутри формы, цвет букв — по материалу.
##  • Священная записка — цитата, пустая строка и приписка (чуть бледнее). Ссылки на стих на экране нет (полировка демо 12). Если всё вместе не
##    влезает в лист — две страницы: цитата с подписью, потом приписка. Шрифт не уменьшаем (Public Pixel 8 px).
##  • При первом прочтении сначала ~ORIG_HOLD с виден текст на языке автора (поле original: иврит справа налево или
##    греческий), потом за ORIG_FADE с он растворяется дизерингом и проступает русский. ПКМ в это время — сразу русский.
##    Из журнала — сразу русский.
##  • Tab — журнал: список прочитанных. W / S (или колесо мыши) — выбрать, ПКМ (или ЛКМ) — перечитать, ПКМ — назад к
##    списку, Tab — закрыть.
## Звук: свиток — parchment, табличка и черепок — wood_clack (play_2d с «always»: на паузе тоже звучит).

enum Mode { NONE, READ, JOURNAL, JOURNAL_READ }

## Цвет заголовка журнала.
const HEAD_COLOR := Color(0.86, 0.79, 0.62)
## Материал по умолчанию — по виду записки в мире (если в данных нет поля material).
const FORM_MATERIAL := {"scroll": "scroll", "tablet": "wood", "shard": "shard", "stone": "stone", "board": "wood"}
## Оригинал: сколько виден, с, и за сколько растворяется в перевод, с.
const ORIG_HOLD := 2.0
const ORIG_FADE := 0.4
## Зазор между подписью-источником и припиской («пустая строка»), пикселей.
const GAP := 8
const DIM := Color(0.55, 0.5, 0.43)
const SELECT := Color(1.0, 0.8, 0.5)
## Строка журнала для записки без подписи: начало текста, столько символов.
const LIST_CHARS := 30

var _keys_label: Label
var mode := Mode.NONE
## Страницы открытой записки: [{"quote": bool, "addendum": bool}], номер текущей.
var _pages: Array = []
var _page_i := 0

var _player: Player
var _sel := 0
var _dim: ColorRect
var _page: Control
var _bg: TextureRect
var _body_w := 208.0
var _body_h := 160.0
var _orig_box: Control
var _orig: Label
var _mat_ru: ShaderMaterial
var _mat_orig: ShaderMaterial
var _orig_tween: Tween
var _body: VBoxContainer
var _text: Label
var _source: Label
var _gap: Control
var _addendum: Label
var _hint: Label
var _journal: ColorRect
var _list: VBoxContainer
var _journal_hint: Label


func _ready() -> void:
	layer = 8
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_to_group("notes_ui")
	_build()
	_show(Mode.NONE)
	_prewarm()


## Полировка демо 12: при первом открытии записки подлагивало — фоны материалов (Image 320×240 попиксельно) и глифы
## шрифта считались в этот момент. Теперь всё готовится при загрузке уровня: все фоны, а тексты всех записок и надписей
## (с оригиналами) один раз раскладываются в невидимых строках, чтобы шрифт заранее растеризовал глифы.
func _prewarm() -> void:
	NoteMaterials.prewarm()
	var all := ""
	for d: Dictionary in [Notes.T.NOTES, Notes.T.SIGNS]:
		for id: String in d:
			var inf: Dictionary = d[id]
			all += String(inf.get("text", "")) + String(inf.get("addendum", "")) + String(inf.get("original", ""))
	# Почти прозрачно, но рисуется (совсем прозрачное движок пропускает): шейдер растворения компилируется,
	# фоны загружаются в видеопамять
	var probe := Control.new()
	probe.modulate.a = 0.01
	probe.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for n: String in ["scroll", "wax", "wood", "shard", "stone", "lead"]:
		var tr := TextureRect.new()
		tr.texture = NoteMaterials.get_material(n).tex
		tr.size = Vector2(8, 8)
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		probe.add_child(tr)
	var lab := Label.new()
	lab.text = all
	lab.material = _mat_ru
	lab.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lab.size = Vector2(320, 8)
	lab.mouse_filter = Control.MOUSE_FILTER_IGNORE
	probe.add_child(lab)
	add_child(probe)
	# Через пару кадров (успели отрисовать — глифы в атласе шрифта) строка больше не нужна
	get_tree().create_timer(0.5, true, false, true).timeout.connect(probe.queue_free)


## Кто читает: пока герой «заперт» (катсцена, обморок), журнал не открывается.
func setup(player: Player) -> void:
	_player = player


func is_open() -> bool:
	return mode != Mode.NONE


## Прочитать записку из мира: экран чтения, пауза, звук; записка — в журнал (надпись — нет).
func open_note(id: String) -> void:
	if Notes.info(id).is_empty() or is_open():
		return
	# Надписи в мире (водоём, гиря, доска) — не в журнал (полировка демо 11)
	GameState.hints_shown.read = true
	var first := false
	if Notes.is_sign(id):
		# Надпись: оригинал — при первом прочтении (полировка демо 12), в журнал не попадает
		first = not GameState.read_signs.has(id)
		GameState.read_signs[id] = true
	else:
		first = not GameState.read_notes.has(id)
		if first:
			GameState.read_notes.append(id)
	_fill_page(id, first)
	_sound(id)
	get_tree().paused = true
	_show(Mode.READ)


func _input(event: InputEvent) -> void:
	if mode == Mode.NONE:
		if event.is_action_pressed("journal") and _can_open_journal():
			GameState.hints_shown.journal = true
			get_viewport().set_input_as_handled()
			_sel = maxi(GameState.read_notes.size() - 1, 0)
			_fill_list()
			get_tree().paused = true
			_show(Mode.JOURNAL)
		return
	if event is InputEventMouseMotion:
		return
	match mode:
		Mode.READ:
			if event.is_action_pressed("interact"):
				if _orig_tween != null:
					_end_original()
				elif _page_i < _pages.size() - 1:
					_turn_page()
				else:
					_close()
		Mode.JOURNAL_READ:
			if event.is_action_pressed("interact") or _is_click(event):
				if _page_i < _pages.size() - 1:
					_turn_page()
				else:
					_show(Mode.JOURNAL)
			elif event.is_action_pressed("journal"):
				_close()
		Mode.JOURNAL:
			var n := GameState.read_notes.size()
			if event.is_action_pressed("journal"):
				_close()
			elif n > 0 and (event.is_action_pressed("interact") or _is_click(event)):
				var id: String = GameState.read_notes[_sel]
				_fill_page(id)
				_sound(id)
				_show(Mode.JOURNAL_READ)
			elif n > 0 and (event.is_action_pressed("move_forward") or event.is_action_pressed("ui_up") or _wheel(event, MOUSE_BUTTON_WHEEL_UP)):
				_sel = (_sel - 1 + n) % n
				_fill_list()
			elif n > 0 and (event.is_action_pressed("move_back") or event.is_action_pressed("ui_down") or _wheel(event, MOUSE_BUTTON_WHEEL_DOWN)):
				_sel = (_sel + 1) % n
				_fill_list()
	# Пока экран открыт, клавиши и клики до игры не доходят (Esc — пропускаем: записка закроется, включится пауза,
	# её ведёт ClickToStart: курсор отпущен — он закрывает записку и ставит паузу)
	if not event.is_action_pressed("pause"):
		get_viewport().set_input_as_handled()


func _can_open_journal() -> bool:
	if get_tree().paused or Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		return false
	return _player == null or not _player.locked


func _close() -> void:
	_end_original()
	_show(Mode.NONE)
	get_tree().paused = false


## Закрыть записку или журнал, не снимая паузу: её теперь держит экран паузы (ClickToStart — Esc, курсор отпущен).
func close_for_pause() -> void:
	_end_original()
	_show(Mode.NONE)


func _is_click(event: InputEvent) -> bool:
	return event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT


func _wheel(event: InputEvent, button: MouseButton) -> bool:
	return event is InputEventMouseButton and event.pressed and event.button_index == button


func _sound(id: String) -> void:
	var mat := _material_of(id)
	if mat == "scroll":
		AudioManager.play_2d("parchment", {"always": true})
	elif mat == "stone" or mat == "lead" or Notes.is_sign(id):
		return
	else:
		AudioManager.play_2d("wood_clack", {"always": true, "db": -4.0})


func _show(m: Mode) -> void:
	mode = m
	_dim.visible = m != Mode.NONE
	_page.visible = m == Mode.READ or m == Mode.JOURNAL_READ
	_journal.visible = m == Mode.JOURNAL
	_update_hint()


# ─── Наполнение ──────────────────────────────────────────────────────────────

func _material_of(id: String) -> String:
	var inf := Notes.info(id)
	return inf.get("material", FORM_MATERIAL.get(inf.get("form", "scroll"), "scroll"))


## Наполнить лист запиской id и поставить первую страницу. first — первое прочтение: сначала оригинал.
func _fill_page(id: String, first := false) -> void:
	var inf := Notes.info(id)
	var sacred: bool = inf.get("type", "soldier") == "sacred"
	var m := NoteMaterials.get_material(_material_of(id))
	_bg.texture = m.tex
	var r: Rect2 = m.rect
	_body_w = r.size.x
	_body_h = r.size.y
	for box: Control in [_body, _orig_box]:
		box.position = r.position
		box.size = r.size
	for l: Label in [_text, _source, _addendum, _orig]:
		l.custom_minimum_size.x = _body_w
		l.add_theme_color_override("font_shadow_color", m.shadow)
	_text.text = inf.get("text", "")
	_text.add_theme_color_override("font_color", m.ink)
	_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER if sacred else HORIZONTAL_ALIGNMENT_LEFT
	_source.text = inf.get("source", "")
	_source.add_theme_color_override("font_color", m.faint)
	_addendum.text = inf.get("addendum", "")
	_addendum.add_theme_color_override("font_color", m.faint)
	# Оригинал: иврит — справа налево, по правому краю; греческий — как русский текст
	var orig: String = inf.get("original", "")
	_orig.size = r.size
	_orig.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_orig.text = orig
	_orig.add_theme_color_override("font_color", m.ink)
	var rtl := _is_hebrew(orig)
	_orig.text_direction = Control.TEXT_DIRECTION_RTL if rtl else Control.TEXT_DIRECTION_LTR
	_orig.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT if rtl else HORIZONTAL_ALIGNMENT_LEFT
	_pages = [{"quote": true, "addendum": true}]
	# Не влезло одним листом — цитата с подписью, потом приписка
	if inf.has("addendum") and _height_of({"quote": true, "addendum": true}) > _body_h:
		_pages = [{"quote": true, "addendum": false}, {"quote": false, "addendum": true}]
	_page_i = 0
	_show_page()
	_end_original()
	if first and orig != "":
		_start_original()


func _is_hebrew(t: String) -> bool:
	for i in t.length():
		var c := t.unicode_at(i)
		if c >= 0x0590 and c <= 0x05FF:
			return true
	return false


## Оригинал виден ORIG_HOLD с, потом за ORIG_FADE с растворяется дизерингом в перевод.
func _start_original() -> void:
	_set_dissolve(0.0)
	_orig_box.visible = true
	_orig_tween = create_tween()
	_orig_tween.tween_interval(ORIG_HOLD)
	_orig_tween.tween_method(_set_dissolve, 0.0, 1.0, ORIG_FADE)
	_orig_tween.finished.connect(_end_original)


## Сразу перевод (дорастворилось, ПКМ, закрыли).
func _end_original() -> void:
	if _orig_tween != null:
		_orig_tween.kill()
		_orig_tween = null
	_set_dissolve(1.0)
	if _orig_box != null:
		_orig_box.visible = false


func _set_dissolve(t: float) -> void:
	_mat_ru.set_shader_parameter("t", t)
	_mat_orig.set_shader_parameter("t", t)


func _turn_page() -> void:
	_page_i += 1
	_show_page()
	AudioManager.play_2d("parchment", {"always": true, "db": -8.0})


func _show_page() -> void:
	var pg: Dictionary = _pages[_page_i]
	_text.visible = pg.quote
	_source.visible = pg.quote and _source.text != ""
	_gap.visible = pg.quote and pg.addendum
	_addendum.visible = pg.addendum and _addendum.text != ""
	_body.size = Vector2(_body_w, _body_h)
	_update_hint()


func _update_hint() -> void:
	if _hint == null:
		return
	var last := _page_i >= _pages.size() - 1
	if mode == Mode.READ:
		_hint.text = "ПКМ — закрыть" if last else "ПКМ — дальше"
	else:
		_hint.text = ("ПКМ — назад · Tab — закрыть" if last else "ПКМ — дальше · Tab — закрыть")


## Высота страницы (какие части видны), пикселей, при ширине места под текст.
func _height_of(pg: Dictionary) -> float:
	var h := 0.0
	if pg.quote:
		h += _label_h(_text)
		if _source.text != "":
			h += _label_h(_source)
		if pg.addendum:
			h += GAP
	if pg.addendum:
		h += _label_h(_addendum)
	return h


func _label_h(l: Label) -> float:
	l.size = Vector2(_body_w, 1.0)
	return l.get_minimum_size().y


func _fill_list() -> void:
	for c in _list.get_children():
		c.queue_free()
	_keys_label.text = "Ключи: %d из 4" % GameState.keys if GameState.current_level == "level_1" else ""
	var ids := GameState.read_notes
	if ids.is_empty():
		_list.add_child(_label("Пусто", UIFonts.TEXT, DIM))
		_journal_hint.text = "Tab — закрыть"
		return
	_journal_hint.text = "W / S — выбрать · ПКМ — читать\nTab — закрыть"
	# Окно списка: не больше 9 строк вокруг выбранной (строка 8 px + 1)
	var first := clampi(_sel - 4, 0, maxi(ids.size() - 9, 0))
	for i in range(first, mini(first + 9, ids.size())):
		var inf := Notes.info(ids[i])
		var title: String = inf.title if inf.has("title") else _short(inf.get("text", ""))
		var on := i == _sel
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 3)
		_list.add_child(row)
		row.add_child(_label("›" if on else " ", UIFonts.TEXT, SELECT))
		var icon := TextureRect.new()
		icon.texture = NoteMaterials.get_material(_material_of(ids[i])).tex
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.custom_minimum_size = Vector2(16, 10)
		icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		row.add_child(icon)
		var caption := _label(title, UIFonts.TEXT, SELECT if on else DIM)
		caption.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		caption.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		row.add_child(caption)


func _short(t: String) -> String:
	t = t.replace("\n", " ")
	if t.length() <= LIST_CHARS:
		return t
	var cut := t.substr(0, LIST_CHARS)
	var sp := cut.rfind(" ")
	if sp > LIST_CHARS / 2:
		cut = cut.substr(0, sp)
	return cut.rstrip(" .,:—") + "…"


# ─── Узлы ────────────────────────────────────────────────────────────────────

func _build() -> void:
	_dim = ColorRect.new()
	_dim.color = Color(0.0, 0.0, 0.0, 0.6)
	_dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	_dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_dim)

	# Лист: фон-материал на весь экран (вне формы прозрачно). Текст в столбце внутри формы: цитата, подпись-источник
	# (справа), зазор, приписка. Поверх — оригинал (тот же столбец), растворяется в перевод
	_mat_ru = ShaderMaterial.new()
	_mat_ru.shader = preload("res://shaders/note_dissolve.gdshader")
	_mat_orig = _mat_ru.duplicate()
	_mat_orig.set_shader_parameter("invert", true)
	_page = Control.new()
	_page.set_anchors_preset(Control.PRESET_FULL_RECT)
	_page.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_page)
	_bg = TextureRect.new()
	_bg.size = Vector2(320, 240)
	_bg.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_page.add_child(_bg)
	_body = VBoxContainer.new()
	_body.add_theme_constant_override("separation", 0)
	_body.alignment = BoxContainer.ALIGNMENT_CENTER
	_page.add_child(_body)
	_text = _note_label()
	_body.add_child(_text)
	_source = _note_label()
	_source.autowrap_mode = TextServer.AUTOWRAP_OFF
	_source.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_body.add_child(_source)
	_gap = Control.new()
	_gap.custom_minimum_size = Vector2(0, GAP)
	_gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_body.add_child(_gap)
	_addendum = _note_label()
	_body.add_child(_addendum)
	_orig_box = Control.new()
	_orig_box.visible = false
	_page.add_child(_orig_box)
	_orig = _note_label()
	_orig.material = _mat_orig
	_orig_box.add_child(_orig)

	_journal = _panel(Vector2(276, 176))
	_journal.color = Color.TRANSPARENT
	var tablet := TextureRect.new()
	tablet.texture = NoteMaterials.get_material("wax").tex
	tablet.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tablet.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	tablet.position = Vector2(-46, -44)
	tablet.size = Vector2(368, 264)
	_journal.add_child(tablet)
	var title := _label("Журнал", UIFonts.HEAD, HEAD_COLOR)
	title.position = Vector2(14, 8)
	_journal.add_child(title)
	_list = VBoxContainer.new()
	_list.add_theme_constant_override("separation", 1)
	_list.position = Vector2(14, 29)
	_list.size = Vector2(248, 96)
	_journal.add_child(_list)
	# Цепочка ключей (уровень 1): отдельной строкой под записками
	_keys_label = _label("", UIFonts.TEXT, Color(0.80, 0.77, 0.71))
	_keys_label.position = Vector2(14, 134)
	_journal.add_child(_keys_label)
	_journal_hint = _label("", UIFonts.TEXT, DIM)
	_journal_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_journal_hint.position = Vector2(0, 150)
	_journal_hint.size = Vector2(276, 20)
	_journal.add_child(_journal_hint)

	# Подсказка под листом, внизу экрана
	_hint = _label("", UIFonts.TEXT, Color(0.80, 0.75, 0.66))
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint.add_theme_color_override("font_outline_color", Color.BLACK)
	_hint.add_theme_constant_override("outline_size", 2)
	_hint.position = Vector2(0, 230)
	_hint.size = Vector2(320, 10)
	_page.add_child(_hint)


func _panel(size: Vector2) -> ColorRect:
	var p := ColorRect.new()
	p.color = Color(0.055, 0.045, 0.035, 0.94)
	p.size = size
	p.position = (Vector2(320, 240) - size) * 0.5
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(p)
	return p


## Строка текста записки: перенос по словам, шрифт темы (8 px), растворяется шейдером (перевод).
func _note_label() -> Label:
	var l := Label.new()
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.material = _mat_ru
	l.add_theme_constant_override("shadow_offset_x", 0)
	l.add_theme_constant_override("shadow_offset_y", 1)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


func _label(text: String, font_size: int, color: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", color)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l
