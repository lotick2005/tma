extends SceneTree
## Новые модели (водоём, полка, круг, клетка, посуда, светильник, осёл, повозка, ложе, рыба) — проверочные кадры.
## Запуск: xvfb-run -a <godot> --path . -s tools/tests/qa_models_wire.gd -- <папка> [--day]

const QaDark := preload("res://tools/tests/qa_dark.gd")

var _lvl: Node3D
var _qa
var _q: QuarterBuilder
var _day := false


func _initialize() -> void:
	_run()


func _run() -> void:
	await process_frame
	var args := OS.get_cmdline_user_args()
	var out: String = args[0] if args.size() > 0 else "docs/qa/models_wire"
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
	_qa.hide_saints = true
	if _day:
		await _qa.setup_day()
	else:
		await _qa.setup()
	for i in 120:
		await physics_frame
	await _plaza()
	await _kinds()
	quit()


func _tag() -> String:
	return "днём" if _day else "во тьме"


func _plaza() -> void:
	var placer: PropPlacer = _lvl.get("_placer")
	var t := _tag()
	for e: Array in placer.placed:
		if e[0] == "public_basin":
			var b: Vector3 = (e[1] as Transform3D).origin
			var f: Vector3 = (e[1] as Transform3D).basis.z.normalized()
			var s: Vector3 = (e[1] as Transform3D).basis.x.normalized()
			await _qa.shot_from(b + f * 5.0 + s * 1.5 + Vector3.UP * 1.7, b + Vector3.UP * 0.4, "Площадь %s: водоём, плита с надписью" % t, true)
			await _qa.shot_from(b - f * 3.0 + s * 5.0 + Vector3.UP * 1.7, b + Vector3.UP * 0.4, "Площадь %s: водоём, желоб и колодец" % t, true)


## Вблизи — каждый вид (первые N; на рынке — только ряды рынка).
func _kinds() -> void:
	var placer: PropPlacer = _lvl.get("_placer")
	var want := {"cart": 2, "donkey_dead": 1, "fish_basket": 2, "dove_cage": 1, "dove_cage_open": 1, "potters_wheel": 1,
		"pot_shelf": 1, "cooking_pot": 2, "bowl_clay": 2, "juglet": 1, "storage_jar": 2, "bed": 2, 
		"lamp_floor": 1, "lamp_floor_lit": 1, "lamp_niche_lit": 1, "oil_lamp": 1, "stretcher": 2, "bowl_food": 1}
	var done := {}
	for e: Array in placer.placed:
		var k: String = e[0]
		if not want.has(k) or int(done.get(k, 0)) >= int(want[k]):
			continue
		done[k] = int(done.get(k, 0)) + 1
		var xf: Transform3D = e[1]
		var d := 2.0
		match k:
			"cart", "donkey_dead", "bed":
				d = 3.4
			"cooking_pot", "bowl_clay", "juglet", "oil_lamp", "lamp_floor", "lamp_floor_lit", "bowl_food":
				d = 1.1
		if k == "pot_shelf":
			# У стены: локальная −Z смотрит в комнату
			var front := -xf.basis.z.normalized()
			await _qa.shot_from(xf.origin + front * 2.2 + Vector3.UP * 1.5, xf.origin + Vector3.UP * 0.7, "%s %s у %s" % [k, _tag(), placer._where(xf.origin)], true)
			continue
		await _qa.shot_at(xf.origin, d, "%s %s у %s" % [k, _tag(), placer._where(xf.origin)])
	# Предметы с физикой новых видов (узлы)
	var phys: Node = _lvl.get("_phys")
	if phys:
		for b: RigidBody3D in phys.get("bodies"):
			var k := String(b.get("kind"))
			if k in ["cooking_pot", "bowl_clay", "juglet", "dove_cage"]:
				await _qa.shot_at(b.global_position, 1.2, "%s (физика) %s у %s" % [k, _tag(), placer._where(b.global_position)])
	print("видов в кадрах: ", done)
