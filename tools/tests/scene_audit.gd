extends SceneTree
## Полировка демо 7, п. 1 — аудит всего, что рисуется на уровне 1.
## Собирает уровень (со вступлением: днём есть толпа и лотки), обходит всё дерево (MeshInstance3D, MultiMesh, CSG)
## и журнал строителя (SceneLog: каждый меш, слитый в общие пакеты). Для каждого: имя, откуда создан, позиция.
## Нарушение — всё, что выглядит как предмет (меш из реестра data/props.gd / PropLibrary или модель models/prop_*),
## но поставлено НЕ через расстановщик (prop_placer / corpse_placer).
## Запуск: <godot> --headless --path . -s tools/tests/scene_audit.gd [-- --full]  (--full — весь список, не только нарушения)

var _lvl: Node3D
var _full := false


func _initialize() -> void:
	_full = OS.get_cmdline_user_args().has("--full")
	_run()


func _run() -> void:
	await process_frame
	SceneLog.enabled = true
	SceneLog.clear()
	var lines := PackedStringArray()
	var bad := 0
	for pass_name: String in ["вступление (день)", "после вступления (тьма)"]:
		SceneLog.clear()
		root.get_node("/root/GameState").intro_done = pass_name.begins_with("после")
		_lvl = (load("res://scenes/levels/level_1_western_street.tscn") as PackedScene).instantiate()
		_lvl.set("use_menu", false)  # сразу вступление, без главного меню
		root.add_child(_lvl)
		# Вступление не запускаем во время снимка геометрии, иначе камера
		# катсцены продолжает обращаться к уже выгруженной дневной сцене.
		if _lvl.has_node("Intro"):
			_lvl.get_node("Intro").waiting = true
		for i in 5:
			await process_frame
		var r := _audit(pass_name)
		lines.append_array(r[0])
		bad += int(r[1])
		_lvl.queue_free()
		for i in 3:
			await process_frame
	print("\n".join(lines))
	print("АУДИТ: предметов вне реестра и расстановщика — %d" % bad)
	quit()


## [строки отчёта, число нарушений].
func _audit(pass_name: String) -> Array:
	var out := PackedStringArray()
	var bad := 0
	out.append("── Проход: %s ──" % pass_name)
	# 1. Журнал строителя: всё, что слито в общие пакеты
	var by_src := {}
	var placed := 0
	for e: Array in SceneLog.entries:
		var kind: String = e[0]
		var xf: Transform3D = e[1]
		var chain: String = e[3]
		if kind != "":
			if SceneLog.via_placer(chain):
				placed += 1
				if _full:
					out.append("  ок  %-22s %s  ← %s" % [kind, _p(xf.origin), e[2]])
			else:
				bad += 1
				out.append("  ВНЕ РЕЕСТРА  %-22s %s  ← %s" % [kind, _p(xf.origin), chain])
		elif SceneLog.via_placer(chain):
			placed += 1   # тела (corpse_placer.emit_mesh) — меш не из PropLibrary, но через расстановщик
		else:
			var src: String = e[2]
			by_src[src] = int(by_src.get(src, 0)) + 1
	out.append("  пакеты строителя: через расстановщик %d, геометрия уровня (не предметы) %d мешей:" % [placed,
		SceneLog.entries.size() - placed - bad])
	var keys := by_src.keys()
	keys.sort()
	for k: String in keys:
		out.append("    геометрия  %-48s ×%d" % [k, by_src[k]])
	# 2. Дерево: отдельные узлы
	var nodes := []
	_walk(_lvl, nodes)
	var models := _model_meshes()
	for n: Node in nodes:
		var mesh: Mesh = null
		if n is MeshInstance3D:
			mesh = (n as MeshInstance3D).mesh
		elif n is MultiMeshInstance3D and (n as MultiMeshInstance3D).multimesh:
			mesh = (n as MultiMeshInstance3D).multimesh.mesh
		var name := String(_lvl.get_path_to(n))
		if name.begins_with("Geometry/Geo") or name.begins_with("Geometry/Many") or name.contains("/Geo") or name.contains("/Many"):
			continue   # пакеты строителя — разобраны выше по журналу
		var kind := PropLibrary.kind_of(mesh) if mesh else ""
		var origin := "узел"
		if n.has_meta("placed_by"):
			origin = String(n.get_meta("placed_by"))
		elif _under_actor(n):
			origin = "персонаж (модель со скелетом)"
		var looks_prop := kind != "" or (mesh != null and models.has(mesh.resource_path))
		if n is CSGShape3D:
			looks_prop = true
		var pos := (n as Node3D).global_position
		if looks_prop and origin not in ["prop_placer", "corpse_placer", "held", "note", "physics"]:
			bad += 1
			out.append("  ВНЕ РЕЕСТРА  узел %s (%s) %s ← %s" % [name, kind if kind != "" else n.get_class(), _p(pos), origin])
		elif _full:
			out.append("  узел %-50s %-14s %s ← %s" % [name, kind, _p(pos), origin])
	out.append("  узлов с мешами: %d" % nodes.size())
	return [out, bad]


func _walk(n: Node, acc: Array) -> void:
	if n is MeshInstance3D or n is MultiMeshInstance3D or n is CSGShape3D:
		acc.append(n)
	for c in n.get_children():
		_walk(c, acc)


func _under_actor(n: Node) -> bool:
	var p := n.get_parent()
	while p:
		if p is Skeleton3D:
			return true
		p = p.get_parent()
	return false


## Пути мешей моделей предметов (models/prop_*.glb) — их узлы тоже «выглядят как предмет».
func _model_meshes() -> Dictionary:
	var out := {}
	for f in DirAccess.get_files_at("res://models"):
		if f.begins_with("prop_") and f.ends_with(".glb"):
			out["res://models/" + f] = true
	return out


func _p(v: Vector3) -> String:
	return "(%.1f, %.1f, %.1f)" % [v.x, v.y, v.z]
