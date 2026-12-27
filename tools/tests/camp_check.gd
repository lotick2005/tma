extends "res://tools/tests/breakout_check.gd"
## Уровень 2, лагерь (этап 8; scripts/level_2_camp.gd, camp_opening.gd, camp_people.gd, camp_use.gd).
## Запуск: <godot> --headless --path . --fixed-fps 60 -s tools/tests/camp_check.gd
##  start — начало целиком: чернота, холм, катсцена, удары молотка, святые ушли; вопрос сотнику — один, последние слова, умер;
##  route — катсцена пропущена (зажать E): то же состояние; навмеш до каждого места, бот ногами обходит лагерь: ворота,
##          харчевня, лупанар, лечебница, штаб, плац, казарма, конюшня, купальня, вышка по лестнице;
##  work  — заняты делом: одеяла, мытьё, тащат за щиколотки (клип играет, а не стоит на первом кадре; тело — под руками);
##  notes — каждую записку и надпись можно прочитать, в каждое укрытие залезть и вылезти;
##  catch — тащат тело, слышат бег, поймали — очнулся у чекпойнта; в лупанар не заходят и погоню у порога бросают;
##  horn  — у ворот не пройти (схватили), рог, тишина, строй за пустой обувью, ворота свободны, конец уровня, чернота, титр;
##  place — предметы и тела стоят как надо (visible_check по видимой модели), всё через расстановщик.
## ONLY=start|route|work|notes|catch|horn|place — одна часть. Итог — «ЛАГЕРЬ: ошибок N» (должно быть 0).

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
	for part: String in ["start", "route", "work", "notes", "catch", "horn", "place"]:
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


func _part_route() -> void:
	_check(await _skip(), "пропуск доводит до конца")
	await _frames(3)
	_state()
	_calm()
	# Навмеш до каждого места
	var map: RID = _lvl.get_world_3d().navigation_map
	var from: Vector3 = _lvl.on_ground(C.OPENING.lookout)
	var goals := {"ворота": Vector3(37.1, 0.0, -0.2)}
	for e: Array in C.CHECKPOINTS:
		goals[e[0]] = _lvl.on_ground(Vector2(e[1], e[2]))
	for list: Array in [C.OPENING.patrol_hammer, C.OPENING.patrol_hold, C.DRAGGER.path, C.DRAGGER.patrol, C.WALKERS[0][1], C.WALKERS[1][1], C.TUCKER[1]]:
		for p: Vector2 in list:
			goals["точка %s" % p] = _lvl.on_ground(p)
	for e: Array in C.MUSTER.slots:
		goals["строй %s" % [e]] = _lvl.rank_point(e[0], e[1]) + Vector3(0.0, 0.0, 0.34)
	for g: String in goals:
		var path := NavigationServer3D.map_get_path(map, from, goals[g], true)
		var miss := INF if path.is_empty() else Vector2(path[-1].x - goals[g].x, path[-1].z - goals[g].z).length()
		if miss > 0.6:
			_check(false, "не дойти: %s (не хватает %.2f м)" % [g, miss])
	print("  навмеш: проверено мест %d" % goals.size())
	# Ногами
	var f: Vector3 = -_op.man.global_basis.z
	_pl.crouch(false)
	_check(await _walk(_op.man.global_position + f * 1.7), "дошёл до креста")
	for e: Array in [["улица за воротами", 14.6, -22.0, "camp_street"], ["харчевня", 15.6, -17.0], ["задняя дверь харчевни", 13.2, -12.4],
			["задворки", 24.0, -12.2], ["лечебница", 28.2, -18.6], ["стол лекаря", 31.6, -15.4], ["плац", 31.0, -22.3, "camp_plaza"],
			["штаб", 41.4, -15.6], ["комната с приказами", 45.6, -18.2], ["конюшня", 44.6, -30.4], ["перед помостом", 35.4, -33.5],
			["казарма, первая", 14.1, -35.2], ["казарма, третья", 23.2, -35.2], ["двор", 35.2, -13.4, "camp_yard"], ["отхожее место", 27.4, -9.2],
			["купальня", 18.0, -11.4], ["в воде", 20.6, -7.0]]:
		_check(await _walk(_lvl.on_ground(Vector2(e[1], e[2]))), "дошёл: %s" % e[0])
		if e.size() > 3:
			_check(_gs.current_checkpoint == e[3], "чекпойнт: %s" % _gs.current_checkpoint)
	_check(_pl.global_position.y < -0.7, "стоит на дне: %.2f" % _pl.global_position.y)
	_check(await _walk(_lvl.on_ground(Vector2(9.0, -12.0))), "вышел из воды, пролом в частоколе")
	# В лупанар навмеша нет: туда — ногами напрямик
	_pl.teleport(Vector3(19.08, 0.05, -21.0), PI, 0.0)
	_press("move_forward", true)
	await _frames(100)
	_release()
	_check(_pl.global_position.z > -18.6 and _pl.sanctuary, "вошёл в лупанар: %s" % _pl.global_position)
	# Вышка
	var lad: Dictionary = _lvl._tower
	_pl.teleport(lad.foot + lad.n * 1.5 + Vector3.UP * 0.05, PI * 0.5, 0.2)
	_press("move_forward", true)
	for i in 480:
		await physics_frame
		if _pl.is_on_floor() and _pl.global_position.y > float(lad.top) - 0.1:
			break
	_release()
	_check(_pl.global_position.y > float(lad.top) - 0.1, "забрался на вышку: %.2f" % _pl.global_position.y)
	_check(_lvl._fog_k > 0.95, "с вышки видно далеко: %.2f" % _lvl._fog_k)


