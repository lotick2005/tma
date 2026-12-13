extends SceneTree
## Полировка демо 8, п. 4 — святые идут на брошенный кувшин вне поля зрения (CLAUDE.md §4: услышал — идёт на звук).
## Для каждого святого (три из SAINTS и первый — уже после своей катсцены, бродит): остальные святые выключены, герой
## далеко и не шумит; кувшин (jug_small) падает с 1,4 м и разбивается за углом — точка на навмеше в 6–10 м по прямой,
## без прямой видимости от головы святого, но в пределах слуха (за стеной — шум × WALL_FACTOR); из таких — та, путь
## до которой ближе к 9 м (не длиннее 13 м). Святой должен дойти до места (≤ 2 м по горизонтали) за 12 с.
## Ещё: узкие проходы навмеша — точки навмеша, где между препятствиями (стены, коробки предметов) меньше 0,7 м.
## Запуск: <godot> --headless --path . -s tools/tests/noise_investigate.gd
## С кадрами (нужно окно): xvfb-run -a <godot> --path . -s tools/tests/noise_investigate.gd -- --shots <папка>

const QaDark := preload("res://tools/tests/qa_dark.gd")
const S := preload("res://data/stealth.gd")
const LIMIT := 12.0
const REACH := 2.0

var _lvl: Node3D
var _shots := ""
var _noises := []


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var i := args.find("--shots")
	if i >= 0 and i + 1 < args.size():
		_shots = args[i + 1]
	_run()


func _frames(n: int) -> void:
	for i in n:
		await physics_frame


func _run() -> void:
	await process_frame
	root.get_node("/root/GameState").intro_done = true
	_lvl = (load("res://scenes/levels/level_1_western_street.tscn") as PackedScene).instantiate()
	root.add_child(_lvl)
	await _frames(10)
	paused = false
	for c in get_nodes_in_group("click_to_start"):
		c.queue_free()
	# Первый святой — как после катсцены: бродит
	_lvl.set("_first_scene", true)
	_lvl.call("_place_first_saint")
	var player: Node3D = _lvl.get_node("Player")
	player.process_mode = Node.PROCESS_MODE_DISABLED
	player.global_position = _lvl.map_point(Vector2(-20.0, -30.0)) + Vector3.UP * 0.1
	await _frames(30)
	var qa: Variant = null
	if _shots != "":
		qa = QaDark.new(self, _lvl, _shots)
		qa.hide_saints = false
		await qa.setup()
	var saints: Array = _lvl.get("_saints")
	root.get_node("/root/NoiseSystem").noise.connect(func(pos: Vector3, radius: float, source: String, _m: Object) -> void:
		_noises.append("%s %.0f м у %s" % [source, radius, _cell(pos)]))
	var map := _lvl.get_world_3d().navigation_map
	var rows := PackedStringArray()
	var ok := 0
	for si in saints.size():
		var sn = saints[si]
		for o in saints:
			o.process_mode = Node.PROCESS_MODE_DISABLED if o != sn else Node.PROCESS_MODE_INHERIT
		await _frames(20)
		# Откуда: где стоит, а если оттуда за углом в 6–10 м слышной точки нет — с точек его патруля
		var spot: Dictionary = _pick_spot(sn, map)
		for pp: Vector3 in sn.patrol:
			if not spot.is_empty():
				break
			sn.global_position = NavigationServer3D.map_get_closest_point(map, pp)
			await _frames(5)
			spot = _pick_spot(sn, map)
		var from: Vector3 = sn.global_position
		if spot.is_empty():
			rows.append("| %s | %s | — | — | — | нет точки за углом | — | — |" % [sn.name, _cell(from)])
			continue
		var at: Vector3 = spot.at
		# Герой (выключен, не шумит) — в 3 м от кувшина с дальней от святого стороны: предметы дальше FREEZE_DISTANCE
		# от героя заморожены
		var away: Vector3 = at - sn.global_position
		away.y = 0.0
		player.global_position = NavigationServer3D.map_get_closest_point(map, at + away.normalized() * 3.0) + Vector3.UP * 0.1
		var phys = _lvl.get_node("PhysProps")
		var jug = phys.spawn("jug_small", at + Vector3.UP * 1.4, 0.0, false)
		# Как брошенный: без «тишины после появления» (SPAWN_QUIET)
		jug.launch(Vector3.DOWN * 1.0, Vector3(2.0, 0.0, 1.0))
		var t := 0.0
		var heard := -1.0
		var reached := -1.0
		var min_d := INF
		var states := []
		var last := ""
		var shot_done := false
		while t < LIMIT + 4.0:
			await physics_frame
			t += 1.0 / Engine.physics_ticks_per_second
			var st: String = sn.state_name()
			if st != last:
				states.append("%s@%.1f" % [st, t])
				last = st
			if heard < 0.0 and st != "WANDER" and st != "PRAY":
				heard = t
			var d: float = Vector2(sn.global_position.x - at.x, sn.global_position.z - at.z).length()
			min_d = minf(min_d, d)
			if reached < 0.0 and d <= REACH:
				reached = t
				if qa and not shot_done:
					shot_done = true
					await qa.shot_at(sn.global_position + Vector3.UP * 0.9, 2.6, "шум: %s дошёл до кувшина за %.1f с" % [sn.name, t])
			if reached >= 0.0 and t > reached + 0.5:
				break
		if qa and not shot_done:
			await qa.shot_at(sn.global_position + Vector3.UP * 0.9, 2.6, "шум: %s НЕ дошёл (%.1f м)" % [sn.name, min_d])
		print("  %s: шум — %s" % [sn.name, ", ".join(_noises)])
		_noises.clear()
		var good := reached >= 0.0 and reached <= LIMIT
		ok += 1 if good else 0
		rows.append("| %s | %s | %s | %.1f | %.1f | %s | %s | %.1f | %s |" % [sn.name, _cell(from), _cell(at), spot.straight, spot.path,
			"да, %.1f с" % heard if heard >= 0.0 else "нет", "%.1f с" % reached if reached >= 0.0 else "НЕ ДОШЁЛ", min_d,
			" → ".join(states)])
		# Назад, на своё место (следующему не мешает)
		sn.reset()
	print("── Шум за углом: святой идёт на звук (≤ %.0f м за %.0f с) ──" % [REACH, LIMIT])
	print("| святой | откуда | кувшин | по прямой, м | по пути, м | услышал | дошёл | ближе всего, м | состояния |")
	print("|---|---|---|---|---|---|---|---|---|")
	print("\n".join(rows))
	print("ТЕСТ ШУМА: дошли %d из %d" % [ok, saints.size()])
	var failures := await _unreachable(saints, map)
	_narrow(map)
	quit(int(ok != saints.size() or failures != 0))


