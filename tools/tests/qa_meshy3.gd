extends SceneTree

const OUT := "docs/qa/meshy3"
const VIEWS := {
	"loom": Vector3(1.95, 0.45, 0.52),
	"couch": Vector3(0.52, 0.8, -1.65),
	"olive_tree": Vector3(-3.25, 0.1, 1.65),
	"toy_cart": Vector3(0.1, 0.22, 0.24),
	"toy_bird": Vector3(-0.15, 0.2, -0.22),
}

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	await process_frame
	root.get_node("GameState").intro_done = true
	var lvl := (load("res://scenes/levels/level_1_western_street.tscn") as PackedScene).instantiate()
	root.add_child(lvl)
	for i in 5:
		await process_frame
	paused = false
	root.content_scale_size = Vector2i(640, 480)
	DirAccess.make_dir_recursive_absolute(OUT)
	var qa := preload("res://tools/tests/qa_dark.gd").new(self, lvl, OUT)
	await qa.setup()
	var placer: PropPlacer = lvl.get("_placer")
	var seen := {}
	var errors := 0
	for e: Array in placer.placed:
		var kind: String = e[0]
		if not VIEWS.has(kind):
			continue
		var xf: Transform3D = e[1]
		var mesh := PropLibrary.mesh(kind)
		var bounds := xf * mesh.get_aabb()

		if kind == "olive_tree":
			# Вторая поверхность GLB — листва. Проверяем весь объём, включая зазоры между ветками.
			var leaves: PackedVector3Array = mesh.surface_get_arrays(1)[Mesh.ARRAY_VERTEX]
			var crown := AABB(xf * leaves[0], Vector3.ZERO)
			for vertex in leaves:
				crown = crown.expand(xf * vertex)
			for j in placer.world._xf.size():
				if placer.world._extra[j] == 0 and crown.intersects(placer.world._box_aabb(placer.world._xf[j], placer.world._half[j] * 2)):
					print("WALL ", placer.world._xf[j].origin, placer.world._half[j])
					errors += 1
			for other: Array in placer.placed:
				if other[0] == "pergola" and crown.intersects((other[1] as Transform3D) * PropLibrary.mesh("pergola").get_aabb()):
					print("PERGOLA")
					errors += 1
		if seen.has(kind) or (kind == "couch" and absf(xf.basis.x.x) < 0.5):
			continue
		seen[kind] = true
		var path := "%s/%03d" % [OUT, qa.n]
		var target := bounds.get_center()
		# На макрокадре светильник держим выше пола.
		var lamp_pos := qa.light.position
		if kind.begins_with("toy_"):
			qa.light.position = Vector3(0.35, 0.22, 0.1)
		await qa.shot_from(target + VIEWS[kind], target, kind, true)
		qa.light.position = lamp_pos
		DirAccess.rename_absolute(path + ".png", OUT + "/" + kind + ".png")
		DirAccess.remove_absolute(path + ".txt")
	print("Meshy3 ", seen, " errors ", errors)
	quit(0 if seen.size() == VIEWS.size() and errors == 0 else 1)
