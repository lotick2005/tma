class_name MainMenu
extends Node
## Главное меню демо (CLAUDE.md §2 «Старт игры»): после «Кликни, чтобы начать» — живая сцена уровня 1 во тьме и
## пункты «Начать», «Настройки». Уровень собран один раз: меню — тот же уровень во тьме, камера медленно плывёт по
## площади у ворот Антонии (скала, жаровни, маяк на башне; маятник по дуге, петля MENU.period с, без резких поворотов),
## героя и интерфейса игры в кадре нет.
## Раз в MENU.saint_every с в глубине проходит святой — силуэт в тумане с тихим напевом (3D). Звук — хор
## prayer_choir (слой "menu") поверх фона тьмы.
## «Начать» — затемнение MENU.fade с, сигнал start_requested (уровень включает день и вступление), потом
## затемнение уходит. Данные — MENU в data/level_1_western_street.gd.

## Затемнение закрыло экран: уровню пора переключиться в день и начать вступление.
signal start_requested

const D := preload("res://data/level_1_western_street.gd")

var camera: Camera3D
var _level: Node3D
var _m: Dictionary
var _t := 0.0
var _layer: CanvasLayer
var _black: ColorRect
var _title: Label
var _list: MenuList
var _settings: SettingsPanel
var _ui_on := false
var _starting := false
var _saint: CutsceneActor
var _saint_tw: Tween
var _saint_wait := 0.0
var _rng := RandomNumberGenerator.new()


func setup(level: Node3D) -> void:
	_level = level
	_m = D.MENU
	name = "MainMenu"
	add_to_group("main_menu")
	process_mode = Node.PROCESS_MODE_ALWAYS
	_rng.seed = 33
	camera = Camera3D.new()
	camera.name = "MenuCamera"
	camera.fov = float(_m.fov)
	camera.far = (level.darkness as LightingPreset).camera_far
	level.add_child(camera)
	camera.make_current()
	_update_camera()
	_saint_wait = float(_m.saint_first)
	_build_ui()


# ─── Камера ──────────────────────────────────────────────────────────────────

## Маятник по дуге вокруг точки focus: угол качается синусом (в концах плавно замирает), высота дышит.
func _update_camera() -> void:
	var gate: Vector3 = _level.get("_gate_point")
	var focus: Vector3 = gate + (_m.focus as Vector3)
	var w := TAU * _t / float(_m.period)
	var ang := deg_to_rad(float(_m.angle) + float(_m.swing) * sin(w))
	var r := float(_m.radius) + float(_m.radius_breath) * sin(w * 2.0 + 0.7)
	var pos := focus + Vector3(sin(ang), 0.0, cos(ang)) * r
	pos.y = gate.y + float(_m.height) + float(_m.height_breath) * sin(w + 1.1)
	var look: Vector3 = gate + (_m.look as Vector3)
	camera.global_transform = Transform3D(Basis.looking_at(look - pos, Vector3.UP), pos)


func _process(delta: float) -> void:
	if camera == null:
		return
	if not get_tree().paused:
		_t += delta
		_update_camera()
		_update_saint(delta)


# ─── Святой в глубине ───────────────────────────────────────────────────────

func _update_saint(delta: float) -> void:
	if _saint != null or _starting:
		return
	_saint_wait -= delta
	if _saint_wait > 0.0:
		return
	var paths: Array = _m.saint_paths
	var p: Array = paths[_rng.randi() % paths.size()]
	var gate: Vector3 = _level.get("_gate_point")
	var from: Vector3 = _ground(gate + (p[0] as Vector3))
	var to: Vector3 = _ground(gate + (p[1] as Vector3))
	if _rng.randf() < 0.5:
		var tmp := from
		from = to
		to = tmp
	_saint = CutsceneActor.new()
	_saint.name = "MenuSaint"
	_saint.model = "saint_a" if _rng.randf() < 0.5 else "saint_b"
	_saint.steps = false
	_level.add_child(_saint)
	_saint.global_position = from
	_saint.face(to)
	var em := AudioManager.add_emitter("saint_chant_01", _saint, Vector3(0.0, 1.55, 0.0))
	if em:
		em.main.pitch_scale = _rng.randf_range(0.92, 1.06)
	var time := from.distance_to(to) / float(_m.saint_speed)
	_saint_tw = create_tween()
	_saint_tw.tween_property(_saint, "global_position", to, time)
	_saint_tw.finished.connect(func() -> void:
		if is_instance_valid(_saint):
			_saint.queue_free()
		_saint = null
		_saint_wait = _rng.randf_range(_m.saint_every.x, _m.saint_every.y))