## Святые не мешают: стоят и не слышат.
func _calm() -> void:
	for sn in _lvl.saints():
		sn.process_mode = Node.PROCESS_MODE_DISABLED
		sn.collision_layer = 0
	_lvl.people._drag_started = true


## Кто чем занят: одеяла поправляет стоя на коленях, тело моет перед собой, тащит — держа за щиколотки.
func _part_work() -> void:
	_check(await _skip(), "начало пропущено")
	_gs.god_mode = true
	var pp = _lvl.people
	var tk = pp.saints[4]
	var longest := 0.0
	for i in 60 * 14:
		await physics_frame
		if tk.character.current == tk.pause_anim:
			longest = maxf(longest, tk.character.anim.current_animation_position)
	_check(longest > 2.0, "поправляет одеяло: клип идёт, а не начинается заново (%.1f с)" % longest)
	var w: Array = C.WASHED
	var there := false
	for b: Array in _lvl.placer().bodies:
		there = there or Vector2(b[0].origin.x - w[2], b[0].origin.z - w[3]).length() < 0.3
	_check(there, "тело у купальни лежит")
	var to: Vector3 = Vector3(w[2], 0.0, w[3]) - pp.saints[5].global_position
	to.y = 0.0
	_check(to.length() < 0.9 and (-pp.saints[5].global_basis.z).dot(to.normalized()) > 0.85, "моет то, что перед ним: %.2f м" % to.length())
	pp._start_drag()
	await _frames(150)
	var gap: float = (pp._load.global_transform * (pp._load.get_meta("feet") as Vector3)).distance_to(pp.dragger.body.grip_point())
	_check(gap < 0.25, "тащит за щиколотки: от кистей %.2f м" % gap)


