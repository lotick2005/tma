extends SceneTree
## Полировка демо 8, п. 6 — сколько каждого вида предметов на уровне 1 (во тьме, после вступления): весь реестр
## (PropRegistry) плюс предметы с физикой; по открытым домам — сколько предметов в каждом помещении (по клеткам карты).
## Запуск: <godot> --headless --path . -s tools/tests/prop_inventory.gd

var _lvl: Node3D


func _initialize() -> void:
	_run()


func _run() -> void:
	await process_frame
	root.get_node("/root/GameState").intro_done = true
	_lvl = (load("res://scenes/levels/level_1_western_street.tscn") as PackedScene).instantiate()
	root.add_child(_lvl)
	for i in 5:
		await process_frame
	var q: QuarterBuilder = _lvl.get("_quarter")
	var counts := {}
	var rooms := {}
	for it: Array in PropRegistry.items():
		var k: String = it[0]
		counts[k] = int(counts.get(k, 0)) + 1
		var p: Vector3 = (it[1] as Transform3D).origin
		var c := Vector2i(floori(p.x - q.x0), floori(p.z - q.z0))
		if q.cell(c.x, c.y) in QuarterBuilder.INDOOR:
			rooms[c] = (rooms.get(c, []) as Array) + [k]
	for b: Node in (_lvl.get_node("PhysProps").get_children() if _lvl.has_node("PhysProps") else []):
		if b is RigidBody3D:
			var k := "%s (физика)" % b.get("kind")
			counts[k] = int(counts.get(k, 0)) + 1
	var keys := counts.keys()
	keys.sort()
	print("── Виды на уровне ──")
	for k in keys:
		print("  %-26s %d" % [k, counts[k]])
	await _crumbs(q)
	# Помещения: связные клетки одного символа
	print("── Помещения (клетки внутри домов) ──")
	var seen := {}
	for r in q.h:
		for c in q.w:
			var ch := q.cell(c, r)
			if not ch in QuarterBuilder.INDOOR or seen.has(Vector2i(c, r)):
				continue
			var cells := [Vector2i(c, r)]
			seen[Vector2i(c, r)] = true
			var i := 0
			while i < cells.size():
				var p: Vector2i = cells[i]
				i += 1
				for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
					var n := p + d
					if not seen.has(n) and q.cell(n.x, n.y) == ch:
						seen[n] = true
						cells.append(n)
			var items := []
			for p: Vector2i in cells:
				items.append_array(rooms.get(p, []))
			if items.is_empty():
				continue
			var tally := {}
			for k: String in items:
				tally[k] = int(tally.get(k, 0)) + 1
			var parts := PackedStringArray()
			for k in tally:
				parts.append("%s×%d" % [k, tally[k]] if tally[k] > 1 else k)
			print("  (%d, %d) «%s» %d клеток: %d предм. — %s" % [c, r, ch, cells.size(), items.size(), ", ".join(parts)])
	quit()


## «Хлебные крошки» вдоль главной дороги (CLAUDE.md §3: брошенное римское снаряжение и горящие светильники): путь по
## навмешу от места пробуждения до ворот Антонии, крошка — такой предмет не дальше 2,5 м от пути; промежутки длиннее 12 м.
const CRUMBS := ["caliga", "shield", "shield_leaning", "helmet", "cloak", "spear", "spear_fallen", "spear_broken",
	"lamp_niche_lit", "lamp_floor_lit", "brazier", "brazier_smoldering", "brazier_overturned"]


func _crumbs(q: QuarterBuilder) -> void:
	var map := _lvl.get_world_3d().navigation_map
	for i in 30:
		await physics_frame
	var from: Vector3 = _lvl.cell_point(20, 196)
	var to: Vector3 = _lvl.get("_gate_point")
	var path := NavigationServer3D.map_get_path(map, from, to, true)
	if path.size() < 2:
		print("── Крошки: нет пути до ворот ──")
		return
	# Пройденное расстояние по пути для каждой крошки
	var marks := []
	for it: Array in PropRegistry.items():
		if not CRUMBS.has(it[0]):
			continue
		var o: Vector3 = (it[1] as Transform3D).origin
		var acc := 0.0
		var best_d := INF
		var best_s := 0.0
		for k in path.size() - 1:
			var a: Vector3 = path[k]
			var b: Vector3 = path[k + 1]
			var cp := Geometry3D.get_closest_point_to_segment(o, a, b)
			var d := Vector2(cp.x - o.x, cp.z - o.z).length()
			if d < best_d:
				best_d = d
				best_s = acc + a.distance_to(cp)
			acc += a.distance_to(b)
		if best_d <= 2.5:
			marks.append([best_s, it[0], o])
	var total := 0.0
	for k in path.size() - 1:
		total += path[k].distance_to(path[k + 1])
	marks.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	print("── Крошки вдоль главной дороги: путь %.0f м, крошек %d ──" % [total, marks.size()])
	var prev := 0.0
	var prev_at: Vector3 = from
	for m: Array in marks + [[total, "ворота", to]]:
		var gap: float = m[0] - prev
		if gap > 12.0:
			print("  промежуток %.1f м: от %s до %s (%s)" % [gap, _c(q, prev_at), _c(q, m[2]), m[1]])
		prev = m[0]
		prev_at = m[2]


func _c(q: QuarterBuilder, p: Vector3) -> String:
	return "(%d, %d)" % [floori(p.x - q.x0), floori(p.z - q.z0)]
