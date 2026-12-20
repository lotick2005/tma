extends SceneTree
## Полировка демо 9, п. 1 — куда герой может дойти (по коллизии уровня, капсулой героя).
## Заливка по сетке 0,25 м (узлы выровнены по клеткам карты квартала: середины дверей попадают в узел) от места
## пробуждения по всему, где стоит капсула героя (радиус и рост в приседе — из player.gd; шаг 0,35 м: всё, что ниже
## шага, капсула перешагивает): улицы, дворы, комнаты открытых домов, лестницы, подвалы, крыши. Спуск — до DROP м.
## Физические предметы (RigidBody3D) — препятствия.
## Три заливки: 1) без предметов (только стены и пол); 2) с предметами; 3) с предметами капсулой ширины NARROW.
## Печатает:
##  • недостижимые куски: где капсула стоит и без предметов туда можно дойти, а с предметами — нет (клетки, м²),
##    и предметы, которые их отрезали (kind, клетка); нарочные завалы — D.REACH_EXEMPT;
##  • узкие места < NARROW м на главной дороге, в проёмах дверей открытых домов (±1,2 м) и на пути дверь → лестница
##    (по самому широкому пути: путь идёт через узкое, только если иначе не пройти);
##  • дошёл ли герой до каждой записки (горизонталь ≤ NOTE_REACH), каждого открытого дома, дна подвала, триггера
##    у ворот Антонии.
## Цепочка ключей (уровень 1, KEY_CHAIN): заливки по шагам — 1) всё закрыто: ключ 1, кувшин с ключом 2, лестница
## и место для неё достижимы, крыши, ключ 3 и ворота Антонии — нет (без ключей до площади нельзя); 2) лестница
## поставлена (подъём — второе место старта заливки: верх лестницы): ключ 3 на крыше, низ наружной лестницы и обратный путь
## к колодцу достижимы; 3) решётка открыта — всё остальное (записки, дома, подвал, ворота) и узкие места.
## Запуск: <godot> --headless --path . -s tools/tests/reach_check.gd

const D := preload("res://data/level_1_western_street.gd")
const QB := preload("res://scripts/quarter_builder.gd")
const GRID := 0.25
const DROP := 1.0
const NARROW := 0.8
const NOTE_REACH := 1.5
## Кусок меньше этого (м²) не считается: щель за предметом в углу
const MIN_AREA := 0.5

var _lvl: Node3D
var _space: PhysicsDirectSpaceState3D
var _q: QuarterBuilder
var _radius := 0.35
var _height := 1.4
var _step := 0.35
var _excl: Array[RID] = []
var _ox := 0.0
var _oz := 0.0
var _floor_cache := {}
var _fit_cache := {}
var _shape_r: CapsuleShape3D
var _shape_n: CapsuleShape3D
var _prop_shapes: Array = []


func _initialize() -> void:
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
	var player: CharacterBody3D = _lvl.get_node("Player")
	_radius = player.get("collision_radius")
	_height = player.get("crouch_height")
	_step = player.get("step_height")
	var start: Vector3 = player.global_position
	player.process_mode = Node.PROCESS_MODE_DISABLED
	_excl.append(player.get_rid())
	for sn in _lvl.get("_saints"):
		(sn as CollisionObject3D).collision_layer = 0
	var fs: Variant = _lvl.get("_first_saint")
	if fs:
		(fs as CollisionObject3D).collision_layer = 0
	# Предметы с физикой — замёрзнуть, где стоят (препятствия)
	var phys: Node = _lvl.get("_phys")
	await _frames(60)
	if phys:
		for b in phys.get("bodies"):
			(b as RigidBody3D).freeze = true
	_q = _lvl.get("_quarter")
	_ox = _q.x0
	_oz = _q.z0
	_space = _lvl.get_world_3d().direct_space_state
	_shape_r = _capsule(_radius)
	_shape_n = _capsule(NARROW * 0.5)
	_collect_prop_shapes(_lvl)
	var t0 := Time.get_ticks_msec()
	var bad := 0
	var starts: Array = [start]
	var kc: Node = _lvl.get("_keys")
	if kc:
		var r := await _chain(kc, start)
		bad += int(r[0])
		starts = r[1]
	# 1) без предметов
	_set_props(false, phys)
	await _frames(2)
	_floor_cache.clear()
	var geo := _flood(starts, _shape_r, "g")
	_set_props(true, phys)
	await _frames(2)
	# 2) с предметами
	_floor_cache.clear()
	var full := _flood(starts, _shape_r, "f")
	# 3) широкая капсула
	var wide := _flood(starts, _shape_n, "n")
	print("Заливка: без предметов %d узлов, с предметами %d, шириной %.1f м — %d (%d мс)" % [geo.size(), full.size(),
		NARROW, wide.size(), Time.get_ticks_msec() - t0])
	bad += _unreachable(geo, full)
	bad += _targets(full, wide, start)
	print("ДОСТИЖИМОСТЬ: нарушений %d" % bad)
	quit(1 if bad > 0 else 0)