func _part_notes() -> void:
	_check(await _skip(), "начало пропущено")
	_calm()
	_gs.god_mode = false
	var notes = _lvl._notes
	var n := 0
	for it: Array in notes._items:
		var at: Vector3 = (it[1] as Node3D).global_position
		var ok := false
		# Подойти с любой стороны: хоть откуда-то, где можно встать, записка читается
		for k in 16:
			var a := TAU * k / 16.0
			for r: float in [1.0, 1.4]:
				var stand := at + Vector3(cos(a), 0.0, sin(a)) * r
				var c := NavigationServer3D.map_get_closest_point(_lvl.get_world_3d().navigation_map, Vector3(stand.x, 0.0, stand.z))
				var free: bool = Vector2(c.x - stand.x, c.z - stand.z).length() < 0.2 or it[0] in ["l2_girls", "l2_rampart"]
				var eye := Vector3(stand.x, maxf(at.y - 1.0, 0.0) + 1.6, stand.z)
				if free and notes.readable(eye, (at + Vector3.UP * 0.04 - eye).normalized(), [_pl.get_rid()]).get("id", "") == it[0]:
					ok = true
		n += 1
		_check(ok, "читается: %s у %s" % [it[0], at.snapped(Vector3.ONE * 0.1)])
	_check(n == C.NOTES.size() + 2, "записок и надписей: %d" % n)
	for i in C.NOOKS.size():
		var e: Array = C.NOOKS[i]
		var look: Vector3 = e[2]
		var found := false
		for k in 24:
			var a := TAU * k / 24.0
			for r: float in [1.1, 1.5]:
				var stand := look + Vector3(cos(a), 0.0, sin(a)) * r
				var c := NavigationServer3D.map_get_closest_point(_lvl.get_world_3d().navigation_map, Vector3(stand.x, 0.0, stand.z))
				if found or Vector2(c.x - stand.x, c.z - stand.z).length() > 0.15:
					continue
				_pl.teleport(Vector3(stand.x, 0.05, stand.z), 0.0, 0.0)
				var ang: Vector2 = _pl.look_at_angles(look)
				_pl.set_look(ang.x, ang.y)
				await _frames(2)
				var t: Array = _lvl.use._target()
				if t.size() > 2 and t[2] == i:
					found = true
		_check(found, "%s у %s" % [e[1], look])
		if found:
			var before: Vector3 = _pl.global_position
			_lvl.use._enter(i)
			await _frames(4)
			var hid: bool = _pl.nook != "" and _pl.concealed_from(Vector3.ZERO)
			_check(_lvl.use._target()[0] == "exit", "вылезти")
			_lvl.use.leave()
			await _frames(4)
			_check(hid and _pl.nook == "" and _pl.global_position.distance_to(before) < 0.4, "спрятался и вылез")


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
	var people = _lvl.people
	_pl.teleport(_lvl.on_ground(Vector2(14.6, -22.0)) + Vector3.UP * 0.05, -PI * 0.5)
	_pl.crouch(false)
	await _frames(60 * 3)
	var dr = _lvl.dragger()
	_check(dr.visible and dr.global_position.distance_to(people._load.global_position) < 2.2, "тащит тело: %.1f м до тела" % dr.global_position.distance_to(people._load.global_position))
	var from: Vector3 = people._load.global_position
	await _frames(60 * 6)
	_check(people._load.global_position.distance_to(from) > 2.0, "тело едет: %.1f м за 6 с" % people._load.global_position.distance_to(from))
	# Бег рядом слышат
	for sn in _lvl.saints():
		if sn != people.saints[3]:
			sn.process_mode = Node.PROCESS_MODE_DISABLED
	var sn = people.saints[3]
	_check(sn.state_name() == "WANDER", "ходит: %s" % sn.state_name())
	_gs.current_checkpoint = ""
	_pl.teleport(_lvl.on_ground(Vector2(31.0, -22.3)) + Vector3.UP * 0.05, 0.0)
	await _frames(20)
	_check(_gs.current_checkpoint == "camp_plaza", "чекпойнт: %s" % _gs.current_checkpoint)
	var at: Vector3 = _lvl.on_ground(Vector2(40.0, -24.4))
	sn.global_position = at
	_pl.teleport(at + Vector3(-3.4, 0.1, 0.0), -PI * 0.5)
	root.get_node("/root/NoiseSystem").make_noise(_pl.global_position, 10.0, "тест", _pl)
	_check(sn.state_name() != "WANDER", "услышал: %s" % sn.state_name())
	_check(await _busy(12.0), "дошёл и схватил")
	await _wake()
	_check(_pl.global_position.distance_to(_gs.checkpoint_position) < 0.6, "очнулся у чекпойнта %s" % _gs.current_checkpoint)
	_check(sn.state_name() == "WANDER" and sn.global_position.distance_to(_pl.global_position) > 3.0, "святой на месте: %s" % sn.state_name())
	_check(_lvl._phys.bodies.size() == _lvl._phys_spawns.size(), "что кидают — на местах: %d" % _lvl._phys.bodies.size())
	_check(_op.man != null and _op.done and not _op.active, "сцена с крестом не повторяется")
	# Лупанар: гонится — и бросает у порога
	sn.global_position = Vector3(19.1, 0.05, -22.6)
	_pl.teleport(Vector3(19.1, 0.05, -18.4), 0.0)
	_pl.crouch(false)
	await _frames(4)
	_check(_pl.sanctuary, "герой в лупанаре")
	sn._target = _pl.global_position
	sn._enter(5)
	var near := 99.0
	for i in 60 * 14:
		await physics_frame
		near = minf(near, sn.global_position.distance_to(_pl.global_position))
	_check(not _aw.busy and near > 1.2, "не вошёл: ближе %.1f м не подошёл" % near)
	_check(sn.state_name() != "CHASE", "погоню бросил: %s" % sn.state_name())