## Точка для кувшина: на навмеше, 6–10 м по прямой от святого, не видно от его головы (стена между ними), слышно
## (разбитый кувшин, с учётом стены), путь по навмешу есть. Из таких — путь ближе всего к 9 м.
func _pick_spot(sn, map: RID) -> Dictionary:
	var ear: Vector3 = sn.head_point()
	var space := _lvl.get_world_3d().direct_space_state
	var radius: float = float(S.KINDS.jug_small.break_radius) * float(sn.object_hearing if sn.hold_ground else sn.hearing)
	var best := {}
	var best_k := INF
	for ring in range(12, 21):
		var r := ring * 0.5
		for i in 32:
			var a := TAU * i / 32.0
			var q := NavigationServer3D.map_get_closest_point(map, sn.global_position + Vector3(cos(a), 0.0, sin(a)) * r)
			var straight := Vector2(q.x - ear.x, q.z - ear.z).length()
			if straight < 6.0 or straight > 10.0 or absf(q.y - sn.global_position.y) > 2.5:
				continue
			var los := PhysicsRayQueryParameters3D.create(ear, q + Vector3.UP * 0.5, 1)
			if space.intersect_ray(los).is_empty():
				continue
			if not sn.call("_hears", q, radius):
				continue
			var path := NavigationServer3D.map_get_path(map, sn.global_position, q, true)
			if path.is_empty() or (path[path.size() - 1] as Vector3).distance_to(q) > 0.3:
				continue
			var plen := 0.0
			for k in path.size() - 1:
				plen += path[k].distance_to(path[k + 1])
			# «За углом»: путь не длиннее 13 м (не через полквартала)
			if plen > 13.0:
				continue
			var key := absf(plen - 9.0)
			if key < best_k:
				best_k = key
				best = {"at": q, "straight": straight, "path": plen}
	return best