func _capsule(r: float) -> CapsuleShape3D:
	var c := CapsuleShape3D.new()
	c.radius = r
	c.height = maxf(_height - _step, r * 2.0 + 0.01)
	return c


func _collect_prop_shapes(n: Node) -> void:
	if n is CollisionShape3D and n.has_meta("prop_kind"):
		_prop_shapes.append(n)
	for c in n.get_children():
		_collect_prop_shapes(c)


func _set_props(on: bool, phys: Node) -> void:
	for cs: CollisionShape3D in _prop_shapes:
		cs.disabled = not on
	if phys:
		for b in phys.get("bodies"):
			(b as RigidBody3D).collision_layer = (1 << 2) if on else 0


# ─── Заливка ─────────────────────────────────────────────────────────────────

func _wx(ix: int) -> float:
	return _ox + ix * GRID


func _wz(iz: int) -> float:
	return _oz + iz * GRID


## Пол под точкой (ix, iz), если идти с высоты y: NAN — нет.
func _floor(ix: int, iz: int, y: float) -> float:
	var key := Vector3i(ix, iz, roundi(y * 20.0))
	if _floor_cache.has(key):
		return _floor_cache[key]
	var p := Vector3(_wx(ix), y + _step + 0.1, _wz(iz))
	var q := PhysicsRayQueryParameters3D.create(p, p + Vector3.DOWN * (_step + 0.1 + DROP), 1 | (1 << 2), _excl)
	var hit := _space.intersect_ray(q)
	var res := NAN
	if not hit.is_empty() and (hit.normal as Vector3).y > 0.6:
		res = (hit.position as Vector3).y
	_floor_cache[key] = res
	return res


func _fits(x: float, y: float, z: float, shape: CapsuleShape3D) -> bool:
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = shape
	q.collision_mask = 1 | (1 << 2)
	q.exclude = _excl
	q.transform = Transform3D(Basis(), Vector3(x, y + _step + shape.height * 0.5 + 0.02, z))
	return _space.intersect_shape(q, 1).is_empty()


## {Vector3i(ix, iz, y×20) : y}. starts — откуда (место пробуждения; верх поставленной лестницы).
func _flood(starts: Array, shape: CapsuleShape3D, tag: String) -> Dictionary:
	var seen := {}
	var open := []
	for start: Vector3 in starts:
		var ix0 := roundi((start.x - _ox) / GRID)
		var iz0 := roundi((start.z - _oz) / GRID)
		var y0 := _floor(ix0, iz0, start.y + 0.2)
		if is_nan(y0):
			push_error("нет пола под точкой старта заливки %s" % start)
			continue
		var k0 := Vector3i(ix0, iz0, roundi(y0 * 20.0))
		seen[k0] = y0
		open.append(k0)
	var dirs := [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]
	while not open.is_empty():
		var k: Vector3i = open.pop_back()
		var y: float = seen[k]
		for d: Vector2i in dirs:
			var nx := k.x + d.x
			var nz := k.y + d.y
			var ny := _floor(nx, nz, y)
			if is_nan(ny) or ny - y > _step:
				continue
			var nk := Vector3i(nx, nz, roundi(ny * 20.0))
			if seen.has(nk):
				continue
			var cache: Dictionary = _fit_cache.get_or_add(tag, {})
			var ok: bool
			if cache.has(nk):
				ok = cache[nk]
			else:
				ok = _fits(_wx(nx), ny, _wz(nz), shape)
				cache[nk] = ok
			if not ok:
				continue
			seen[nk] = ny
			open.append(nk)
	return seen


