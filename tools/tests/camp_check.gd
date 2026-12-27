extends "res://tools/tests/breakout_check.gd"
## Уровень 2, лагерь (этап 8, часть 2; scripts/level_2_camp.gd, scripts/camp_opening.gd).
## Запуск: <godot> --headless --path . --fixed-fps 60 -s tools/tests/camp_check.gd
##  start — начало целиком: чернота, холм, катсцена, удары молотка, святые ушли; вопрос сотнику — один, последние слова, умер;
##  skip  — катсцена пропущена (зажать E) в черноте: то же состояние; бот проходит от холма до ворот, чернота и титр;
##          по дороге видно ли всё, куда надо попасть: навмеш до каждого места, капсула проходит;
##  catch — поймали: очнулся у чекпойнта, святые на местах, волочёт дальше; лагерь продолжается;
##  place — предметы и тела стоят как надо (visible_check по видимой модели), всё через расстановщик.
## ONLY=start|skip|catch|place — одна часть. Итог — «ЛАГЕРЬ: ошибок N» (должно быть 0).

const C := preload("res://data/level_2_camp.gd")
const VISIBLE := "res://tools/tests/visible_check.gd"

var _op
var _cs


func _run() -> void:
	await process_frame
	_gs = root.get_node("/root/GameState")
	_aw = root.get_node("/root/Awaken")
	_cs = root.get_node("/root/Cutscenes")
	_gs.clicked_once = true
	root.get_node("/root/AudioManager").unlock()
	var only := OS.get_environment("ONLY")
	for part: String in ["start", "skip", "catch", "place"]:
		if only in ["", part]:
			print("── ", part)
			await _camp()
			await call("_part_" + part)
	print("ЛАГЕРЬ: ошибок %d" % _bad)
	quit(1 if _bad else 0)


func _click() -> void:
	var e := InputEventAction.new()
	e.action = "interact"
	e.pressed = true
	Input.parse_input_event(e)
	await _frames(1)
	var u := InputEventAction.new()
	u.action = "interact"
	Input.parse_input_event(u)


## Поймали: дождаться, пока очнётся.
func _wake() -> void:
	for i in 1800:
		await physics_frame
		if not _aw.busy and not _pl.locked:
			return


func _camp() -> void:
	if _lvl:
		_cs.abort()
		_lvl.queue_free()
		await _frames(3)
	paused = false
	var black: Node = get_first_node_in_group("travel_black")
	if black:
		black.queue_free()
		await process_frame
	_gs.reset_run()
	SceneLog.enabled = true
	SceneLog.clear()
	_lvl = (load("res://scenes/levels/level_2_camp.tscn") as PackedScene).instantiate()
	root.add_child(_lvl)
	current_scene = _lvl
	_lvl.get_node("ClickToStart").blocked = true
	SceneLog.enabled = false
	_pl = _lvl.get_node("Player")
	_op = _lvl.opening
	await process_frame
	_lvl.get_node("ClickToStart").blocked = true
	await process_frame
	paused = false


func _opened(limit: int) -> bool:
	for i in limit:
		if _op.done:
			return true
		await physics_frame
	return false


func _skip() -> bool:
	await _frames(40)
	_cs.skip()
	return await _opened(200)