func _busy(sec: float) -> bool:
	for i in int(60.0 * sec):
		await physics_frame
		if _aw.busy:
			return true
	return false


func _part_horn() -> void:
	_check(await _skip(), "начало пропущено")
	var people = _lvl.people
	for sn in people.saints:
		if not sn in people.crowd:
			sn.set_physics_process(false)
	# Мимо толпы не пройти: идёт прямо в проём — хватают
	_gs.current_checkpoint = ""
	_pl.teleport(_lvl.on_ground(Vector2(35.2, -13.4)) + Vector3.UP * 0.05, PI)
	await _frames(20)
	for x: float in [35.75, 36.6, 37.6, 38.45]:
		_pl.teleport(Vector3(x, 0.05, -5.0), PI)
		_pl.crouch(true)
		_look(Vector3(x, 1.2, 4.0))
		_press("move_forward", true)
		var got := await _busy(9.0)
		_release()
		_check(got and _pl.global_position.z < 0.8, "x %.1f: не пройти (z %.1f)" % [x, _pl.global_position.z])
		if got:
			await _wake()
	# Рог
	for sn in people.saints:
		sn.set_physics_process(true)
	var h: Vector3 = C.MUSTER.horn
	_pl.teleport(Vector3(h.x + 0.2, h.y + 0.05, h.z + 1.4), 0.0, -0.3)
	await _frames(20)
	_check(_lvl.use._target().size() > 0 and _lvl.use._target()[0] == "horn", "рог в прицеле")
	_check(_pl.hands().interact_hook.call(), "ПКМ — трубить")
	await _frames(30)
	_check(_pl.locked and _lvl.use.blowing, "трубит")
	for i in 60 * 14:
		await physics_frame
		if not _lvl.use.blowing:
			break
	await _frames(4)
	_check(not _pl.locked and people.mustered and _gs.current_checkpoint == "camp_muster", "протрубил, чекпойнт: %s" % _gs.current_checkpoint)
	_check(people.saints.all(func(sn) -> bool: return sn._voice_mode == "silent"), "все смолкли")
	var t := 0
	while not people.in_ranks and t < 60 * 75:
		await physics_frame
		t += 1
	var off := 0.0
	for sn in people.saints:
		off = maxf(off, sn.global_position.distance_to(sn._slot))
	_check(people.in_ranks and off < 0.6, "встали в строй за %.0f с, дальше всех от места %.2f м" % [t / 60.0, off])
	_check(not _aw.busy, "героя на помосте не тронули")
	# Поймали после сбора: очнулся у помоста, строй стоит
	_pl.teleport(people.saints[0].global_position + Vector3(0.0, 0.05, 0.7), 0.0)
	_check(await _busy(3.0), "задел стоящего — схватил")
	await _wake()
	_check(_pl.global_position.distance_to(_gs.checkpoint_position) < 0.7 and people.saints.all(func(sn) -> bool: return sn.in_line), "очнулся у помоста, строй на месте")
	# Крадётся к воротам: свободно
	_pl.teleport(_lvl.on_ground(Vector2(36.6, -12.0)) + Vector3.UP * 0.05, PI)
	_pl.crouch(false)
	_check(await _walk(Vector3(37.1, 0.0, -0.3)), "дошёл до проёма")
	_look(Vector3(37.1, 1.4, 6.0))
	_press("move_forward", true)
	for i in 300:
		await physics_frame
		if _lvl.finished:
			break
	_release()
	_check(_lvl.finished, "шагнул к свету — конец уровня")
	for i in 60 * 10:
		await process_frame
		if paused:
			break
	var black: Node = get_first_node_in_group("travel_black")
	_check(black != null and paused, "чернота, титр, пауза (чернота %s, пауза %s)" % [black, paused])
	paused = false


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
