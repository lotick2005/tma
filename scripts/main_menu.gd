class_name MainMenu
extends Node
## Отдельный склеп под уровнем. Освобождается при переходе ко вступлению.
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
var _crypt: Node3D
var _monks: Array[CutsceneActor] = []
var _saint_wait := 5.0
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
	_build_crypt()
	_build_ui()


# ─── Камера ──────────────────────────────────────────────────────────────────

## Маятник по дуге вокруг точки focus: угол качается синусом (в концах плавно замирает), высота дышит.
func _update_camera() -> void:
	var gate: Vector3 = _m.origin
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


func _build_crypt() -> void:
	_crypt = Node3D.new()
	_crypt.name = "Crypt"
	add_child(_crypt)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = _m.fog
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.47, 0.32, 0.26)
	env.ambient_light_energy = 0.28
	camera.environment = env
	camera.far = _m.fog_end
	var b := LevelBuilder.new(_crypt)
	var glows := Glows.new()
	var o: Vector3 = _m.origin
	var w: float = _m.width
	var d: float = _m.depth
	var h: float = _m.ceiling
	var mats: Dictionary = _level.get("_m")
	b.box(o + Vector3.DOWN * 0.5, Vector3(w, 0.5, d), mats.paving_dark, 2.0)
	b.box(o + Vector3.UP * h, Vector3(w, 0.3, d), mats.rubble, 2.0)
	for side in [-1, 1]:
		b.box(o + Vector3.RIGHT * side * w * 0.5, Vector3(0.6, h, d), mats.rubble, 2.0)
		b.box(o + Vector3.BACK * side * d * 0.5, Vector3(w, h, 0.5), mats.ashlar, 2.0)
		for j in 3:
			b.box(o + Vector3(side * w * 0.32, 0, (j - 1) * d * 0.35), Vector3(0.8, h, 0.85), mats.ashlar, 1.6)
	var p := PropPlacer.new(b.place_world(), null, b, glows, 33)
	p.place("corpse_pile", _point(_m.pile))
	for pool in _m.pools:
		p.place("blood_pool", _point(pool), _rng.randf() * TAU)
	p.place("blood_drag", _point(_m.pools[0]), 0.46)
	for body in _m.bodies:
		CorpsePlacer.place_resting(p, _point(body[0]), body[1], body[2], body[3])
	CorpsePlacer.free_models()
	# Пирамида из черепов, каждый верхний опирается на четыре нижних.
	p.skull_heap(_point(_m.skulls), 4)
	for bone in _m.bones:
		p.place("skull", _point(bone))
	for fire in _m.fires:
		for i in int(_m.lamps):
			var dir := Vector2.from_angle(i * 2.4)
			p.place("lamp_floor_lit", _point(fire + dir * 0.17 * sqrt(i)))
	for i in int(_m.niches):
		var x: float = w * ((i + 0.5) / _m.niches - 0.5)
		p.place("lamp_niche_lit", _point(Vector2(x, -d * 0.4)), 0.0, {"side": Vector3.FORWARD})
	for i in int(_m.dust):
		p.place("burial_dust", _point(Vector2.from_angle(i * 2.4) * _rng.randf_range(1.0, 4.0)))
	b.warm_spots = glows.light_spots()
	b.commit()
	glows.commit(_crypt)
	for i in _m.saints.size():
		var a := CutsceneActor.new()
		a.model = "saint_a" if i != 1 else "saint_b"
		a.anim = "pray_kneel"
		a.steps = false
		a.position = _point(_m.saints[i])
		a.position.y = p.world.floor_at(a.position)
		_crypt.add_child(a)
		a.character.mesh_instance.material_override = SaintLook.material(a.model, 0.9)
		a.face(o)
		a.character.anim.seek(i * 0.37, true)
		_monks.append(a)
	for side in [-1, 1]:
		var light := OmniLight3D.new()
		light.position = o + Vector3(side * _m.ring * 0.55, 0.6, 0.55)
		light.light_color = Color(1.0, 0.48, 0.2)
		light.light_energy = 0.86 if side > 0 else 0.31
		light.omni_range = 3.7
		_crypt.add_child(light)


func _point(v: Vector2) -> Vector3:
	return _m.origin + Vector3(v.x, 0, v.y)


func _update_saint(delta: float) -> void:
	_saint_wait -= delta
	if _saint_wait > 0.0 or _starting:
		return
	_saint_wait = _rng.randf_range(_m.twitch.x, _m.twitch.y)
	var sk := _monks[_rng.randi() % _monks.size()].character.skeleton
	var head := sk.find_bone("Head")
	var pose := sk.get_bone_global_pose(head)
	var to_cam := sk.global_basis.inverse() * (camera.global_position - sk.global_position)
	var yaw := clampf(atan2(to_cam.x, to_cam.z), -0.84, 0.84)
	pose.basis = pose.basis.rotated(Vector3.UP, yaw)
	var twitch := func(t: float) -> void:
		if is_instance_valid(sk):
			sk.set_bone_global_pose_override(head, pose, t, true)
	var tw := create_tween()
	tw.tween_method(twitch, 0.0, 1.0, 0.08)
	tw.tween_interval(0.72)
	tw.tween_method(twitch, 1.0, 0.0, 0.52)


# ─── Экран ───────────────────────────────────────────────────────────────────

func _build_ui() -> void:
	_layer = CanvasLayer.new()
	_layer.layer = 9
	add_child(_layer)
	# Лёгкая виньетка снизу не нужна: пункты с обводкой читаются на тёмной сцене
	_title = Label.new()
	_title.text = UIFonts.GAME_TITLE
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
	UIFonts.add_subtitle(_title)
	_list = MenuList.new()
	_list.left = 24.0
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


func show_ui() -> void:
	if _ui_on:
		return
	_ui_on = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_title.modulate.a = 1.0
	_list.modulate.a = 1.0
	_list.visible = true
	AudioManager.set_layer("menu", "prayer_choir", 4.0)
	if not GameState.clicked_once:
		var hint := Label.new()
		hint.text = "кликни — звук"
		hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		hint.position = Vector2(0, 218)
		hint.size = Vector2(320, 14)
		hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hint.add_theme_constant_override("outline_size", 2)
		_layer.add_child(hint)
		_level.get_node("ClickToStart").started.connect(hint.queue_free, CONNECT_ONE_SHOT)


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
	_crypt.queue_free()
	start_requested.emit()
	camera.queue_free()
	camera = null
	if not instant:
		await get_tree().process_frame
		var tw2 := create_tween()
		tw2.tween_property(_black, "color:a", 0.0, 0.6)
		await tw2.finished
	queue_free()