## Недостижимая точка шума: стук внутри закрытого дома (клетка «%» карты) в 4–7 м от святого, ближайшая точка
## навмеша — не дальше 3 м от шума. Святой должен дойти до неё (≤ 1 м) и стоять, глядя на шум, 4–6 с, потом искать.
func _unreachable(saints: Array, map: RID) -> int:
	var failures := 0
	var q: QuarterBuilder = _lvl.get("_quarter")
	print("── Недостижимый шум (внутри закрытого дома) ──")
	print("| святой | шум | куда пошёл: м от шума | дошёл туда | смотрел на шум, с | состояния |")
	print("|---|---|---|---|---|---|")
	for sn in saints:
		for o in saints:
			o.process_mode = Node.PROCESS_MODE_DISABLED if o != sn else Node.PROCESS_MODE_INHERIT
		sn.reset()
		await _frames(20)
		var ear: Vector3 = sn.head_point()
		var best := Vector3.INF
		var best_c := Vector3.ZERO
		for r in q.h:
			for c in q.w:
				if q.cell(c, r) != "%":
					continue
				var p := Vector3(q.x0 + c + 0.5, q.ground[r] + 0.3, q.z0 + r + 0.5)
				var d := Vector2(p.x - ear.x, p.z - ear.z).length()
				if d < 4.0 or d > 7.0 or not sn.call("_hears", p, 14.0):
					continue
				var cp := NavigationServer3D.map_get_closest_point(map, p)
				if Vector2(cp.x - p.x, cp.z - p.z).length() > 2.5:
					continue
				best = p
				best_c = cp
				break
			if best != Vector3.INF:
				break
		if best == Vector3.INF:
			print("| %s | — | — | — | — | нет закрытого дома рядом |" % sn.name)
			continue
		root.get_node("/root/NoiseSystem").make_noise(best, 14.0, "impact", null)
		var t := 0.0
		var arrived := -1.0
		var search := -1.0
		var states := []
		var last := ""
		while t < 20.0:
			await physics_frame
			t += 1.0 / Engine.physics_ticks_per_second
			var st: String = sn.state_name()
			if st != last:
				states.append("%s@%.1f" % [st, t])
				last = st
			if st == "INVESTIGATE":
				best_c = sn.get("_target")
			var dd: float = Vector2(sn.global_position.x - best_c.x, sn.global_position.z - best_c.z).length()
			if arrived < 0.0 and st == "INVESTIGATE" and dd < 1.0:
				arrived = t
			if search < 0.0 and st == "SEARCH":
				search = t
				break
		if arrived < 0.0 or search < 0.0:
			failures += 1
		print("| %s | %s | %.1f | %s | %s | %s |" % [sn.name, _cell(best), Vector2(best_c.x - best.x, best_c.z - best.z).length(),
			"%.1f с" % arrived if arrived >= 0.0 else "НЕТ", "%.1f" % (search - arrived) if arrived >= 0.0 and search > 0.0 else "—",
			" → ".join(states)])
	return failures


## Узкие места навмеша: по клеткам квартала, точки навмеша через 0,25 м; ширина прохода — лучи на высоте 0,5 и 1,2 м
## в обе стороны по X и по Z (до стен и коробок предметов), меньше 0,7 м по одной из осей — узко.
func _narrow(map: RID) -> void:
	var q: QuarterBuilder = _lvl.get("_quarter")
	var space := _lvl.get_world_3d().direct_space_state
	var found := {}
	var sampled := 0
	for r in q.h:
		for c in q.w:
			for sy in 4:
				for sx in 4:
					var p := Vector3(q.x0 + c + 0.125 + sx * 0.25, 0.0, q.z0 + r + 0.125 + sy * 0.25)
					p.y = q.ground[r] + 0.5
					var n := NavigationServer3D.map_get_closest_point(map, p)
					if Vector2(n.x - p.x, n.z - p.z).length() > 0.05 or absf(n.y - q.ground[r]) > 1.5:
						continue
					sampled += 1
					for axis: Vector3 in [Vector3.RIGHT, Vector3.BACK]:
						var w := INF
						for h: float in [0.5, 1.2]:
							var o := n + Vector3.UP * h
							var d1 := _ray_len(space, o, axis)
							var d2 := _ray_len(space, o, -axis)
							w = minf(w, d1 + d2)
						if w < 1.0:
							var cell := Vector2i(c, r)
							found[cell] = minf(found.get(cell, INF), w)
	var keys := found.keys()
	keys.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return a.y < b.y or (a.y == b.y and a.x < b.x))
	var narrow := PackedStringArray()
	var tight := PackedStringArray()
	for k: Vector2i in keys:
		var line := "(%d, %d) %.2f м%s" % [k.x, k.y, found[k], _what_near(q, k)]
		(narrow if found[k] < 0.7 else tight).append(line)
	print("── Навмеш: %d точек проверено. Уже 0,7 м между препятствиями: %d клеток ──" % [sampled, narrow.size()])
	for line in narrow:
		print("  " + line)
	print("── От 0,7 до 1 м (проходимо, тесно): %d клеток ──" % tight.size())
	for line in tight:
		print("  " + line)


func _ray_len(space: PhysicsDirectSpaceState3D, o: Vector3, dir: Vector3) -> float:
	var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(o, o + dir * 1.0, 1))
	return 1.0 if hit.is_empty() else o.distance_to(hit.position)


## Что из предметов рядом с клеткой (с коробкой коллизии): «— у сундука» и т. п.
func _what_near(q: QuarterBuilder, k: Vector2i) -> String:
	var names := {}
	for it: Array in PropRegistry.items():
		var o: Vector3 = (it[1] as Transform3D).origin
		if Vector2(o.x - (q.x0 + k.x + 0.5), o.z - (q.z0 + k.y + 0.5)).length() < 1.2:
			var inf := PropLibrary.info(it[0])
			if inf.get("collide", Vector3.ZERO) != Vector3.ZERO:
				names[it[0]] = true
	return "" if names.is_empty() else " — рядом: " + ", ".join(names.keys())


func _cell(p: Vector3) -> String:
	var q: QuarterBuilder = _lvl.get("_quarter")
	return "(%d, %d)" % [floori(p.x - q.x0), floori(p.z - q.z0)]