# ─── Цепочка ключей ──────────────────────────────────────────────────────────

## Достижим ли герой до точки (горизонталь ≤ reach, высота ±1,2 м).
func _at(nodes: Dictionary, p: Vector3, reach: float) -> bool:
	_by_xz = {}
	return _nearest(nodes, p, reach) != Vector3i.MAX


func _expect(nodes: Dictionary, what: String, p: Vector3, reach: float, want: bool) -> int:
	var ok := _at(nodes, p, reach) == want
	print("  %s %s%s" % ["ок:" if ok else "НАРУШЕНИЕ:", what, "" if want else " — недостижимо, как и должно"])
	return 0 if ok else 1


## Шаги цепочки: [нарушений, точки старта для итоговой заливки].
func _chain(kc: Node, start: Vector3) -> Array:
	var bad := 0
	var gs := root.get_node("/root/GameState")
	var kd: Dictionary = D.KEY_CHAIN
	var exit_p := Vector3.INF
	var exit: Node3D = _lvl.get_node_or_null("LevelExit")
	if exit:
		exit_p = exit.global_position - Vector3.UP * 1.5
	var k0: Node3D = kc.get("_key_nodes")[0]
	var k2: Node3D = kc.get("_key_nodes")[2]
	var jar_p := Vector3.INF
	for b in _lvl.get("_phys").get("bodies"):
		if b.get("kind") == "jar_marked":
			jar_p = b.global_position
	var lad: Node3D = kc.get("_ladder_node")
	var lad_mid := lad.global_position + lad.global_basis * Vector3(0, 0, -1.9)
	print("── Цепочка 1: всё закрыто")
	var a := _flood([start], _shape_r, "c1")
	# Переулок с голосом на северной улице доступен только после подъёма.
	bad += _expect(a, "пролом во двор", _lvl.cell_point(D.VOICE_HOUSE.escape.x,D.VOICE_HOUSE.escape.y), 0.4, false)
	bad += _expect(a, "дальняя комната с ложем", _lvl._voice.bed, 1.25, false)
	bad += _expect(a, "колодец", _lvl._yard.well.global_position, 1.6, true)
	bad += _expect(a, "рукоять", _lvl._yard.slats.global_position, 1.6, true)
	bad += _expect(a, "сундук", _lvl._yard.chest.global_position, 1.6, true)
	bad += _expect(a, "ключ 1 у тела на рынке", k0.global_position, 1.5, true)
	bad += _expect(a, "кувшин с ключом 2 в кладовой", jar_p, 1.5, true)
	bad += _expect(a, "лестница во дворе", lad_mid, 1.5, true)
	var pp: Vector3 = kc.place_point()
	bad += _expect(a, "место для лестницы у обвала", pp, 1.2, true)
	bad += _expect(a, "ключ 3 на крыше", k2.global_position, 1.5, false)
	if exit_p != Vector3.INF:
		bad += _expect(a, "ворота Антонии (за решёткой)", exit_p, 1.0, false)
	print("── Цепочка 2: лестница поставлена")
	gs.ladder_state = "placed"
	lad.queue_free()
	kc.call("_place_leaning")
	await _frames(2)
	var li: Dictionary = kc.ladder_info()
	var top_p: Vector3 = li.foot - li.n * 0.6
	top_p.y = li.top
	bad += _expect(a, "низ лестницы", li.foot + li.n * 1.6, 0.8, true)
	var b2 := _flood([start, top_p], _shape_r, "c2")
	# При закрытой передней двери добраться до ложа можно только через двор.
	bad += _expect(b2, "пролом во двор", _lvl.cell_point(D.VOICE_HOUSE.escape.x,D.VOICE_HOUSE.escape.y), 0.4, true)
	bad += _expect(b2, "дальняя комната с ложем", _lvl._voice.bed, 1.25, true)
	bad += _expect(b2, "ключ 3 на крыше (по крышам от лестницы)", k2.global_position, 1.5, true)
	var ds: Dictionary = kd.descent
	var back := _flood([_q.cell_center(ds.cell.x, ds.cell.y)], _shape_r, "back")
	# Спуск по лестнице обрабатывает Player._climb (выше допустимого шага сетки).
	bad += _expect(back, "обратно с северной улицы на верх лестницы", top_p, 0.6, true)
	var south := _flood([li.foot + li.n * 1.6], _shape_r, "south")
	bad += _expect(south, "от подножия обратно к колодцу", _lvl._yard.well.global_position, 1.6, true)
	bad += _expect(b2, "низ наружной лестницы (спуск с крыш)", _q.cell_center(ds.cell.x, ds.cell.y), 1.0, true)
	# Молельня и пост «стража у гроба» — до решётки (решётка у самого входа на площадь у ворот Антонии)
	for e: Array in _lvl.get("_note_spots"):
		if e[0] in ["l1_prayer_room", "l1_tomb_guard"]:
			bad += _expect(b2, "записка %s (до решётки)" % e[0], e[1], NOTE_REACH, true)
	if exit_p != Vector3.INF:
		bad += _expect(b2, "ворота Антонии (за решёткой)", exit_p, 1.0, false)
	print("── Цепочка 3: решётка открыта")
	gs.gate_open = true
	kc.call("_open_gate", true)
	await _frames(3)
	_floor_cache.clear()
	_by_xz = {}
	return [bad, [start, top_p]]


