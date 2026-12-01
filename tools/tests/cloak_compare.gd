extends SceneTree
## Полировка демо 8, п. 3 — плащ: два варианта рядом во тьме (свет как у светильника в руке).
##   а) cloak_model — модель prop_cloak, новая развёртка и текстура; б) cloak_cloth — процедурный кусок ткани.
## Оба кладутся на дорогу у брошенного поста (рядом, по одному на кадр — чтобы свет был одинаковым), кадры с 1,6 и 3 м,
## потом — плащи, которые уже стоят на уровне (выбранный вариант PropLibrary.CLOAK_VARIANT).
## Запуск (нужно окно): xvfb-run -a <godot> --path . -s tools/tests/cloak_compare.gd -- <папка>

const QaDark := preload("res://tools/tests/qa_dark.gd")

var _lvl: Node3D


func _initialize() -> void:
	_run()


func _run() -> void:
	var out := OS.get_cmdline_user_args()[0] if OS.get_cmdline_user_args().size() > 0 else "/tmp/cloak"
	await process_frame
	root.get_node("/root/GameState").intro_done = true
	_lvl = (load("res://scenes/levels/level_1_western_street.tscn") as PackedScene).instantiate()
	root.add_child(_lvl)
	for i in 5:
		await process_frame
	var qa := QaDark.new(self, _lvl, out)
	await qa.setup()
	var placed := []
	for it: Array in PropRegistry.items():
		if it[0] == "cloak":
			placed.append(it[1])
	# Место сравнения: свободная плита главной дороги
	var at: Vector3 = _lvl.cell_point(19, 145)
	var g := qa.world.floor_at(at + Vector3.UP, 1.0, 3.0)
	at.y = at.y if is_nan(g) else g
	for kind: String in ["cloak_model", "cloak_cloth"]:
		var mi := MeshInstance3D.new()
		mi.mesh = PropLibrary.mesh(kind)
		mi.material_override = PropLibrary.material_for(kind)
		_lvl.add_child(mi)
		mi.global_transform = Transform3D(Basis(Vector3.UP, 0.5), at + Vector3.UP * 0.004)
		var name := "а) модель, новая текстура" if kind == "cloak_model" else "б) процедурный кусок ткани"
		await qa.shot_from(at + Vector3(1.2, QaDark.EYE, 0.9), at, "плащ %s, 1,6 м" % name, true)
		await qa.shot_from(at + Vector3(-2.2, QaDark.EYE, 2.0), at, "плащ %s, 3 м" % name, true)
		await qa.shot_from(at + Vector3(0.35, 1.2, 0.3), at, "плащ %s, вплотную" % name, true)
		mi.queue_free()
		await process_frame
	for xf: Transform3D in placed:
		await qa.shot_at(xf.origin, 1.8, "плащ на уровне (%s)" % PropLibrary.CLOAK_VARIANT)
	print("Кадров: %d → %s" % [qa.n, out])
	quit()
