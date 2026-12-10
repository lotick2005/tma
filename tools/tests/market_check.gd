extends SceneTree
## Полировка демо 10, п. 1 — плотность рынка под мостом Уилсона: карта занятости сверху и пустые участки.
## Собирает уровень (после вступления), берёт всё, что поставил расстановщик (PropPlacer.placed), и рисует следы
## предметов на сетке GRID м. Пустой участок — квадрат EMPTY × EMPTY м мостовой, где ничего не стоит и не лежит
## (кровь, пыль и следы волочения — не в счёт: это не вещи). Проходы рынка (D.MARKET.lanes — главная дорога и
## проход посередине каждого ряда) пустыми быть должны: в них не считается, а крупное (выше 0,25 м, не ткань) в них —
## нарушение (проход уже 2,5 м).
## Печатает пустые участки и крупное в проходах, итог — число нарушений (код выхода 1, если есть).
## Карта — <папка>/market_map.png (1 пиксель = GRID м, ×4): белое — пусто, серое — стены и опоры, синее — проходы,
## оранжевое — вещи, красное — крупное в проходе, малиновое — пустой участок.
## С --day — днём (со вступлением: лотки площади); карта площади вступления — plaza_map.png.
## Запуск: <godot> --headless --path . -s tools/tests/market_check.gd [-- <папка> [--day]]

const D := preload("res://data/level_1_western_street.gd")
const GRID := 0.25
const EMPTY := 3.0
const BIG_H := 0.25
const NOT_THINGS := ["blood", "dust", "trail", "wine"]

var _q: QuarterBuilder


func _initialize() -> void:
	_run()


func _run() -> void:
	await process_frame
	var args := OS.get_cmdline_user_args()
	var out: String = args[0] if args.size() > 0 and not String(args[0]).begins_with("--") else "docs/qa/polish10"
	var day := args.has("--day")
	DirAccess.make_dir_recursive_absolute(out)
	root.get_node("/root/GameState").intro_done = not day
	var lvl: Node3D = (load("res://scenes/levels/level_1_western_street.tscn") as PackedScene).instantiate()
	lvl.set("use_menu", false)  # сразу вступление, без главного меню
	root.add_child(lvl)
	if day and lvl.has_node("Intro"):
		lvl.get_node("Intro").process_mode = Node.PROCESS_MODE_DISABLED
	for i in 5:
		await process_frame
	_q = lvl.get("_quarter")
	var placer: PropPlacer = lvl.get("_placer")
	var bad := 0
	if not day:
		bad += _market(placer, out)
	else:
		_plaza(lvl, placer, out)
	print("ПЛОТНОСТЬ РЫНКА: нарушений %d" % bad)
	quit(1 if bad > 0 else 0)


## Вещь ли это (не кровь, не пыль, не след) и её след на земле: [углы (Vector2 ×4), высота, крупное].
func _foot(e: Array) -> Variant:
	var kind: String = e[0]
	var inf := PropLibrary.info(kind)
	if String(inf.get("mat", "")) in NOT_THINGS:
		return null
	if String(e[4]) not in ["floor", "stack", "table", "over", "prop", "wall"]:
		return null
	var xf: Transform3D = e[1]
	var ab: AABB = e[2]
	var yaw := xf.basis.orthonormalized().get_euler().y
	var cs := PropPlacer._corners(xf.origin, yaw, ab)
	var big: bool = ab.size.y > BIG_H and not inf.get("low", false) and not inf.has("drape") and String(e[4]) in ["floor", "prop"]
	return [cs, ab.size.y, big]