# ─── Недостижимые куски ──────────────────────────────────────────────────────

func _unreachable(geo: Dictionary, full: Dictionary) -> int:
	# Узлы, где капсула стоит и с предметами, но с предметами до них не дойти
	var lost := {}
	for k: Vector3i in geo:
		if full.has(k):
			continue
		var cache: Dictionary = _fit_cache.get_or_add("f", {})
		var ok: bool = cache[k] if cache.has(k) else _fits(_wx(k.x), geo[k], _wz(k.y), _shape_r)
		if ok:
			lost[k] = geo[k]
	var comps := []
	var done := {}
	for k: Vector3i in lost:
		if done.has(k):
			continue
		var comp := []
		var st := [k]
		done[k] = true
		while not st.is_empty():
			var c: Vector3i = st.pop_back()
			comp.append(c)
			for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				for dy in range(-7, 8):
					var n := Vector3i(c.x + d.x, c.y + d.y, c.z + dy)
					if lost.has(n) and not done.has(n):
						done[n] = true
						st.append(n)
		comps.append(comp)
	var bad := 0
	var small := 0
	for comp: Array in comps:
		var area := comp.size() * GRID * GRID
		if area < MIN_AREA:
			small += 1
			continue
		var cells := {}
		var lo := Vector2(INF, INF)
		var hi := Vector2(-INF, -INF)
		for k: Vector3i in comp:
			var w := Vector2(_wx(k.x), _wz(k.y))
			lo = Vector2(minf(lo.x, w.x), minf(lo.y, w.y))
			hi = Vector2(maxf(hi.x, w.x), maxf(hi.y, w.y))
			cells[_cell(w)] = true
		if _exempt(cells.keys()):
			print("  нарочный завал (REACH_EXEMPT): %.1f м², клетки %s" % [area, ", ".join(cells.keys().slice(0, 6))])
			continue
		var who := _culprits(lo - Vector2.ONE * 1.5, hi + Vector2.ONE * 1.5, float(lost[comp[0]]))
		print("  НЕДОСТИЖИМО: %.1f м², клетки %s; отрезали: %s" % [area, ", ".join(cells.keys().slice(0, 8)),
			", ".join(who) if not who.is_empty() else "?"])
		bad += 1
	print("Недостижимых кусков: %d (щелей меньше %.1f м² — %d)" % [bad, MIN_AREA, small])
	return bad


func _exempt(cells: Array) -> bool:
	var ex: Array = (D as GDScript).get_script_constant_map().get("REACH_EXEMPT", [])
	for c: String in cells:
		var v := c.trim_prefix("(").trim_suffix(")").split(", ")
		if v.size() != 2:
			return false
		var cc := int(v[0])
		var rr := int(v[1])
		var hit := false
		for r: Array in ex:
			if cc >= r[0] and cc <= r[2] and rr >= r[1] and rr <= r[3]:
				hit = true
		if not hit:
			return false
	return true


