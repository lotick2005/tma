extends CanvasLayer
## Отладочная панель подстройки картинки — только при tma/debug/keys = true.
## 0 — открыть / закрыть (курсор освобождается). Всё меняется вживую. Внизу — строка со всеми
## значениями: её можно выделить или скопировать кнопкой и прислать, чтобы вписать как значения по умолчанию.
## Ищет уровень через родителя: WorldEnvironment, Player (тело и светильник), солнце (если есть).
## Если уровень умеет (toggle_day) — кнопка «день / тьма».
## Переключатель «Подписи предметов»: по центру экрана — имя (kind) предмета под прицелом, луч из камеры до LABEL_RANGE м
## (PropRegistry). По этим именам удобно называть предметы в отзывах. Работает и с закрытой панелью.
## Страница «Звук»: ползунок «Угроза» (ThreatDirector.manual_threat), громкость шин, «ложная тревога сейчас»,
## «заглушить фон», «показать звуковые зоны и источники».
## Страница «Тело»: камера в голове, радиус невидимости тела, поворот тела, место светильника, пружина руки
## (то, что подбирается на глаз; клавиша 6 — посмотреть на себя со стороны).
## Страница «Ангел» (этап 6): вход в тестовый «Коридор ангела»; там — времена глаза, скорость погони, скорость ослепления
## и «Вернуться на уровень».

const FONT_SIZE := 8
## Дальность луча подписей предметов, м.
const LABEL_RANGE := 6.0

var _values := {}
var _value_labels := {}
var _env: Environment
var _level: Node
var _sun: DirectionalLight3D
var _lamp: Node
var _body: HeroBody
var _arms: Node
var _panel: PanelContainer
var _out: LineEdit
var _labels_on := false
## Открытая страница: 0 — «Картинка», 1 — «Звук», 2 — «Тело».
var _page := 0
var _pick_label: Label


func _ready() -> void:
	if not ProjectSettings.get_setting_with_override("tma/debug/keys"):
		queue_free()
		return
	layer = 20
	process_mode = Node.PROCESS_MODE_ALWAYS
	_bind.call_deferred()


func _input(event: InputEvent) -> void:
	if event.is_action_pressed("debug_0") and _panel:
		get_viewport().set_input_as_handled()
		_set_open(not _panel.visible)


## Параметры: ключ, подпись, мин, макс, шаг, начальное значение, применить.
func _params() -> Array:
	var fog: Color = PsxMaterial.global_param("psx_fog_color")
	var params := [
		["fog_start", "Туман от", 0.0, 40.0, 0.05, PsxMaterial.global_param("psx_fog_start"),
			func(v: float) -> void: PsxMaterial.set_global("psx_fog_start", v)],
		["fog_end", "Туман до", 1.0, 200.0, 0.1, PsxMaterial.global_param("psx_fog_end"),
			func(v: float) -> void: PsxMaterial.set_global("psx_fog_end", v)],
		["fog_r", "Туман R", 0.0, 1.0, 0.005, fog.r, func(_v: float) -> void: _apply_fog_color()],
		["fog_g", "Туман G", 0.0, 1.0, 0.005, fog.g, func(_v: float) -> void: _apply_fog_color()],
		["fog_b", "Туман B", 0.0, 1.0, 0.005, fog.b, func(_v: float) -> void: _apply_fog_color()],
		["lamp_energy", "Свет сила", 0.0, 3.0, 0.01, _lamp.light_energy,
			func(v: float) -> void: _lamp.light_energy = v],
		["lamp_range", "Свет радиус", 0.5, 10.0, 0.1, _lamp.light_range,
			func(v: float) -> void: _lamp.light_range = v],
		["ambient", "Фон. свет", 0.0, 1.5, 0.005, _env.ambient_light_energy,
			func(v: float) -> void: _env.ambient_light_energy = v],
		["arm_glow", "Подсв. рук", 0.0, 1.0, 0.01, _body.lamp_glow,
			func(v: float) -> void: _body.lamp_glow = v],
		["snap", "Дрожание", 0.0, 4.0, 0.1, PsxMaterial.global_param("psx_snap_pixels"),
			func(v: float) -> void: PsxMaterial.set_global("psx_snap_pixels", v)],
		["affine", "Аффинность", 0.0, 1.0, 0.01, PsxMaterial.global_param("psx_affine"),
			func(v: float) -> void: PsxMaterial.set_global("psx_affine", v)],
		# Запечённый свет в вершинах (Свет 1): 0 — выкл, 1 — как запечено
		["ao", "Затенение", 0.0, 2.0, 0.01, PsxMaterial.global_param("psx_ao_strength"),
			func(v: float) -> void: PsxMaterial.set_global("psx_ao_strength", v)],
		["warm", "Тёплые пятна", 0.0, 2.0, 0.01, PsxMaterial.global_param("psx_warm_strength"),
			func(v: float) -> void: PsxMaterial.set_global("psx_warm_strength", v)],
		["blob", "Тени-пятна", 0.0, 2.0, 0.01, PsxMaterial.global_param("psx_blob_strength"),
			func(v: float) -> void: PsxMaterial.set_global("psx_blob_strength", v)],
	]
	if _sun and _sun.visible:
		params.append(["sun", "Солнце", 0.0, 3.0, 0.01, _sun.light_energy,
			func(v: float) -> void: _sun.light_energy = v])
	return params


