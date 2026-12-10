extends CanvasLayer
## Экран «Кликни, чтобы начать», захват курсора и пауза.
## В браузере мышь захватывается и звук включается только после клика по странице, поэтому игра стоит на паузе до
## первого клика. После «В главное меню» (GameState.to_main_menu) экран больше не показывается: клик уже был.
## Esc отпускает курсор (браузер делает это и сам) — пауза: «Продолжить», «Настройки», «В главное меню» (с
## подтверждением «Прогресс потеряется. Выйти?»). Клик мимо пунктов или «Продолжить» — захватить курсор, играть дальше.
## Пока открыто главное меню или конец демо (blocked), пауза не показывается.

## Игрок кликнул первый раз: браузер разрешил звук (AudioManager.unlock()).
signal started

## Пока true, пауза не показывается (главное меню, конец демо, отладочная панель).
var blocked := false

var _started := false
## Паузу держит этот экран (а не конец демо) — ему её и снимать. Если пауза началась поверх записки или журнала,
## они закрываются, а пауза переходит к этому экрану.
var _paused_here := false
var _main: MenuList
var _settings: SettingsPanel
var _confirm: Control
var _confirm_list: MenuList
var _title: Label

@onready var _start_panel: Control = $StartPanel
@onready var _resume_panel: Control = $ResumePanel


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_to_group("click_to_start")
	_resume_panel.hide()
	_start_panel.gui_input.connect(_on_panel_input)
	Settings.load_and_apply()
	_build_pause()
	if GameState.clicked_once:
		# Вернулись в главное меню: клик уже был, звук разрешён
		_start_panel.hide()
		_started = true
		started.emit.call_deferred()
	else:
		_start_panel.show()
		get_tree().paused = true


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause"):
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _process(_delta: float) -> void:
	# Курсор мог отпустить и сам браузер (Esc, переключение вкладки)
	if not _started:
		return
	var want := not blocked and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED \
		and get_tree().get_first_node_in_group("main_menu") == null
	if want == _resume_panel.visible:
		# Пока пауза открыта: «В главное меню» нельзя, пока герой «без сознания» (Awaken) — пункт прячется
		if want:
			_main.items[2].visible = not Awaken.busy
		return
	_resume_panel.visible = want
	if want:
		_show_page("main")
		# Пауза не рисуется поверх записки и журнала: сначала они закрываются (пауза теперь — наша)
		var closed := false
		for n in get_tree().get_nodes_in_group("notes_ui"):
			if n.is_open():
				n.close_for_pause()
				closed = true
		if closed or not get_tree().paused:
			get_tree().paused = true
			_paused_here = true
	else:
		get_viewport().gui_release_focus()
		if _paused_here:
			_paused_here = false
			get_tree().paused = false


func is_started() -> bool:
	return _started


func _on_panel_input(event: InputEvent) -> void:
	if not (event is InputEventMouseButton and event.pressed):
		return
	get_viewport().set_input_as_handled()
	if not _started:
		_started = true
		GameState.clicked_once = true
		_start_panel.hide()
		get_tree().paused = false
		AudioManager.unlock()
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		started.emit()


# ─── Пауза ───────────────────────────────────────────────────────────────────

func _build_pause() -> void:
	(_resume_panel.get_node("Prompt") as Label).hide()
	_title = Label.new()
	_title.text = "Пауза"
	_title.add_theme_font_size_override("font_size", UIFonts.HEAD)
	_title.add_theme_color_override("font_color", UIFonts.BONE)
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title.position = Vector2(0.0, 52.0)
	_title.size = Vector2(320.0, 20.0)
	_title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_resume_panel.add_child(_title)
	_main = MenuList.new()
	_main.setup(["Продолжить", "Настройки", "В главное меню"], 100.0, 26.0)
	_main.activated.connect(_on_main)
	_main.outside.connect(func(_b: int, _p: Vector2) -> void: _resume())
	_resume_panel.add_child(_main)
	_settings = SettingsPanel.new()
	_settings.back.connect(_show_page.bind("main"))
	_resume_panel.add_child(_settings)
	_confirm = Control.new()
	_confirm.set_anchors_preset(Control.PRESET_FULL_RECT)
	_confirm.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_resume_panel.add_child(_confirm)
	var q := Label.new()
	q.text = "Прогресс потеряется. Выйти?"
	q.add_theme_font_size_override("font_size", UIFonts.TEXT)
	q.add_theme_color_override("font_color", UIFonts.BONE)
	q.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	q.position = Vector2(0.0, 92.0)
	q.size = Vector2(320.0, 12.0)
	q.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_confirm.add_child(q)
	_confirm_list = MenuList.new()
	_confirm_list.setup(["Да", "Нет"], 122.0, 26.0)
	_confirm_list.activated.connect(func(i: int) -> void:
		if i == 0:
			GameState.to_main_menu()
		else:
			_show_page("main"))
	_confirm.add_child(_confirm_list)
	_show_page("main")


func _show_page(page: String) -> void:
	_main.visible = page == "main"
	_title.visible = page == "main"
	_settings.visible = page == "settings"
	_confirm.visible = page == "confirm"
	if page == "main":
		_main.select(0)
	elif page == "confirm":
		_confirm_list.select(1)


func _on_main(i: int) -> void:
	match i:
		0:
			_resume()
		1:
			_show_page("settings")
		2:
			if not Awaken.busy:
				_show_page("confirm")


## Вернуться в игру: курсор захвачен (в обработчике клика — браузер это разрешает), пауза снимется в _process.
func _resume() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