## Точка на земле под p (луч вниз по коллизиям уровня).
func _ground(p: Vector3) -> Vector3:
	var q := PhysicsRayQueryParameters3D.create(p + Vector3.UP * 3.0, p + Vector3.DOWN * 6.0, 1)
	var hit := _level.get_world_3d().direct_space_state.intersect_ray(q)
	return hit.position if not hit.is_empty() else p


# ─── Экран ───────────────────────────────────────────────────────────────────

func _build_ui() -> void:
	_layer = CanvasLayer.new()
	_layer.layer = 9
	add_child(_layer)
	# Лёгкая виньетка снизу не нужна: пункты с обводкой читаются на тёмной сцене
	_title = Label.new()
	_title.text = "ТЬМА ПО ВСЕЙ ЗЕМЛЕ"
	_title.add_theme_font_override("font", UIFonts.TITLE_FONT)
	_title.add_theme_font_size_override("font_size", UIFonts.TITLE_SIZE)
	_title.add_theme_color_override("font_color", UIFonts.BONE)
	_title.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	_title.add_theme_constant_override("outline_size", 3)
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title.position = Vector2(0.0, 34.0)
	_title.size = Vector2(320.0, 32.0)
	_title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_title.modulate.a = 0.0
	_layer.add_child(_title)
	_list = MenuList.new()
	_list.setup(["Начать", "Настройки"], 148.0, 26.0)
	_list.activated.connect(_on_item)
	_list.outside.connect(func(button: int, _p: Vector2) -> void:
		if button == MOUSE_BUTTON_RIGHT:
			_on_item(_list.selected))
	_list.modulate.a = 0.0
	_list.visible = false
	_layer.add_child(_list)
	_settings = SettingsPanel.new()
	_settings.visible = false
	_settings.back.connect(_show_main)
	_layer.add_child(_settings)
	_black = ColorRect.new()
	_black.color = Color(0, 0, 0, 0)
	_black.set_anchors_preset(Control.PRESET_FULL_RECT)
	_black.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_layer.add_child(_black)


## После «Кликни, чтобы начать»: курсор виден, хор, название медленно проступает, потом пункты.
func show_ui() -> void:
	if _ui_on:
		return
	_ui_on = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	AudioManager.set_layer("menu", "prayer_choir", 4.0)
	var tw := create_tween()
	tw.tween_property(_title, "modulate:a", 1.0, float(_m.title_fade))
	tw.parallel().tween_callback(func() -> void: _list.visible = true).set_delay(float(_m.items_delay))
	tw.parallel().tween_property(_list, "modulate:a", 1.0, 1.0).set_delay(float(_m.items_delay))


func is_starting() -> bool:
	return _starting


func _on_item(i: int) -> void:
	if _starting or not _list.visible:
		return
	match i:
		0:
			start()
		1:
			_list.visible = false
			_title.visible = false
			_settings.visible = true


func _show_main() -> void:
	_settings.visible = false
	_title.visible = true
	_list.visible = true


## «Начать»: затемнение, уровень включает день и вступление (start_requested), затемнение уходит, меню исчезает.
## instant — без затемнения (отладка: клавиша 4 пропускает вступление прямо из меню).
func start(instant := false) -> void:
	if _starting:
		return
	_starting = true
	# Курсор — сейчас, в обработчике клика или клавиши (браузер захватывает его только так)
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	_list.visible = false
	_settings.visible = false
	AudioManager.clear_layer("menu", 0.3 if instant else float(_m.fade))
	if not instant:
		var tw := create_tween()
		tw.tween_property(_black, "color:a", 1.0, float(_m.fade))
		await tw.finished
	_title.visible = false
	if _saint_tw:
		_saint_tw.kill()
	if is_instance_valid(_saint):
		_saint.queue_free()
	_saint = null
	start_requested.emit()
	camera.queue_free()
	camera = null
	if not instant:
		await get_tree().process_frame
		var tw2 := create_tween()
		tw2.tween_property(_black, "color:a", 0.0, 0.6)
		await tw2.finished
	queue_free()