func _bind() -> void:
	var level := get_parent()
	_level = level
	var envs := level.find_children("*", "WorldEnvironment", true, false)
	var player := level.find_child("Player", true, false)
	if envs.is_empty() or player == null:
		push_warning("Отладочная панель: не нашла WorldEnvironment или Player")
		return
	_env = (envs[0] as WorldEnvironment).environment
	_body = player.get_node("Body")
	_lamp = player.get_node("Body/OilLamp")
	_arms = player.get_node("Head/Camera3D/Arms")
	var suns := level.find_children("*", "DirectionalLight3D", true, false)
	if not suns.is_empty():
		_sun = suns[0]
	_build()
	_set_open(false)


func _build() -> void:
	_panel = PanelContainer.new()
	_panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 4)
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0.0, 0.0, 0.0, 0.8)
	bg.set_content_margin_all(3)
	_panel.add_theme_stylebox_override("panel", bg)
	var theme := Theme.new()
	theme.default_font_size = FONT_SIZE
	_panel.theme = theme
	add_child(_panel)

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 2)
	_panel.add_child(box)
	var head := HBoxContainer.new()
	box.add_child(head)
	var title := Label.new()
	title.text = "0 —"
	title.tooltip_text = "0 — закрыть панель"
	head.add_child(title)
	var pic_btn := Button.new()
	pic_btn.text = "Картинка"
	head.add_child(pic_btn)
	var snd_btn := Button.new()
	snd_btn.text = "Звук"
	head.add_child(snd_btn)
	var body_btn := Button.new()
	body_btn.text = "Тело"
	head.add_child(body_btn)

	var pic := VBoxContainer.new()
	pic.add_theme_constant_override("separation", 2)
	box.add_child(pic)
	var snd := VBoxContainer.new()
	snd.add_theme_constant_override("separation", 2)
	box.add_child(snd)
	var bod := VBoxContainer.new()
	bod.add_theme_constant_override("separation", 2)
	box.add_child(bod)
	var ang_btn := Button.new()
	ang_btn.text = "Ангел"
	head.add_child(ang_btn)
	var ang := VBoxContainer.new()
	ang.add_theme_constant_override("separation", 2)
	box.add_child(ang)
	var show_page := func(page: int) -> void:
		_page = page
		pic.visible = page == 0
		snd.visible = page == 1
		bod.visible = page == 2
		ang.visible = page == 3
	pic_btn.pressed.connect(show_page.bind(0))
	snd_btn.pressed.connect(show_page.bind(1))
	body_btn.pressed.connect(show_page.bind(2))
	ang_btn.pressed.connect(show_page.bind(3))

	# ─── Картинка ───
	var grid := _make_grid(pic)
	for p in _params():
		_add_slider(grid, p)

	if _level and _level.has_method("toggle_day"):
		var row := HBoxContainer.new()
		pic.add_child(row)
		var day_btn := Button.new()
		day_btn.text = "Сейчас: " + ("день" if _level.is_day() else "тьма") + " — переключить"
		day_btn.pressed.connect(func() -> void:
			_level.toggle_day()
			_rebuild())
		row.add_child(day_btn)
		if _level.has_method("set_cinematic_day"):
			var film_btn := CheckButton.new()
			film_btn.text = "Дневной свет как в ролике"
			film_btn.button_pressed = _level.cinematic_day
			film_btn.toggled.connect(func(on: bool) -> void:
				_level.set_cinematic_day(on)
				_rebuild())
			pic.add_child(film_btn)

	# Полировка демо 11: режим бога (то же — клавиша 7)
	var god_btn := CheckButton.new()
	god_btn.text = "Режим бога: полёт сквозь стены, святые не слышат, смерти нет (7)"
	god_btn.button_pressed = GameState.god_mode
	god_btn.toggled.connect(func(on: bool) -> void:
		var pl := get_tree().get_first_node_in_group("player")
		if pl and pl.has_method("set_god"):
			pl.set_god(on))
	pic.add_child(god_btn)
	# Переходы — первой строкой: страница длиннее экрана (320×240), низ мышью не достать
	var jumps := HBoxContainer.new()
	pic.add_child(jumps)
	pic.move_child(jumps, 0)
	var keys_btn := Button.new()
	keys_btn.text = "4 ключа"
	keys_btn.pressed.connect(func() -> void: get_tree().call_group("key_chain", "debug_give_keys"))
	jumps.add_child(keys_btn)
	if _level and _level.has_method("debug_to_gate"):
		var gate_btn := Button.new()
		gate_btn.text = "К воротам"
		gate_btn.pressed.connect(func() -> void:
			_level.debug_to_gate()
			_set_open(false))
		jumps.add_child(gate_btn)
	var camp_btn := Button.new()
	camp_btn.text = "Лагерь"
	camp_btn.pressed.connect(GameState.debug_to_camp)
	jumps.add_child(camp_btn)
	var labels_btn := CheckButton.new()
	labels_btn.text = "Подписи предметов (имя под прицелом)"
	labels_btn.button_pressed = _labels_on
	labels_btn.toggled.connect(func(on: bool) -> void: _labels_on = on)
	pic.add_child(labels_btn)
	# Эксперимент (Свет 1): кубическая тень от светильника героя; решение — после замера FPS в браузере
	var lamp_sh_btn := CheckButton.new()
	lamp_sh_btn.text = "Тени светильника"
	lamp_sh_btn.button_pressed = _lamp.shadows
	lamp_sh_btn.toggled.connect(func(on: bool) -> void: _lamp.set_shadows(on))
	pic.add_child(lamp_sh_btn)
	if _level and _level.has_method("_update_fire_shadow"):
		var fires := CheckButton.new()
		fires.text = "Тени ближайшего огня"
		fires.button_pressed = _level.fire_shadows
		fires.toggled.connect(func(on: bool) -> void:
			_level.fire_shadows = on
			_level._update_fire_shadow())
		pic.add_child(fires)
	# Полировка демо 6: проверка расстановщика (PropPlacer, CorpsePlacer)
	var boxes_btn := CheckButton.new()
	boxes_btn.text = "Показать габариты предметов"
	boxes_btn.button_pressed = PlaceDebug.is_shown(_level, PlaceDebug.BOXES)
	boxes_btn.toggled.connect(func(on: bool) -> void: PlaceDebug.show_boxes(_level, on))
	pic.add_child(boxes_btn)
	var points_btn := CheckButton.new()
	points_btn.text = "Показать точки опоры тел"
	points_btn.button_pressed = PlaceDebug.is_shown(_level, PlaceDebug.POINTS)
	points_btn.toggled.connect(func(on: bool) -> void: PlaceDebug.show_points(_level, on))
	pic.add_child(points_btn)

	# ─── Звук ───
	var sgrid := _make_grid(snd)
	for p in _sound_params():
		_add_slider(sgrid, p)
	var row2 := HBoxContainer.new()
	snd.add_child(row2)
	var alarm_btn := Button.new()
	alarm_btn.text = "Ложная тревога сейчас"
	alarm_btn.pressed.connect(func() -> void:
		alarm_btn.text = "Ложная тревога сейчас" + ("" if AudioManager.trigger_false_alarm(true) else " (нет места)"))
	row2.add_child(alarm_btn)
	var mute_btn := Button.new()
	mute_btn.text = "Фон: заглушить / вернуть (2)"
	mute_btn.pressed.connect(func() -> void: AudioManager.set_ambience_muted(not AudioManager.is_ambience_muted()))
	row2.add_child(mute_btn)
	# Состояние — словами: рычажок CheckButton на широкой странице уезжает за край экрана
	var new_btn := Button.new()
	var new_text := func() -> String:
		return "Звуки: %s — переключить" % ("НОВЫЕ" if AudioManager.new_sounds else "СТАРЫЕ, до 24.12")
	new_btn.text = new_text.call()
	new_btn.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	new_btn.pressed.connect(func() -> void:
		AudioManager.set_new_sounds(not AudioManager.new_sounds)
		new_btn.text = new_text.call())
	snd.add_child(new_btn)
	snd.move_child(new_btn, 0)
	var zones_btn := CheckButton.new()
	zones_btn.text = "Показать звуковые зоны и источники"
	zones_btn.button_pressed = AudioManager.debug_visible
	zones_btn.toggled.connect(func(on: bool) -> void: AudioManager.set_debug_visible(on))
	snd.add_child(zones_btn)
	var noise_btn := CheckButton.new()
	noise_btn.text = "Шум и святые (5): круги шума, состояния над головами"
	noise_btn.button_pressed = NoiseSystem.debug_visible
	noise_btn.toggled.connect(func(on: bool) -> void: NoiseSystem.set_debug_visible(on))
	snd.add_child(noise_btn)
	var legend := Label.new()
	legend.text = "Зоны: синий — комната, лиловый — подвал, жёлтый — переулок, зелёный — площадка.\nШарик — источник: зелёный слышно напрямую, красный — за стеной."
	snd.add_child(legend)

	# ─── Тело ───
	var bgrid := _make_grid(bod)
	for p in _body_params():
		_add_slider(bgrid, p)
	var body_hint := Label.new()
	body_hint.text = "Светильник — от груди: x вправо, y вверх, z назад (вперёд — минус). 6 — камера со стороны."
	bod.add_child(body_hint)

	# ─── Ангел ───
	var travel := Button.new()
	var angel := _level.get("angel") as Angel if _level else null
	if angel:
		var agrid := _make_grid(ang)
		agrid.columns = 1
		for p in _angel_params(angel):
			_add_slider(agrid, p)
		travel.text = "Вернуться на уровень"
		travel.pressed.connect(GameState.leave_test_level)
	else:
		travel.text = "Коридор ангела"
		travel.pressed.connect(GameState.enter_test_level)
	ang.add_child(travel)
	var ang_hint := Label.new()
	ang_hint.text = "Пробел (держать) — закрыть глаза. Уровень начнётся заново." if angel \
		else "Тестовый уровень. Вернуться можно отсюда же; уровень 1 начнётся заново."
	ang_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	ang.add_child(ang_hint)
	show_page.call(_page)

	var hint := Label.new()
	hint.text = "Строка значений:"
	box.add_child(hint)
	_out = LineEdit.new()
	_out.editable = false
	_out.selecting_enabled = true
	box.add_child(_out)
	var copy := Button.new()
	copy.text = "Копировать"
	copy.pressed.connect(func() -> void: DisplayServer.clipboard_set(_out.text))
	box.add_child(copy)
	_refresh()