func _market(placer: PropPlacer, out: String) -> int:
	var m: Dictionary = D.MARKET
	var rc: Array = m.rect
	var x0: float = _q.x0 + float(rc[0])
	var z0: float = _q.z0 + float(rc[1])
	var nx := roundi((float(rc[2]) - float(rc[0])) / GRID)
	var nz := roundi((float(rc[3]) - float(rc[1])) / GRID)
	# 0 — пусто, 1 — стена, 2 — проход, 3 — вещь, 4 — крупное в проходе
	var g := PackedByteArray()
	g.resize(nx * nz)
	var lane := PackedByteArray()
	lane.resize(nx * nz)
	for iz in nz:
		for ix in nx:
			var wx := x0 + (ix + 0.5) * GRID
			var wz := z0 + (iz + 0.5) * GRID
			var c := floori(wx - _q.x0)
			var r := floori(wz - _q.z0)
			if _q.cell(c, r) not in "+.,":
				g[iz * nx + ix] = 1
				continue
			var mc := wx - _q.x0
			var mr := wz - _q.z0
			for l: Array in m.lanes:
				if mc >= float(l[0]) and mc < float(l[2]) and mr >= float(l[1]) and mr < float(l[3]):
					lane[iz * nx + ix] = 1
					g[iz * nx + ix] = 2
	var in_lane := {}
	var count := 0
	for e: Array in placer.placed:
		var o: Variant = (e[1] as Transform3D).origin
		if (o as Vector3).x < x0 - 2.0 or (o as Vector3).x > x0 + nx * GRID + 2.0 or (o as Vector3).z < z0 - 2.0 or (o as Vector3).z > z0 + nz * GRID + 2.0:
			continue
		var f: Variant = _foot(e)
		if f == null:
			continue
		count += 1
		var cs: Array = f[0]
		var lo := Vector2(INF, INF)
		var hi := Vector2(-INF, -INF)
		for v: Vector2 in cs:
			lo = lo.min(v)
			hi = hi.max(v)
		for iz in range(maxi(0, floori((lo.y - z0) / GRID)), mini(nz, ceili((hi.y - z0) / GRID))):
			for ix in range(maxi(0, floori((lo.x - x0) / GRID)), mini(nx, ceili((hi.x - x0) / GRID))):
				var p := Vector2(x0 + (ix + 0.5) * GRID, z0 + (iz + 0.5) * GRID)
				# Мелкое (один плод, монета) — клетка сетки занята, если в неё попал хоть угол
				var hit := Geometry2D.is_point_in_polygon(p, PackedVector2Array(cs)) or (hi - lo).length() < GRID * 1.5
				if not hit:
					continue
				var i := iz * nx + ix
				if lane[i] == 1:
					if f[2]:
						g[i] = 4
						in_lane["%s %s" % [e[0], placer._where(o)]] = true
				elif g[i] == 0:
					g[i] = 3
	# Пустые участки: квадрат EMPTY × EMPTY из пустых клеток (не проход, не стена, не вещь)
	var k := roundi(EMPTY / GRID)
	var empties := []
	var mark := PackedByteArray()
	mark.resize(nx * nz)
	# Суммы по префиксу: занято (не 0)
	var pre := PackedInt32Array()
	pre.resize((nx + 1) * (nz + 1))
	for iz in nz:
		for ix in nx:
			pre[(iz + 1) * (nx + 1) + ix + 1] = (1 if g[iz * nx + ix] != 0 else 0) + pre[iz * (nx + 1) + ix + 1] \
				+ pre[(iz + 1) * (nx + 1) + ix] - pre[iz * (nx + 1) + ix]
	for iz in nz - k + 1:
		for ix in nx - k + 1:
			var s := pre[(iz + k) * (nx + 1) + ix + k] - pre[iz * (nx + 1) + ix + k] - pre[(iz + k) * (nx + 1) + ix] + pre[iz * (nx + 1) + ix]
			if s != 0:
				continue
			var new := mark[iz * nx + ix] == 0
			for jz in k:
				for jx in k:
					mark[(iz + jz) * nx + ix + jx] = 1
			if new:
				empties.append(Vector2(float(rc[0]) + ix * GRID, float(rc[1]) + iz * GRID))
	# Карта
	var img := Image.create(nx, nz, false, Image.FORMAT_RGB8)
	var cols := [Color(1, 1, 1), Color(0.45, 0.45, 0.45), Color(0.7, 0.82, 1.0), Color(0.95, 0.55, 0.15), Color(0.9, 0.0, 0.0)]
	for iz in nz:
		for ix in nx:
			var i := iz * nx + ix
			var c: Color = cols[g[i]]
			if mark[i] == 1:
				c = Color(0.85, 0.1, 0.6)
			img.set_pixel(ix, iz, c)
	img.resize(nx * 4, nz * 4, Image.INTERPOLATE_NEAREST)
	img.save_png(out + "/market_map.png")
	print("Рынок: вещей %d, карта — %s/market_map.png" % [count, out])
	for p: Vector2 in empties:
		print("  ПУСТО %.0f × %.0f м от клетки (%.2f, %.2f)" % [EMPTY, EMPTY, p.x, p.y])
	for s: String in in_lane:
		print("  В ПРОХОДЕ: " + s)
	# Новые виды (полировка демо 10) — сколько раз и где
	var by := {}
	for e: Array in placer.placed:
		if String(e[0]) in m.get("count_kinds", []):
			if not by.has(e[0]):
				by[e[0]] = []
			(by[e[0]] as Array).append(placer._where((e[1] as Transform3D).origin))
	for kd: String in by:
		print("  %s ×%d: %s" % [kd, (by[kd] as Array).size(), ", ".join(by[kd])])
	return empties.size() + in_lane.size()


## Площадь днём: карта того, что стоит (лотки и товар вступления — узлами).
func _plaza(lvl: Node3D, placer: PropPlacer, out: String) -> void:
	var a: Vector3 = lvl.call("map_point", Vector2(D.PLAZA.x_west, D.PLAZA.y_north))
	var b: Vector3 = lvl.call("map_point", Vector2(D.PLAZA.x_east, D.PLAZA.y_south))
	var nx := ceili((b.x - a.x) / GRID)
	var nz := ceili((b.z - a.z) / GRID)
	var img := Image.create(nx, nz, false, Image.FORMAT_RGB8)
	img.fill(Color(1, 1, 1))
	var n := 0
	for e: Array in placer.placed:
		var f: Variant = _foot(e)
		if f == null:
			continue
		var cs: Array = f[0]
		var o: Vector3 = (e[1] as Transform3D).origin
		if o.x < a.x or o.x > b.x or o.z < a.z or o.z > b.z:
			continue
		n += 1
		for iz in nz:
			for ix in nx:
				var p := Vector2(a.x + (ix + 0.5) * GRID, a.z + (iz + 0.5) * GRID)
				if Geometry2D.is_point_in_polygon(p, PackedVector2Array(cs)):
					img.set_pixel(ix, iz, Color(0.95, 0.55, 0.15) if f[2] else Color(0.95, 0.8, 0.5))
	img.resize(nx * 4, nz * 4, Image.INTERPOLATE_NEAREST)
	img.save_png(out + "/plaza_map.png")
	print("Площадь: вещей %d, карта — %s/plaza_map.png" % [n, out])
