extends SceneTree
## Полировка демо 11 — проверочные кадры.
## Запуск: xvfb-run -a <godot> --path . -s tools/tests/qa_polish11.gd -- <папка> <набор> [--day]
## Наборы: market (рынок с трёх точек), kinds (вблизи: лотки, ящики, клетки, стойки, мешки, ковры, хлеб, печь, груда,
## носилки), plaza (площадь с водоёмом и табличками), kiln (печь с огнём и дымом), brazier (жаровня вблизи),
## prayer (святой в молельне), bodies (каждое тело), all — всё.
## Вступление с солдатами и удар первого святого — tools/tests/qa_intro11.gd.

const QaDark := preload("res://tools/tests/qa_dark.gd")
const D := preload("res://data/level_1_western_street.gd")

var _lvl: Node3D
var _qa
var _q: QuarterBuilder
var _day := false


func _initialize() -> void:
	_run()


func _c(c: float, r: float) -> Vector3:
	return _q.cell_center(floori(c), floori(r)) + Vector3(c - floorf(c) - 0.5, 0.0, r - floorf(r) - 0.5)


func _run() -> void:
	await process_frame
	var args := OS.get_cmdline_user_args()
	var out: String = args[0] if args.size() > 0 else "docs/qa/polish11"
	var set_name: String = args[1] if args.size() > 1 else "all"
	_day = args.has("--day")
	root.get_node("/root/GameState").intro_done = not _day
	_lvl = (load("res://scenes/levels/level_1_western_street.tscn") as PackedScene).instantiate()
	_lvl.set("use_menu", false)  # сразу вступление, без главного меню
	root.add_child(_lvl)
	if _day and _lvl.has_node("Intro"):
		_lvl.get_node("Intro").process_mode = Node.PROCESS_MODE_DISABLED
	for i in 12:
		await physics_frame
	_q = _lvl.get("_quarter")
	_qa = QaDark.new(self, _lvl, out)
	_qa.hide_saints = set_name != "prayer"
	if _day:
		await _qa.setup_day()
	else:
		await _qa.setup()
	for i in 120:
		await physics_frame
	var sets := ["market", "kinds", "plaza", "kiln", "brazier", "bodies", "prayer"] if set_name == "all" else [set_name]
	if set_name == "night":
		sets = ["plaza", "brazier", "market"]
	for s: String in sets:
		await call("_" + s)
	if set_name == "night":
		_qa.light.shadow_enabled = false
		await _plaza()
		_qa.light.visible = false
		await _plaza()
	quit()


func _tag() -> String:
	return "днём" if _day else "во тьме"


func _market() -> void:
	var t := _tag()
	await _qa.shot_from(_c(20.5, 147.6) + Vector3.UP * 1.6, _c(11.0, 137.0) + Vector3.UP * 0.5, "Рынок %s: с главной дороги с юга" % t, true)
	await _qa.shot_from(_c(6.95, 146.8) + Vector3.UP * 1.6, _c(6.95, 133.0) + Vector3.UP * 0.4, "Рынок %s: ряд A с юга" % t, true)
	await _qa.shot_from(_c(13.4, 130.6) + Vector3.UP * 1.6, _c(13.4, 143.5) + Vector3.UP * 0.4, "Рынок %s: ряд B с севера" % t, true)


## Вблизи — по одному каждого вида (первый на рынке квартала, иначе где есть).
func _kinds() -> void:
	var placer: PropPlacer = _lvl.get("_placer")
	var want := ["stall", "fruit_crate", "dove_cage", "dove_cage_open", "amphora_rack", "grain_sacks", "rug_stack", "bread_table",
		"kiln", "corpse_pile", "stretcher", "trunk", "jug_large_tipped", "jug_small_tipped", "basket_tipped", "rug_unrolled_red",
		"bread_ground", "wine_pool", "fruit"]
	var done := {}
	for e: Array in placer.placed:
		var k: String = e[0]
		if k in want and not done.has(k):
			var xf: Transform3D = e[1]
			var r: float = xf.origin.z - _q.z0
			if k in ["stall", "fruit_crate", "dove_cage", "amphora_rack", "grain_sacks"] and (r < 126.0 or r > 149.0):
				continue
			done[k] = true
			await _qa.shot_at(xf.origin, 2.2 if k != "kiln" else 3.2, "%s %s у %s" % [k, _tag(), placer._where(xf.origin)])