func _make_grid(parent: Control) -> GridContainer:
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 6)
	grid.add_theme_constant_override("v_separation", 0)
	parent.add_child(grid)
	return grid


## Звук: угроза (пока нет врагов — отсюда) и громкость шин.
func _sound_params() -> Array:
	var params := [
		["threat", "Угроза", 0.0, 1.0, 0.01, ThreatDirector.manual_threat,
			func(v: float) -> void: ThreatDirector.manual_threat = v],
	]
	for bus in AudioManager.BUSES:
		params.append(["bus_" + bus.to_lower(), bus, -40.0, 6.0, 0.5, AudioManager.get_bus_volume(bus),
			func(v: float) -> void: AudioManager.set_bus_volume(bus, v)])
	# Святые (этап 5): сколько раз в секунду обновляется их поза — 8–12 рвано, как кукла, 30 — плавно
	var saints := get_tree().get_nodes_in_group("saints")
	if not saints.is_empty():
		params.append(["saint_fps", "Святые: поза/с", 4.0, 30.0, 1.0, (saints[0] as Saint).anim_fps,
			func(v: float) -> void:
				for sn in get_tree().get_nodes_in_group("saints"):
					(sn as Saint).set_anim_fps(v)])
	return params


## Ангел (этап 6): легко / сложно. Времена меняются со следующей фазы глаза.
func _angel_params(a: Angel) -> Array:
	return [
		["a_chase", "Погоня м/с", 1.0, 6.0, 0.05, a.chase_speed, func(v: float) -> void: a.chase_speed = v],
		["a_drift", "Дрейф м/с", 0.2, 3.0, 0.05, a.drift_speed, func(v: float) -> void: a.drift_speed = v],
		["a_closed_min", "Закрыт от с", 0.5, 20.0, 0.1, a.closed_min, func(v: float) -> void: a.closed_min = v],
		["a_closed_max", "Закрыт до с", 0.5, 20.0, 0.1, a.closed_max, func(v: float) -> void: a.closed_max = v],
		["a_warn", "Предупр. с", 0.2, 5.0, 0.05, a.warning_time, func(v: float) -> void: a.warning_time = v],
		["a_open", "Открыт с", 0.5, 10.0, 0.1, a.open_time, func(v: float) -> void: a.open_time = v],
		["a_blind", "Ослепл. за с", 0.2, 4.0, 0.05, a.blind_time, func(v: float) -> void: a.blind_time = v],
	]


