extends SceneTree
## Меню демо — проверочные кадры и замеры (этап «меню демо, старые руки, ключи теряются при смерти»).
## Запуск: xvfb-run -a <godot> --path . -s tools/tests/qa_menu.gd -- [папка]
## Кадры: «Кликни» → меню (3 кадра пролёта, святой в глубине) → выбранный пункт → настройки → «Начать» (первый кадр
## вступления) → пауза → подтверждение выхода → руки в ходьбе и беге (4 кадра) → конец демо → «В главное меню (ПКМ)» →
## меню снова (без «Кликни»). Замеры: сборка уровня, клик → меню, «Начать» → вступление; пальцы относительно кисти.

const LEVEL := "res://scenes/levels/level_1_western_street.tscn"

var _out := "docs/qa/menu"
var _n := 1
var _gs: Node


func _initialize() -> void:
	_run()


func _shot(label: String, wait := 3) -> void:
	for i in wait:
		await process_frame
	await RenderingServer.frame_post_draw
	var path := "%s/%02d" % [_out, _n]
	root.get_viewport().get_texture().get_image().save_png(path + ".png")
	var f := FileAccess.open(path + ".txt", FileAccess.WRITE)
	f.store_string(label)
	f.close()
	print("  кадр %02d: %s" % [_n, label])
	_n += 1


func _secs(t: float) -> void:
	await create_timer(t, true, false, true).timeout


## p — в пикселях экрана игры 320×240 (окно больше — пересчёт в координаты окна).
func _click_at(p: Vector2, button := MOUSE_BUTTON_LEFT) -> void:
	p *= Vector2(root.size) / Vector2(320.0, 240.0)
	var mv := InputEventMouseMotion.new()
	mv.position = p
	mv.global_position = p
	root.push_input(mv)
	await process_frame
	var ev := InputEventMouseButton.new()
	ev.button_index = button
	ev.pressed = true
	ev.position = p
	ev.global_position = p
	root.push_input(ev)
	await process_frame
	var up := ev.duplicate()
	up.pressed = false
	root.push_input(up)
	await process_frame