func _part_start() -> void:
	_check(get_first_node_in_group("travel_black") != null, "чернота с первого кадра")
	_check(AudioServer.is_bus_mute(0) or _op.active, "звук — после загрузки")
	var t0 := Engine.get_physics_frames()
	_check(await _opened(60 * 60), "катсцена дошла до конца")
	var sec := (Engine.get_physics_frames() - t0) / 60.0
	_check(sec > 30.0 and sec < 50.0, "вместе с холмом — %.1f с" % sec)
	_check(_op.strikes >= 14, "ударов молотка: %d" % _op.strikes)
	_state()
	var n: int = _op.strikes
	await _frames(60 * 6)
	_check(_op.strikes == n, "больше не бьют")
	for s in [_op.hammerer, _op.holder]:
		_check(s.state_name() == "WANDER" and s.global_position.distance_to(_op.man.global_position) > 1.6,
			"%s ушёл от креста: %s, %.1f м" % [s.name, s.state_name(), s.global_position.distance_to(_op.man.global_position)])
	# Вопрос: издалека — нельзя, вблизи — один
	_check(not _op.can_ask(), "с холма не спросить")
	# Подходит сам и встаёт, как только загорелась подсказка
	var f: Vector3 = -_op.man.global_basis.z
	_pl.crouch(false)
	_pl.teleport(_op.man.global_position + f * 4.6 + Vector3.UP * 0.1, atan2(f.x, f.z), 0.0)
	await _frames(20)
	_check(not _op.can_ask(), "за 4,6 м не спросить")
	_press("move_forward", true)
	for i in 300:
		await physics_frame
		if _op.can_ask():
			break
	_release()
	_check(_op.can_ask(), "у креста можно спросить")
	await _frames(40)
	# Остановился на самой границе, камера откатилась с шага: подсказка ещё видна — ПКМ обязан сработать
	var cam: Vector3 = _pl.eye_camera().global_position
	var head: Vector3 = _op.man.head_point()
	_pl.global_position += f * (float(C.OPENING.ask_range) + 0.1 - Vector2(cam.x - head.x, cam.z - head.z).length())
	await _frames(3)
	_check(not _op.can_ask(), "на границе подсказка уже не просится")
	# Без экрана курсор не захватить — нажатие ПКМ отдаём туда же, куда его отдаёт HeroHands
	_check(_pl.hands().interact_hook.call(), "ПКМ у креста — вопрос")
	await _frames(60)
	_check(_op.asking and _op._list != null and _op._list.items.size() == 3, "три вопроса списком")
	var down := InputEventKey.new()
	down.physical_keycode = KEY_S
	down.keycode = KEY_S
	down.pressed = true
	Input.parse_input_event(down)
	await _frames(4)
	# Отпустить: иначе S («назад») остаётся зажатой, и в следующих частях бот пятится
	var up := down.duplicate()
	up.pressed = false
	Input.parse_input_event(up)
	_check(_op._list.selected == 1, "S — следующий вопрос")
	await _click()
	var seen := {}
	for i in 60 * 25:
		await physics_frame
		seen[_cs._subtitle.text] = true
		if not _op.asking:
			break
	_check(seen.has(C.QUESTIONS[1][1]) and not seen.has(C.QUESTIONS[0][1]) and not seen.has(C.QUESTIONS[2][1]), "ответ — на свой вопрос, один")
	_check(seen.has(C.LAST_WORDS), "последние слова")
	_check(_op.man.dead and not _op.can_ask() and not _pl.locked, "умер, второго вопроса нет, управление у героя")
	_check(_gs.hints_shown.has("ask"), "подсказка «спросить» больше не всплывёт")
	_check(_gs.current_checkpoint == "camp_cross", "чекпойнт: %s" % _gs.current_checkpoint)


## Что должно быть, когда управление вернулось, — и после пропуска тоже.
func _state() -> void:
	_check(not _pl.locked and _pl.nook == "" and _pl.global_position.distance_to(_lvl.on_ground(C.OPENING.lookout)) < 0.5, "герой у гребня, управление его")
	_check(_gs.current_checkpoint == "camp_hill", "чекпойнт: %s" % _gs.current_checkpoint)
	_check(not _gs.lamp_out and _gs.has_lamp, "светильник есть, но не в руке")
	_check(_op._hammer == null, "молоток брошен")
	_check(_op._double == null, "дублёр убран")
	_check(not AudioServer.is_bus_mute(0), "звук включён")
	for bus: String in _op.MUFFLE:
		var b := AudioServer.get_bus_index(bus)
		for e in AudioServer.get_bus_effect_count(b):
			if AudioServer.get_bus_effect(b, e) is AudioEffectLowPassFilter and AudioServer.is_bus_effect_enabled(b, e):
				_check(false, "шина %s осталась глухой" % bus)