## Тело и камера: что подбирается на глаз.
func _body_params() -> Array:
	var params := [
		["camera_sway", "Качание камеры", 0.0, 2.0, 0.05, _body.camera_sway, func(v: float) -> void: _body.camera_sway = v],
		["inertia", "Инерция рук", 0.0, 2.0, 0.05, _arms.inertia, func(v: float) -> void: _arms.inertia = v],
		["tremble", "Дрожь светильника", 0.0, 2.0, 0.05, _arms.tremble, func(v: float) -> void: _arms.tremble = v],
		["eye_fwd", "Глаза вперёд", -0.05, 0.25, 0.005, _body.eye_forward, func(v: float) -> void: _body.eye_forward = v],
		["eye_up", "Глаза вверх", 0.0, 0.2, 0.005, _body.eye_up, func(v: float) -> void: _body.eye_up = v],
		["cam_smooth", "Камера жёстк.", 2.0, 60.0, 0.5, _body.camera_smooth,
			func(v: float) -> void: _body.camera_smooth = v],
		["spine_max", "Корпус вниз°", 0.0, 50.0, 1.0, _body.spine_pitch_max,
			func(v: float) -> void: _body.spine_pitch_max = v],
		["spine_from", "Корпус с°", 0.0, 80.0, 1.0, _body.spine_pitch_from,
			func(v: float) -> void: _body.spine_pitch_from = v],
		["run_up", "Бег прямее°", 0.0, 30.0, 0.5, _body.run_upright, func(v: float) -> void: _body.run_upright = v],
		["hide_r", "Тело не видно", 0.0, 0.5, 0.005, _body.hide_radius, func(v: float) -> void: _body.hide_radius = v],
		["turn_thr", "Поворот от°", 20.0, 120.0, 1.0, _body.turn_threshold,
			func(v: float) -> void: _body.turn_threshold = v],
		["turn_rate", "Поворот °/с", 60.0, 720.0, 5.0, _body.turn_rate, func(v: float) -> void: _body.turn_rate = v],
		["turn_move", "Доворот на ходу", 0.05, 1.0, 0.01, _body.turn_time_moving,
			func(v: float) -> void: _body.turn_time_moving = v],
		["breath", "Дыхание°", 0.0, 4.0, 0.05, _body.breath_deg, func(v: float) -> void: _body.breath_deg = v],
		["spring", "Рука пружина", 2.0, 40.0, 0.5, _arms.lamp_spring, func(v: float) -> void: _arms.lamp_spring = v],
		["damping", "Рука затух.", 0.1, 1.5, 0.01, _arms.lamp_damping, func(v: float) -> void: _arms.lamp_damping = v],
		["lamp_yaw", "Носик влево°", -60.0, 90.0, 1.0, _arms.lamp_yaw, func(v: float) -> void: _arms.lamp_yaw = v],
		["curl", "Сгиб пальцев°", 0.0, 140.0, 1.0, _arms.finger_curl, func(v: float) -> void: _arms.finger_curl = v],
		["palm_up", "Ладонь ниже", -0.02, 0.08, 0.001, _arms.palm_up, func(v: float) -> void: _arms.palm_up = v],
		["palm_fwd", "Ладонь вперёд", -0.03, 0.12, 0.001, _arms.palm_forward,
			func(v: float) -> void: _arms.palm_forward = v],
		["fing_yaw", "Пальцы влево°", -30.0, 120.0, 1.0, _arms.fingers_yaw, func(v: float) -> void: _arms.fingers_yaw = v],
	]
	# Камера на бегу (доделка 5-2)
	params.append_array([
		["bob_up", "Бег: качание ↕", 0.0, 0.12, 0.002, _body.run_bob_up, func(v: float) -> void: _body.run_bob_up = v],
		["bob_side", "Бег: качание ↔", 0.0, 0.08, 0.002, _body.run_bob_side,
			func(v: float) -> void: _body.run_bob_side = v],
		["bob_roll", "Бег: крен шага°", 0.0, 4.0, 0.1, _body.run_bob_roll, func(v: float) -> void: _body.run_bob_roll = v],
		["turn_roll", "Бег: крен повор.°", 0.0, 8.0, 0.1, _body.run_turn_roll,
			func(v: float) -> void: _body.run_turn_roll = v],
		["turn_roll_rate", "Крен при °/с", 30.0, 360.0, 5.0, _body.run_turn_roll_rate,
			func(v: float) -> void: _body.run_turn_roll_rate = v],
		["stop_nod", "Стоп: кивок°", 0.0, 10.0, 0.1, _body.run_stop_nod, func(v: float) -> void: _body.run_stop_nod = v],
		["stop_dip", "Стоп: просадка", 0.0, 0.12, 0.002, _body.run_stop_dip,
			func(v: float) -> void: _body.run_stop_dip = v],
	])
	for o in [["lamp", "Свет."], ["lamp_run", "Бег"], ["lamp_crouch", "Присед"], ["lamp_down", "В пол"], ["lamp_wall", "Стена"],
			["hold", "Предм."], ["hold_down", "Пр. в пол"]]:
		var prop: String = ("left_hold_offset" + o[0].trim_prefix("hold")) if o[0].begins_with("hold") \
			else "lamp_offset" + o[0].trim_prefix("lamp")
		var cur: Vector3 = _arms.get(prop)
		for axis in 3:
			var ax: String = ["x", "y", "z"][axis]
			params.append([o[0] + "_" + ax, "%s %s" % [o[1], ax], -0.5, 0.5, 0.005, cur[axis], _offset_setter(prop, axis)])
	return params