func _run() -> void:
	await process_frame
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		_out = args[0]
	DirAccess.make_dir_recursive_absolute(_out)
	_gs = root.get_node("/root/GameState")
	root.content_scale_size = Vector2i(320, 240)
	if args.size() > 1 and args[1] == "hands":
		# Только руки: уровень сразу во тьме (без меню), кадры из глаз и крупно сбоку на ходу
		_n = 12
		_gs.intro_done = true
		change_scene_to_file(LEVEL)
		while current_scene == null or not current_scene.is_node_ready():
			await process_frame
		paused = false
		for c in get_nodes_in_group("click_to_start"):
			c.queue_free()
		await _secs(1.0)
		await _hands(current_scene, current_scene.get_node("Player"), true)
		quit()
		return
	var t0 := Time.get_ticks_msec()
	change_scene_to_file(LEVEL)
	while current_scene == null or not current_scene.is_node_ready():
		await process_frame
	var lvl: Node3D = current_scene
	print("ЗАМЕР: сборка уровня до «Кликни» — %d мс" % (Time.get_ticks_msec() - t0))
	await _shot("«Кликни, чтобы начать»", 10)

	# Клик: меню (уровень уже собран — сцена живая сразу, название проступает)
	var cts: Node = lvl.get_node("ClickToStart")
	var t1 := Time.get_ticks_msec()
	var ev := InputEventMouseButton.new()
	ev.button_index = MOUSE_BUTTON_LEFT
	ev.pressed = true
	cts.call("_on_panel_input", ev)
	var menu: Node = lvl.get("_menu")
	await process_frame
	await RenderingServer.frame_post_draw
	print("ЗАМЕР: клик → первый кадр меню — %d мс (название проступает %.1f с, пункты через %.1f с)" % [
		Time.get_ticks_msec() - t1, float(menu.get("_m").title_fade), float(menu.get("_m").items_delay)])
	var list: Node = menu.get("_list")
	while not list.is_visible_in_tree() or list.modulate.a < 0.99:
		await process_frame
	print("ЗАМЕР: клик → пункты меню видны целиком — %d мс" % (Time.get_ticks_msec() - t1))
	for k in 3:
		menu.set("_t", 3.0 + k * 15.0)
		if k == 1:
			# Святой в глубине — сразу, без ожидания
			menu.set("_saint_wait", 0.0)
			await _secs(7.0)
			menu.set("_t", 18.0)
		await _shot("Меню: пролёт камеры, t = %.0f с%s" % [float(menu.get("_t")), " (святой в глубине)" if k == 1 else ""], 4)
	var items: Array = list.get("items")
	await _click_at((items[1] as Label).position + Vector2(160.0, 8.0), MOUSE_BUTTON_MIDDLE)
	await _shot("Меню: наведение на «Настройки» — тёплый цвет и огонёк", 6)
	await _click_at((items[1] as Label).position + Vector2(160.0, 8.0))
	await _shot("Настройки: мышь, громкость, яркость, «Назад»", 4)
	# Яркость: ползунок вправо и обратно (сохраняется в user://settings.cfg)
	var sp: Node = menu.get("_settings")
	var sl: HSlider = (sp.get("_sliders") as Array)[2]
	sl.value = 1.5
	await _shot("Настройки: яркость 1,5", 4)
	sl.value = 1.0
	await _click_at(Vector2(30.0, 220.0), MOUSE_BUTTON_RIGHT)
	await process_frame
	print("ПКМ мимо ползунков — назад: %s" % ("да" if list.is_visible_in_tree() else "нет"))

	# «Начать»: затемнение, день и вступление
	var t2 := Time.get_ticks_msec()
	await _click_at((items[0] as Label).position + Vector2(160.0, 8.0))
	var intro: Node = lvl.get("_intro")
	while int(intro.get("state")) == 0:
		await process_frame
	print("ЗАМЕР: «Начать» → вступление — %d мс (из них затемнение %.1f с)" % [Time.get_ticks_msec() - t2, float(menu.get("_m").fade) if is_instance_valid(menu) else 1.2])
	await _shot("Вступление после «Начать» (день, без второй сборки уровня)", 20)
	await _secs(1.0)
	await _shot("Вступление: затемнение ушло", 2)

	# Пропустить вступление (как клавиша 4) и дождаться управления
	intro.call("skip")
	var cs := root.get_node("/root/Cutscenes")
	while cs.get("playing") or not _gs.intro_done:
		await process_frame
	await _secs(1.5)
	var player: Node3D = lvl.get_node("Player")
	# Пауза
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	await _shot("Пауза: «Продолжить», «Настройки», «В главное меню»", 6)
	var main: Node = cts.get("_main")
	var pitems: Array = main.get("items")
	await _click_at((pitems[2] as Label).position + Vector2(160.0, 8.0))
	await _shot("Пауза: подтверждение «Прогресс потеряется. Выйти?»", 4)
	var cl: Node = cts.get("_confirm_list")
	await _click_at(((cl.get("items") as Array)[1] as Label).position + Vector2(160.0, 8.0))
	await _click_at((pitems[0] as Label).position + Vector2(160.0, 8.0))
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	await _secs(0.5)
	print("«Нет» и «Продолжить» — пауза снята: %s" % ("да" if not paused else "нет"))

	# Руки в ходьбе и беге: светильник в правой, пальцы — поза держится
	await _hands(lvl, player)

	# Конец демо → «В главное меню (ПКМ)»
	var gate: Vector3 = lvl.get("_gate_point")
	player.call("teleport", gate + Vector3(0.0, 0.1, 1.6), 0.0)
	await _secs(0.5)
	lvl.call("_on_exit_body_entered", player)
	var de: Node = null
	for k in 600:
		await _secs(0.1)
		de = lvl.get_node_or_null("DemoEnd")
		if de and de.get("_can_restart"):
			break
	await _shot("Конец демо: «В главное меню (ПКМ)»", 2)
	_gs.keys = 2
	_gs.read_notes.append("test")
	var old := lvl.get_instance_id()
	var rmb := InputEventMouseButton.new()
	rmb.button_index = MOUSE_BUTTON_RIGHT
	rmb.pressed = true
	Input.parse_input_event(rmb)
	while current_scene == null or current_scene.get_instance_id() == old or not current_scene.is_node_ready():
		await process_frame
	lvl = current_scene
	var m2: Node = lvl.get("_menu")
	var l2: Node = m2.get("_list")
	var tr := Time.get_ticks_msec()
	while not l2.is_visible_in_tree() or l2.modulate.a < 0.99:
		await process_frame
	print("ЗАМЕР: после перезагрузки пункты меню видны через %d мс" % (Time.get_ticks_msec() - tr))
	print("После конца демо: меню %s, «Кликни» %s, ключи %d, записки %d, вступление %s" % [
		"открыто" if m2 != null else "НЕТ", "скрыт" if not (lvl.get_node("ClickToStart/StartPanel") as Control).visible else "ПОКАЗАН",
		_gs.keys, _gs.read_notes.size(), "не пройдено" if not _gs.intro_done else "ПРОЙДЕНО"])
	await _shot("Конец демо → главное меню (уровень заново, без «Кликни»)", 4)
	quit()