func _culprits(lo: Vector2, hi: Vector2, y: float) -> PackedStringArray:
	var out := PackedStringArray()
	for cs: CollisionShape3D in _prop_shapes:
		var p := cs.global_position
		if p.x >= lo.x and p.x <= hi.x and p.z >= lo.y and p.z <= hi.y and absf(p.y - y) < 2.0:
			var s := "%s @%s" % [cs.get_meta("prop_kind"), cs.get_meta("prop_at")]
			if s not in out:
				out.append(s)
	var phys: Node = _lvl.get("_phys")
	if phys:
		for b: RigidBody3D in phys.get("bodies"):
			var p := b.global_position
			if p.x >= lo.x and p.x <= hi.x and p.z >= lo.y and p.z <= hi.y and absf(p.y - y) < 2.0:
				out.append("%s (физ.) @%s" % [b.get("kind"), _cell(Vector2(p.x, p.z))])
	return out


# ─── Цели и узкие места ──────────────────────────────────────────────────────

func _targets(full: Dictionary, wide: Dictionary, start: Vector3) -> int:
	var bad := 0
	var targets := []
	for e: Array in _lvl.get("_note_spots"):
		targets.append(["записка " + e[0], e[1], NOTE_REACH])
	# Открытые дома: клетка комнаты за каждой открытой дверью
	var houses := []
	for r in _q.h:
		for c in _q.w:
			var ch := _q.cell(c, r)
			if ch not in "oxd":
				continue
			for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var ins := _q.cell(c + d.x, r + d.y)
				var out := _q.cell(c - d.x, r - d.y)
				if ins in QB.INDOOR + "," and out in ".+,":
					var p := _q.cell_center(c + d.x * 2, r + d.y * 2)
					if _q.cell(c + d.x * 2, r + d.y * 2) not in QB.INDOOR + ",":
						p = _q.cell_center(c + d.x, r + d.y)
					houses.append([Vector2i(c, r), d, p])
	for h: Array in houses:
		targets.append(["дом за дверью %s" % _cell2(h[0]), h[2], 0.6])
	# Дно подвала с мёртвыми и подвал с миквой
	var cellar := _q.cell_center(15, 161)
	cellar.y -= float(D.QUARTER.basement_depth)
	targets.append(["дно подвала с мёртвыми", cellar, 0.6])
	var exit: Node3D = _lvl.get_node_or_null("LevelExit")
	if exit:
		var ep := exit.global_position
		ep.y -= 1.5
		targets.append(["триггер у ворот Антонии", ep, 1.0])
	for t: Array in targets:
		var k := _nearest(full, t[1], t[2])
		var ok := k != Vector3i.MAX
		print("  %s %s" % ["дошёл:" if ok else "НЕ ДОШЁЛ:", t[0]])
		if not ok:
			bad += 1
	# Узкие места: самый широкий путь от пробуждения к воротам и к каждому дому
	var ns := {}
	var gate := _nearest(full, targets[targets.size() - 1][1], 1.0)
	if gate != Vector3i.MAX:
		for k: Vector3i in _path(full, wide, start, gate):
			if not wide.has(k) and _q.cell(floori(_wx(k.x) - _ox), floori(_wz(k.y) - _oz)) in "+":
				ns[_cell(Vector2(_wx(k.x), _wz(k.y)))] = "главная дорога"
	for h: Array in houses:
		var dest := _nearest(full, h[2], 0.6)
		if dest == Vector3i.MAX:
			continue
		var door: Vector2i = h[0]
		var dpos := _q.cell_center(door.x, door.y)
		var path := _path(full, wide, start, dest)
		# Путь дверь → лестница вниз (подвал), если в доме есть лестница
		var stair := _stair_near(door)
		if stair != Vector2i(-1, -1):
			var sp := _q.cell_center(stair.x, stair.y)
			var sk := _nearest(full, sp, 0.7)
			if sk != Vector3i.MAX:
				path += _path(full, wide, start, sk)
		for k: Vector3i in path:
			if wide.has(k):
				continue
			var w := Vector2(_wx(k.x), _wz(k.y))
			var dd2 := Vector2(dpos.x - w.x, dpos.z - w.y).length()
			var near_door := dd2 <= 1.2 + 0.71 or (dd2 <= 3.0 and _q.cell(floori(w.x - _ox), floori(w.y - _oz)) == ".")
			var inside := _q.cell(floori(w.x - _ox), floori(w.y - _oz)) in QB.INDOOR
			if near_door or (inside and stair != Vector2i(-1, -1)):
				ns[_cell(w)] = "дверь %s" % _cell2(door) + ("" if near_door else " → лестница")
		# Переулок у двери: в каждом поперечном сечении (через 0,25 м) должна пройти широкая капсула
		for dr in range(-3, 4):
			for dc in range(-3, 4):
				var cc := door.x + dc
				var rr := door.y + dr
				if _q.cell(cc, rr) != ".":
					continue
				var wx := 1
				while _q.cell(cc - wx, rr) == "." or _q.cell(cc + wx, rr) == ".":
					wx += 1
					if wx > 4:
						break
				var wz := 1
				while _q.cell(cc, rr - wz) == "." or _q.cell(cc, rr + wz) == ".":
					wz += 1
					if wz > 4:
						break
				var across_x := wx <= wz
				for sub in 4:
					var any_full := false
					var any_wide := false
					for t in range(-12, 13):
						var p := Vector2(_ox + cc + 0.125 + sub * 0.25, _oz + rr + 0.125 + sub * 0.25)
						var ix := roundi((p.x - _ox) / GRID)
						var iz := roundi((p.y - _oz) / GRID)
						if across_x:
							ix = roundi((_ox + cc + 0.5 - _ox) / GRID) + t
						else:
							iz = roundi((_oz + rr + 0.5 - _oz) / GRID) + t
						if _q.cell(floori(_wx(ix) - _ox), floori(_wz(iz) - _oz)) != ".":
							continue
						for k: Vector3i in _near_keys(full, ix, iz, 0):
							any_full = true
							if wide.has(k):
								any_wide = true
					if any_full and not any_wide:
						ns["(%d, %d)" % [cc, rr]] = "переулок у двери %s" % _cell2(door)
	for c: String in ns:
		var v := c.trim_prefix("(").trim_suffix(")").split(", ")
		var at := _q.cell_center(int(v[0]), int(v[1]))
		var who := _culprits(Vector2(at.x - 1.2, at.z - 1.2), Vector2(at.x + 1.2, at.z + 1.2), at.y)
		who.append_array(_hits(at))
		print("  УЗКО (< %.1f м): %s — %s; рядом: %s" % [NARROW, c, ns[c], ", ".join(who) if not who.is_empty() else "стены"])
	bad += ns.size()
	print("Узких мест на главном пути: %d" % ns.size())
	return bad