## Ползунок одной оси Vector3-параметра рук.
func _offset_setter(prop: String, axis: int) -> Callable:
	return func(v: float) -> void:
		var vec: Vector3 = _arms.get(prop)
		vec[axis] = v
		_arms.set(prop, vec)


func _add_slider(grid: GridContainer, p: Array) -> void:
	var key: String = p[0]
	_values[key] = float(p[5])
	var row := HBoxContainer.new()
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var name_label := Label.new()
	name_label.text = p[1]
	name_label.custom_minimum_size.x = 44
	row.add_child(name_label)
	var slider := HSlider.new()
	slider.min_value = p[2]
	slider.max_value = p[3]
	slider.step = p[4]
	slider.value = _values[key]
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(slider)
	var value_label := Label.new()
	value_label.custom_minimum_size.x = 22
	value_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	row.add_child(value_label)
	_value_labels[key] = value_label
	var apply: Callable = p[6]
	slider.value_changed.connect(func(v: float) -> void:
		_values[key] = v
		apply.call(v)
		_refresh())
	grid.add_child(row)


func _process(_delta: float) -> void:
	if _pick_label == null:
		_pick_label = Label.new()
		_pick_label.add_theme_font_size_override("font_size", FONT_SIZE)
		_pick_label.add_theme_color_override("font_outline_color", Color.BLACK)
		_pick_label.add_theme_constant_override("outline_size", 2)
		_pick_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_pick_label.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
		_pick_label.grow_horizontal = Control.GROW_DIRECTION_BOTH
		_pick_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(_pick_label)
	_pick_label.visible = _labels_on
	if not _labels_on:
		return
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var from := cam.global_position
	var dir := -cam.global_transform.basis.z
	# Стены закрывают предметы за ними
	var query := PhysicsRayQueryParameters3D.create(from, from + dir * LABEL_RANGE)
	var player := _level.find_child("Player", true, false) as CollisionObject3D
	if player:
		query.exclude = [player.get_rid()]
	var hit := cam.get_world_3d().direct_space_state.intersect_ray(query)
	var limit: float = from.distance_to(hit.position) if not hit.is_empty() else INF
	var kind := PropRegistry.pick(from, dir, LABEL_RANGE, limit)
	_pick_label.text = "+\n" + kind


## Пересобрать панель после смены света: ползунки берут новые значения.
func _rebuild() -> void:
	_panel.queue_free()
	_values.clear()
	_value_labels.clear()
	_build()
	_set_open(true)


func _apply_fog_color() -> void:
	var c := Color(_values.get("fog_r", 0.0), _values.get("fog_g", 0.0), _values.get("fog_b", 0.0))
	PsxMaterial.set_global("psx_fog_color", c)
	_env.background_color = c


func _refresh() -> void:
	var parts: PackedStringArray = []
	for key in _values:
		var v: float = _values[key]
		_value_labels[key].text = "%.2f" % v if absf(v) < 10.0 else "%.1f" % v
		parts.append("%s=%.3f" % [key, v])
	_out.text = " ".join(parts)


func _set_open(open: bool) -> void:
	_panel.visible = open
	var cts := get_tree().get_first_node_in_group("click_to_start")
	if cts:
		cts.blocked = open
	if open:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	elif cts and cts.is_started():
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