func _part_skip() -> void:
	_check(await _skip(), "пропуск доводит до конца")
	await _frames(3)
	_state()
	for sn in _lvl.saints():
		if sn == _lvl.dragger():
			_check(not sn.visible, "волочащий ждёт")
			# Он включится сам, когда герой спустится: пусть стоит — бот бежит и шумит
			sn.set_physics_process(false)
			continue
		sn.process_mode = Node.PROCESS_MODE_DISABLED
		sn.collision_layer = 0
	# Навмеш до каждого места
	var map: RID = _lvl.get_world_3d().navigation_map
	var from: Vector3 = _lvl.on_ground(C.OPENING.lookout)
	var goals := {"ворота": _lvl.exit_point() - Vector3(0, 0, 2.6)}
	for e: Array in C.CHECKPOINTS:
		goals[e[0]] = _lvl.on_ground(Vector2(e[1], e[2]))
	for e: Array in C.WALKERS:
		for p: Vector2 in e[1]:
			goals["обход %s" % p] = _lvl.on_ground(p)
	for list: Array in [C.OPENING.patrol_hammer, C.OPENING.patrol_hold, C.DRAGGER.path, C.DRAGGER.patrol]:
		for p: Vector2 in list:
			goals["точка %s" % p] = _lvl.on_ground(p)
	for e: Array in _lvl._phys_spawns:
		goals["%s %s" % [e[0], e[1]]] = e[1]
	for g: String in goals:
		var path := NavigationServer3D.map_get_path(map, from, goals[g], true)
		var miss := INF if path.is_empty() else Vector2(path[-1].x - goals[g].x, path[-1].z - goals[g].z).length()
		if miss > 0.6:
			_check(false, "не дойти: %s (не хватает %.2f м)" % [g, miss])
	print("  навмеш: проверено мест %d" % goals.size())
	# Ногами: холм → крест → плац → ворота
	var f: Vector3 = -_op.man.global_basis.z
	_pl.crouch(false)
	_check(await _walk(_op.man.global_position + f * 1.7), "дошёл до креста")
	_check(await _walk(_lvl.on_ground(Vector2(C.CHECKPOINTS[0][1], C.CHECKPOINTS[0][2]))), "дошёл до плаца")
	_check(_gs.current_checkpoint == "camp_plaza", "чекпойнт: %s" % _gs.current_checkpoint)
	_check(_lvl._drag_started and _lvl.dragger().visible, "волочащий начал, когда герой спустился")
	_check(await _walk(_lvl.on_ground(Vector2(19.0, -10.6))), "дошёл до купальни")
	_check(await _walk(_lvl.on_ground(Vector2(18.0, -7.0))), "спустился в воду")
	_check(_pl.global_position.y < -0.7, "стоит на дне: %.2f" % _pl.global_position.y)
	_check(await _walk(_lvl.on_ground(Vector2(26.0, -12.0))), "вышел из воды")
	_check(await _walk(_lvl.exit_point() - Vector3(0, 0, 2.6)), "дошёл до ворот")
	_look(_lvl.exit_point() + Vector3.UP * 1.5)
	_press("move_forward", true)
	for i in 240:
		await physics_frame
		if _lvl.finished:
			break
	_release()
	_check(_lvl.finished, "порог ворот — конец уровня")
	await _frames(120)
	for i in 120:
		await process_frame
		if paused:
			break
	var black: Node = get_first_node_in_group("travel_black")
	_check(black != null and paused, "чернота, титр, пауза (чернота %s, пауза %s)" % [black, paused])
	paused = false


## Бот идёт по навмешу шагом. Застрял — false.
func _walk(to: Vector3) -> bool:
	var map: RID = _lvl.get_world_3d().navigation_map
	var path := NavigationServer3D.map_get_path(map, _pl.global_position, to, true)
	if path.is_empty():
		return false
	var i := 0
	var still := 0
	var last: Vector3 = _pl.global_position
	for t in 60 * 60:
		await physics_frame
		var p: Vector3 = _pl.global_position
		while i < path.size() and Vector2(path[i].x - p.x, path[i].z - p.z).length() < 0.35:
			i += 1
		if i >= path.size():
			_release()
			return true
		var a: Vector2 = _pl.look_at_angles(path[i] + Vector3.UP * 1.5)
		_pl.set_look(a.x, 0.0)
		_press("run", true)
		_press("move_forward", true)
		if t % 30 == 29:
			still = still + 1 if p.distance_to(last) < 0.15 else 0
			last = p
			# Плечом об угол (герой шире агента навмеша) — шаг в сторону, как сделал бы игрок
			_press("move_left", still in [1, 2])
			_press("move_right", still in [3, 4])
			if still >= 5:
				print("    застрял: %s по пути к %s" % [p, path[i]])
				_release()
				return false
	_release()
	return false