## Что мешает широкой капсуле в середине клетки (имена узлов / предметов).
func _hits(at: Vector3) -> PackedStringArray:
	var out := PackedStringArray()
	for dx in [-0.25, 0.0, 0.25]:
		for dz in [-0.25, 0.0, 0.25]:
			var y := _floor(roundi((at.x + dx - _ox) / GRID), roundi((at.z + dz - _oz) / GRID), at.y + 0.3)
			if is_nan(y):
				continue
			var q := PhysicsShapeQueryParameters3D.new()
			q.shape = _shape_n
			q.collision_mask = 1 | (1 << 2)
			q.exclude = _excl
			q.transform = Transform3D(Basis(), Vector3(at.x + dx, y + _step + _shape_n.height * 0.5 + 0.02, at.z + dz))
			for r: Dictionary in _space.intersect_shape(q, 8):
				var o: Object = r.collider
				var nm := String(o.get("name")) if o else "?"
				if o is CollisionObject3D:
					var sh: Object = (o as CollisionObject3D).shape_owner_get_owner((o as CollisionObject3D).shape_find_owner(r.shape))
					if sh and sh.has_meta("prop_kind"):
						nm = String(sh.get_meta("prop_kind"))
					elif sh is Node3D:
						nm += "/" + str((sh as Node3D).global_position.snapped(Vector3.ONE * 0.1))
				if nm not in out:
					out.append(nm)
	return out


func _stair_near(door: Vector2i) -> Vector2i:
	for dr in range(-6, 7):
		for dc in range(-7, 8):
			if _q.cell(door.x + dc, door.y + dr) == "\\":
				return Vector2i(door.x + dc, door.y + dr)
	return Vector2i(-1, -1)


