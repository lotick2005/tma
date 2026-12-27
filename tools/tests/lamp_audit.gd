extends SceneTree
## Полировка демо 8, п. 1 — аудит всех источников огня уровня 1 во ТЬМЕ (как в игре после вступления).
## Для каждого светильника, ниши, жаровни, печи, очага и маяка (реестр data/props.gd: виды с glow / fire и их
## погасшие пары) проверяет:
##   • огонёк — есть ли он в огоньках уровня (Glows) в точке из реестра и не утоплен ли в геометрию;
##   • тёплое пятно — попал ли огонёк в запечённый свет (LevelBuilder.warm_spots того строителя, где стоит предмет);
##   • погасший — разрешён только опрокинутый (lamp_floor, brazier_overturned), остальное — нарушение.
## Запуск: <godot> --headless --path . -s tools/tests/lamp_audit.gd
## С кадрами (нужно окно): xvfb-run -a <godot> --path . -s tools/tests/lamp_audit.gd -- --shots <папка>
## Кадры — во тьме, у камеры свет как у светильника в руке героя (OmniLight 0,6 / 3,5 м, тёплый).

const P := preload("res://data/props.gd")
const QaDark := preload("res://tools/tests/qa_dark.gd")
## Погасшие виды, которые разрешены (опрокинуты): и их горящие пары.
const UNLIT_OK := ["lamp_floor", "brazier_overturned"]
const UNLIT_BAD := ["lamp_niche"]

var _lvl: Node3D
var _shots := ""
var _world: PlaceWorld


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var i := args.find("--shots")
	if i >= 0 and i + 1 < args.size():
		_shots = args[i + 1]
	_run()


static func fire_kinds() -> Array:
	var out := []
	for k: String in PropLibrary.registry():
		var inf: Dictionary = PropLibrary.registry()[k]
		if inf.has("glow") or inf.has("fire") or inf.has("flame"):
			out.append(k)
	return out + UNLIT_OK + UNLIT_BAD


func _run() -> void:
	await process_frame
	root.get_node("/root/GameState").intro_done = true
	_lvl = (load("res://scenes/levels/level_1_western_street.tscn") as PackedScene).instantiate()
	root.add_child(_lvl)
	for i in 5:
		await process_frame
	var kinds := fire_kinds()
	var glows: Array = []
	for g: Glows in [_lvl.get("_glows"), _lvl.get("_after_glows")]:
		for kind in [Glows.Kind.NEAR, Glows.Kind.FAR]:
			for q: Array in g._quads[kind]:
				glows.append(q[0])
	var warm_main: Array = (_lvl.get("_b") as LevelBuilder).warm_spots
	_world = (_lvl.get("_placer") as PropPlacer).world
	var lines := PackedStringArray()
	var counts := {}
	var bad := 0
	var unlit := []
	var list := []
	for it: Array in PropRegistry.items():
		var kind: String = it[0]
		if not kinds.has(kind):
			continue
		list.append(it)
		var xf: Transform3D = it[1]
		var inf: Dictionary = PropLibrary.registry()[kind]
		counts[kind] = int(counts.get(kind, 0)) + 1
		var where := _where(xf.origin)
		if UNLIT_OK.has(kind):
			unlit.append("%s %s" % [kind, where])
			continue
		if UNLIT_BAD.has(kind):
			bad += 1
			lines.append("  ПОГАШЕН  %-20s %s" % [kind, where])
			continue
		var problems := []
		var pts := []
		for g: Array in inf.get("glow", []):
			pts.append(xf * (g[0] as Vector3))
		if inf.has("flame"):
			pts.append(xf * (inf.flame as Vector3) + Vector3.UP * float(P.FLAME.lift) * xf.basis.get_scale().x)
		for p: Vector3 in pts:
			var found := false
			for q: Vector3 in glows:
				if q.distance_to(p) < 0.02:
					found = true
					break
			if not found:
				problems.append("нет огонька")
			# В стене (видимые коробки уровня, без мебели расстановщика: у жаровни и лотка огонёк над их коробкой)
			if _world.inside(p, 0.0, true):
				problems.append("огонёк в стене")
			var warm := false
			for s: Array in warm_main:
				if (s[0] as Vector3).distance_to(p) < VertexLight.MERGE * 1.8:
					warm = true
					break
			if not warm:
				problems.append("нет тёплого пятна")
			break
		if problems.is_empty():
			lines.append("  горит    %-20s %s" % [kind, where])
		else:
			bad += 1
			lines.append("  НЕ ТАК   %-20s %s — %s" % [kind, where, ", ".join(problems)])
	print("── Источники огня (тьма) ──")
	print("\n".join(lines))
	var c := PackedStringArray()
	for k in counts:
		c.append("%s %d" % [k, counts[k]])
	print("Всего: %s" % ", ".join(c))
	print("Потухшие (опрокинуты): %d — %s" % [unlit.size(), "; ".join(unlit)])
	print("АУДИТ ОГНЕЙ: нарушений — %d, потухших — %d" % [bad, unlit.size()])
	if _shots != "":
		var qa := QaDark.new(self, _lvl, _shots)
		await qa.setup()
		for it: Array in list:
			var xf: Transform3D = it[1]
			var inf: Dictionary = PropLibrary.registry()[it[0]]
			var at := xf.origin
			if inf.has("glow"):
				at = xf * ((inf.glow[0][0]) as Vector3)
			elif inf.has("flame"):
				at = xf * (inf.flame as Vector3)
			var dist := 2.4 if String(it[0]).begins_with("brazier") or it[0] == "kiln" else 1.6
			await qa.shot_at(at, dist, "огонь: %s %s" % [it[0], _where(xf.origin)])
		print("Кадров: %d → %s" % [qa.n, _shots])
	quit()


func _where(p: Vector3) -> String:
	var q: QuarterBuilder = _lvl.get("_quarter")
	return "(%d, %d)" % [floori(p.x - q.x0), floori(p.z - q.z0)]
