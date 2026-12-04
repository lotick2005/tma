extends SceneTree
## Полировка демо 11, п. 2: масштаб моделей — только равномерный. Для каждого вида реестра с моделью: масштаб узлов
## внутри glb (MeshInstance3D и все родители) и масштаб в собранном меше вида (по габариту не меряется — по базису).
## Печатает виды, где масштаб по осям разный. Запуск: <godot> --headless --path . -s tools/tests/model_scale_check.gd
func _initialize() -> void:
	var R = load("res://data/props.gd")
	var bad := 0
	var seen := {}
	for kind: String in R.PROPS:
		var inf: Dictionary = R.PROPS[kind]
		if not inf.has("model") or seen.has(inf.model):
			continue
		seen[inf.model] = true
		var inst: Node = (load("res://models/" + inf.model + ".glb") as PackedScene).instantiate()
		for mi: MeshInstance3D in inst.find_children("*", "MeshInstance3D", true, false):
			var n: Node = mi
			var s := Vector3.ONE
			while n != null and n is Node3D:
				s *= (n as Node3D).transform.basis.get_scale()
				n = n.get_parent()
			var uni := absf(s.x - s.y) < 0.001 * s.x and absf(s.x - s.z) < 0.001 * s.x
			print("%-22s %-24s scale %s %s" % [kind, inf.model, s, "" if uni else "НЕРАВНОМЕРНЫЙ"])
			if not uni:
				bad += 1
		inst.free()
	print("МАСШТАБ МОДЕЛЕЙ: неравномерных %d" % bad)
	quit(1 if bad > 0 else 0)