func _nearest(nodes: Dictionary, p: Vector3, reach: float) -> Vector3i:
	var best := Vector3i.MAX
	var bd := INF
	var r := ceili(reach / GRID) + 1
	var cx := roundi((p.x - _ox) / GRID)
	var cz := roundi((p.z - _oz) / GRID)
	for k: Vector3i in _near_keys(nodes, cx, cz, r):
		var y: float = nodes[k]
		if absf(y - p.y) > 1.2:
			continue
		var d := Vector2(_wx(k.x) - p.x, _wz(k.y) - p.z).length()
		if d <= reach and d < bd:
			bd = d
			best = k
	return best


var _by_xz := {}


func _near_keys(nodes: Dictionary, cx: int, cz: int, r: int) -> Array:
	if _by_xz.get("_src") != nodes:
		_by_xz = {"_src": nodes}
		for k: Vector3i in nodes:
			var kk := Vector2i(k.x, k.y)
			if not _by_xz.has(kk):
				_by_xz[kk] = []
			(_by_xz[kk] as Array).append(k)
	var out := []
	for dx in range(-r, r + 1):
		for dz in range(-r, r + 1):
			out.append_array(_by_xz.get(Vector2i(cx + dx, cz + dz), []))
	return out


## Самый широкий путь (Дейкстра: шаг по узлу без широкой капсулы стоит 60, с ней — 1).
func _path(full: Dictionary, wide: Dictionary, start: Vector3, goal: Vector3i) -> Array:
	var s := _nearest(full, start, 0.5)
	if s == Vector3i.MAX:
		return []
	var dist := {s: 0.0}
	var prev := {}
	var heap := [[0.0, s]]
	var adj := _adjacency(full)
	while not heap.is_empty():
		var top: Array = _pop(heap)
		var k: Vector3i = top[1]
		if k == goal:
			break
		if top[0] > dist[k]:
			continue
		for n: Vector3i in adj.get(k, []):
			var nd: float = top[0] + (1.0 if wide.has(n) else 60.0)
			if nd < float(dist.get(n, INF)):
				dist[n] = nd
				prev[n] = k
				_push(heap, [nd, n])
	var out := []
	var c := goal
	while prev.has(c):
		out.append(c)
		c = prev[c]
	return out


var _adj_cache := {}


func _adjacency(nodes: Dictionary) -> Dictionary:
	if not _adj_cache.is_empty():
		return _adj_cache
	var by := {}
	for k: Vector3i in nodes:
		var kk := Vector2i(k.x, k.y)
		if not by.has(kk):
			by[kk] = []
		(by[kk] as Array).append(k)
	for k: Vector3i in nodes:
		var y: float = nodes[k]
		var lst := []
		for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			for n: Vector3i in by.get(Vector2i(k.x + d.x, k.y + d.y), []):
				var ny: float = nodes[n]
				if ny - y <= _step + 0.01 and y - ny <= DROP:
					lst.append(n)
		_adj_cache[k] = lst
	return _adj_cache


func _push(h: Array, e: Array) -> void:
	h.append(e)
	var i := h.size() - 1
	while i > 0:
		var p := (i - 1) / 2
		if h[p][0] <= h[i][0]:
			break
		var t: Array = h[p]
		h[p] = h[i]
		h[i] = t
		i = p


func _pop(h: Array) -> Array:
	var top: Array = h[0]
	var last: Array = h.pop_back()
	if not h.is_empty():
		h[0] = last
		var i := 0
		while true:
			var l := i * 2 + 1
			var r := l + 1
			var m := i
			if l < h.size() and h[l][0] < h[m][0]:
				m = l
			if r < h.size() and h[r][0] < h[m][0]:
				m = r
			if m == i:
				break
			var t: Array = h[m]
			h[m] = h[i]
			h[i] = t
			i = m
	return top


func _cell(w: Vector2) -> String:
	var c := floori(w.x - _ox)
	var r := floori(w.y - _oz)
	if c >= 0 and c < _q.w and r >= 0 and r < _q.h:
		return "(%d, %d)" % [c, r]
	return "(%.1f, %.1f)" % [w.x, w.y]


func _cell2(c: Vector2i) -> String:
	return "(%d, %d)" % [c.x, c.y]