func _part_catch() -> void:
	_check(await _skip(), "начало пропущено")
	_pl.teleport(_lvl.on_ground(Vector2(8.0, -22.0)) + Vector3.UP * 0.05, -PI * 0.5)
	_pl.crouch(false)
	await _frames(60 * 4)
	var dr = _lvl.dragger()
	_check(dr.visible and dr.global_position.distance_to(_lvl._drag_load.global_position) < 2.2, "тащит тело: %.1f м до тела" % dr.global_position.distance_to(_lvl._drag_load.global_position))
	var from: Vector3 = _lvl._drag_load.global_position
	await _frames(60 * 6)
	_check(_lvl._drag_load.global_position.distance_to(from) > 2.0, "тело едет: %.1f м за 6 с" % _lvl._drag_load.global_position.distance_to(from))
	# Бег рядом слышат
	var sn = _lvl._saints[2]
	var at: Vector3 = _lvl.on_ground(Vector2(40.0, -15.8))
	sn.global_position = at
	_pl.teleport(at + Vector3(-3.4, 0.1, 0.0), -PI * 0.5)
	root.get_node("/root/NoiseSystem").make_noise(_pl.global_position, 10.0, "тест", _pl)
	_check(sn.state_name() != "WANDER", "услышал: %s" % sn.state_name())
	var caught := false
	for i in 60 * 12:
		await physics_frame
		if _aw.busy:
			caught = true
			break
	_check(caught, "дошёл и схватил")
	await _wake()
	_check(_pl.global_position.distance_to(_gs.checkpoint_position) < 0.6, "очнулся у чекпойнта %s" % _gs.current_checkpoint)
	_check(sn.state_name() == "WANDER" and sn.global_position.distance_to(_pl.global_position) > 3.0, "святой на месте: %s" % sn.state_name())
	_check(_lvl._phys.bodies.size() == _lvl._phys_spawns.size(), "что кидают — на местах: %d" % _lvl._phys.bodies.size())
	_check(_op.man != null and _op.done and not _op.active, "сцена с крестом не повторяется")


func _part_place() -> void:
	_cs.skip()
	await _opened(200)
	# Всё, что похоже на предмет, — через расстановщик
	var foreign := 0
	for e: Array in SceneLog.entries:
		if String(e[0]) != "" and not SceneLog.via_placer(e[3]):
			foreign += 1
			print("    мимо расстановщика: ", e[0])
	_check(foreign == 0, "мимо расстановщика: %d" % foreign)
	var nodes := []
	_collect(_lvl, nodes)
	var vc = (load(VISIBLE) as GDScript).new()
	vc.build(_lvl, SceneLog.entries, nodes)
	await _frames(3)
	var r: Dictionary = vc.check_all()
	for s: String in r.bad:
		print("  НАРУШЕНИЕ: " + s)
	_check(r.bad.is_empty() and r.n > 80, "по видимой модели: проверено %d, нарушений %d" % [r.n, r.bad.size()])
	var v: Dictionary = _lvl.placer().verify()
	_check(v.hanging.is_empty() and v.sunk.is_empty(), "висящих %d, утопленных %d" % [v.hanging.size(), v.sunk.size()])
	_check((_lvl.placer().stats.skipped as Array).is_empty(), "пропущено расстановщиком: %s" % [_lvl.placer().stats.skipped])


func _collect(n: Node, acc: Array) -> void:
	if n is MeshInstance3D and String(n.get_meta("placed_by", "")) in ["prop_placer", "physics"] and n.visible and n.is_inside_tree() \
			and n.material_override != null and (n.material_override is ShaderMaterial):
		acc.append(n)
	for c in n.get_children():
		_collect(c, acc)