func _plaza() -> void:
	var c: Vector3 = _lvl.map_point(Vector2(-20.0, -20.0))
	var t := _tag()
	await _qa.shot_from(_lvl.map_point(Vector2(-20.0, -34.0)) + Vector3.UP * 1.6, c + Vector3.UP * 0.5, "Площадь %s: от места пробуждения" % t, true)
	await _qa.shot_from(_lvl.map_point(Vector2(-12.0, -22.0)) + Vector3.UP * 1.6, _lvl.map_point(Vector2(-30.0, -14.0)) + Vector3.UP * 0.3, "Площадь %s: западный край" % t, true)
	var placer: PropPlacer = _lvl.get("_placer")
	for e: Array in placer.placed:
		if e[0] == "public_basin":
			var b: Vector3 = (e[1] as Transform3D).origin
			await _qa.shot_from(b + Vector3(0.0, 1.7, 4.5), b + Vector3(0.0, 0.5, 0.0), "Площадь %s: водоём для омовения (надпись спереди)" % t, true)
			await _qa.shot_from(b + Vector3(4.0, 1.7, 1.0), b + Vector3(0.8, 0.6, -2.0), "Площадь %s: водоём, колодец с воротом и желоб" % t, true)
	for s: Array in placer.signs:
		var at: Vector3 = s[1]
		var nrm: Vector3 = s[2]
		await _qa.shot_from(at + nrm * 1.1 + Vector3.UP * 0.35, at, "Площадь %s: надпись «%s»" % [t, s[0]], true)


func _kiln() -> void:
	var k := _c(3.5, 153.5)
	var placer: PropPlacer = _lvl.get("_placer")
	for e: Array in placer.placed:
		if e[0] == "kiln":
			k = (e[1] as Transform3D).origin
	var t := _tag()
	await _qa.shot_from(_c(6.5, 157.3) + Vector3.UP * 1.6, k + Vector3.UP * 0.9, "Печь гончара %s: огонь и дым" % t, true)
	await _qa.shot_from(_c(4.0, 156.6) + Vector3.UP * 1.5, k + Vector3.UP * 0.35, "Печь гончара %s: топка вблизи" % t, true)
	for i in 30:
		await process_frame
	await _qa.shot_from(_c(9.5, 154.5) + Vector3.UP * 1.6, k + Vector3.UP * 2.0, "Печь гончара %s: столб дыма" % t, true)


func _brazier() -> void:
	var placer: PropPlacer = _lvl.get("_placer")
	var n := 0
	for e: Array in placer.placed:
		if e[0] == "brazier" and n < 2:
			n += 1
			var xf: Transform3D = e[1]
			await _qa.shot_at(xf.origin + Vector3.UP * 0.5, 1.3, "Жаровня %s вблизи у %s" % [_tag(), placer._where(xf.origin)])
			await _qa.shot_at(xf.origin + Vector3.UP * 0.5, 3.0, "Жаровня %s с 3 м у %s" % [_tag(), placer._where(xf.origin)])


func _prayer() -> void:
	for i in 120:
		await physics_frame
	var room := Vector2i(20, 31)
	var s: Node3D = null
	for sn in _lvl.get("_saints"):
		if sn.get("hold_ground"):
			s = sn
	var t := _tag()
	if s:
		await _qa.shot_at(s.global_position + Vector3.UP * 0.6, 2.4, "Святой в молельне %s (на коленях)" % t)
	await _qa.shot_from(_c(room.x + 0.5, room.y + 0.5) + Vector3.UP * 1.6, (s.global_position if s else _c(room.x, room.y - 3)) + Vector3.UP * 0.6,
		"Молельня %s: от входа" % t, true)


## Каждое тело на виду (после запекания физикой) — два раза с паузой 3 с: не дёргается, лежит там же.
func _bodies() -> void:
	var shown := 0
	for b: Array in CorpsePlacer.placed_bodies:
		if b[2]:
			continue
		await _qa.shot_at(b[1], 2.2, "Тело %s: %s" % [_tag(), b[0]])
		shown += 1
	print("тел в кадрах: ", shown)