## Модификатор скелета после рук (ArmIK): записывает кончик указательного относительно кисти — в позе после IK.
class _Probe:
	extends SkeletonModifier3D
	var dev := 0.0
	var ldev := 0.0
	var _ref := Vector3.INF
	var _lref := Vector3.INF

	func _process_modification_with_delta(_d: float) -> void:
		var sk := get_skeleton()
		var r := (sk.get_bone_global_pose(sk.find_bone("RightHand")).affine_inverse() * sk.get_bone_global_pose(sk.find_bone("RightIndexDistal"))).origin
		var l := (sk.get_bone_global_pose(sk.find_bone("LeftHand")).affine_inverse() * sk.get_bone_global_pose(sk.find_bone("LeftIndexDistal"))).origin
		if _ref == Vector3.INF:
			_ref = r
			_lref = l
		dev = maxf(dev, r.distance_to(_ref))
		ldev = maxf(ldev, l.distance_to(_lref))


func _hands(lvl: Node3D, player: Node3D, close := false) -> void:
	_gs.has_lamp = true
	for s in lvl.get("_saints"):
		(s as Node3D).visible = false
		(s as Node).process_mode = Node.PROCESS_MODE_DISABLED
	var q: QuarterBuilder = lvl.get("_quarter")
	var at := Vector3(q.x0 + 20.5, q.ground[150], q.z0 + 150.5)
	player.call("teleport", at + Vector3.UP * 0.1, PI)
	player.call("set_lamp", true, true)
	await _secs(1.0)
	player.call("set_look", PI, -0.35)
	var sk: Skeleton3D = player.get_node("Body").get("skeleton")
	var probe := _Probe.new()
	sk.add_child(probe)
	for mode in ["walk", "run"]:
		Input.action_press("move_forward")
		if mode == "run":
			Input.action_press("run")
		for k in 2:
			for f in 40:
				await process_frame
			await _shot("Руки: %s, кадр %d (светильник в правой)" % ["ходьба" if mode == "walk" else "бег", k + 1], 1)
		Input.action_release("move_forward")
		Input.action_release("run")
		await _secs(0.6)
	if close:
		await _closeups(player)
	print("ПАЛЬЦЫ: кончик указательного относительно кисти за ходьбу и бег сдвигался не больше %.4f м (правая), %.4f м (левая)" % [probe.dev, probe.ldev])


## Кисть со светильником крупно (камера сбоку и снизу, на ходу): ничего не проходит сквозь глину.
func _closeups(player: Node3D) -> void:
	var lamp: Node3D = player.get_node("Body/OilLamp")
	var cam := Camera3D.new()
	cam.near = 0.01
	cam.fov = 40.0
	cam.cull_mask = 0xFFFFF
	player.get_parent().add_child(cam)
	var lt := OmniLight3D.new()
	lt.light_energy = 0.8
	lt.omni_range = 1.5
	cam.add_child(lt)
	Input.action_press("move_forward")
	for mode in ["walk", "run"]:
		if mode == "run":
			Input.action_press("run")
		await _secs(1.2)
		for off: Vector3 in [Vector3(0.32, 0.02, 0.0), Vector3(-0.3, 0.05, 0.05), Vector3(0.05, -0.3, 0.12)]:
			for k in 2:
				await _secs(0.17)
				var c := lamp.global_position + player.global_basis * off
				cam.global_position = c
				cam.look_at(lamp.global_position + Vector3.DOWN * 0.03, Vector3.UP if absf(off.y) < 0.2 else -player.global_basis.z)
				cam.current = true
				await _shot("Кисть со светильником крупно (%s, %s)" % ["ходьба" if mode == "walk" else "бег",
					"справа" if off.x > 0.2 else ("слева" if off.x < -0.2 else "снизу")], 1)
	Input.action_release("move_forward")
	Input.action_release("run")
	cam.current = false
	(player.get_node("Head/Camera3D") as Camera3D).current = true
