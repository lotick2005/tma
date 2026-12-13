extends SceneTree
## Полировка демо 7, п. 3 — запекание тел физикой (CLAUDE.md §6). Запускается вручную, когда менялись тела, позы
## или то, что вокруг них (геометрия, предметы):
##   <godot> --headless --path . --fixed-fps 60 -s tools/models/bake_corpses.gd
## Пишет data/corpse_bake.gd: для каждого тела (CORPSES, затоптанные INTRO.falls; груда в подвале с полировки демо 9 — одна модель, не тела) — модель,
## поза и итоговый трансформ. В игре тело только ставится (scripts/corpse_placer.gd).
##
## Одиночные тела укладываются на видимый пол с шестью точками опоры.
## Проверяются пересечения с предметами и уже уложенными телами. Для
## свободной груды остаётся режим падения капсул с последующей доводкой.
##
## Режим «позы кадрами» (выбрать разрешённые позы, data/props.gd POSES):
##   xvfb-run -a <godot> --path . -s tools/models/bake_corpses.gd -- --poses   → docs/qa/polish7/poses/*.png

const VC := preload("res://tools/tests/visible_check.gd")
const P := preload("res://data/props.gd")
const OUT := "res://data/corpse_bake.gd"
const BODY_LAYER := VC.BODY_LAYER
## Высота, с которой роняют: одиночное тело (над самой нижней точкой) и тело в груду.
const DROP := 0.08
const DROP_HEAP := Vector2(0.5, 0.8)
## Сколько шагов физики ждать, пока уляжется (60 в секунду).
const SETTLE_STEPS := 420
## Наклон, при котором тело считается перевернувшимся (одиночное / в груде), °.
const MAX_TILT := 35.0
const MAX_TILT_HEAP := 60.0
## Доводка по вершинам не поднимает тело выше этого (иначе оно застряло в чём-то — попытка не годится), м.
const MAX_LIFT := 0.15
## Слой временной копии тела при доводке по вершинам.
const TEMP_LAYER := 1 << 21
## Вершины тела не глубже этого в опору, м.
const PEN := 0.009

var _lvl: Node3D
var _vc
var _cp: CorpsePlacer
## Вершины уже улёгшихся тел (мир): не должны входить в следующее.
var _frozen_verts := PackedVector3Array()
var _frozen_rids: Array[RID] = []
## Улёгшиеся тела: [меш, трансформ, rid].
var _frozen: Array = []


func _initialize() -> void:
	if OS.get_cmdline_user_args().has("--poses"):
		_poses()
	else:
		_bake()


# ─── Запекание ───────────────────────────────────────────────────────────────

func _bake() -> void:
	await process_frame
	CorpsePlacer.bake_mode = true
	SceneLog.enabled = true
	SceneLog.clear()
	root.get_node("/root/GameState").intro_done = true
	_lvl = (load("res://scenes/levels/level_1_western_street.tscn") as PackedScene).instantiate()
	root.add_child(_lvl)
	for i in 5:
		await process_frame
	paused = false
	SceneLog.enabled = false
	var specs: Array = CorpsePlacer.bake_specs.duplicate(true)
	CorpsePlacer.bake_mode = false
	print("Тел к запеканию: %d" % specs.size())
	# Видимая геометрия и предметы (без плоского: кровь и пыль телу не опора)
	var entries := []
	for e: Array in SceneLog.entries:
		if e[0] != "" and P.PROPS.get(e[0], {}).get("flat", false):
			continue
		entries.append(e)
	var nodes := []
	_collect(_lvl, nodes)
	_vc = VC.new()
	_vc.build(_lvl, entries, nodes)
	# Уровневые коллизии (слой 1) не нужны: опора — видимое
	var placer: PropPlacer = _lvl.get("_placer")
	var cp := CorpsePlacer.new(placer)
	_cp = cp
	for i in 3:
		await physics_frame
	var out := {}
	var heap_i := 0
	for sp: Array in specs:
		var id: String = sp[0]
		var spec: Dictionary = sp[1]
		var res: Dictionary = await _drop(cp, id, spec, heap_i)
		if spec.get("heap", false):
			heap_i += 1
		if res.is_empty():
			print("  %s (%s): НЕ ЛЕГЛО" % [id, spec.get("label", "")])
			continue
		out[id] = res
		print("  %s %-34s %s" % [id, spec.get("label", ""), res.note])
	if OS.get_cmdline_user_args().has("--debug"):
		for fb: Array in _frozen:
			print("  в конце: касаний ", _contacts(fb[0], fb[1], fb[2]), " у ", (fb[1] as Transform3D).origin)
	CorpsePlacer.free_models()
	if out.size() != specs.size():
		push_error("Неполное запекание, прежний файл сохранён")
		quit(1)
		return
	_write(out)
	print("Записано: %s (%d тел)" % [OUT, out.size()])
	quit()


## Уронить тело и дождаться, пока уляжется. {model, pose, xf, note} или {}.
func _drop(cp: CorpsePlacer, id: String, spec: Dictionary, heap_i: int) -> Dictionary:
	var model: String = spec.get("model", "townsman")
	var pose := CorpsePlacer.pose_of(spec)
	var pm := CorpsePlacer.pose_mesh(model, pose)
	var anchor: String = P.POSES[pose].get("anchor", "floor")
	var heap: bool = spec.get("heap", false)
	var at: Vector3 = spec.at
	var heading: float = spec.get("head", NAN)
	var side: Vector3 = spec.get("side", Vector3.ZERO)
	var note := ""
	var yaw := 0.0
	# Место и поворот
	if spec.has("root_xf"):
		# Затоптанные во вступлении: где кончился root motion падения, головой по ходу бега
		var rxf: Transform3D = spec.root_xf
		at = rxf.origin
		yaw = rxf.basis.get_euler().y
	elif anchor == "wall_sit":
		var w := cp._nearest_wall(at, side)
		if not w.is_empty():
			var n: Vector3 = w.normal
			# Спиной к стене: «вперёд» позы (ноги) — от стены
			var knee: Vector3 = (pm.bones.LeftFoot + pm.bones.RightFoot) * 0.5 - (pm.bones.Hips as Vector3)
			var pose_fwd := atan2(-knee.x, -knee.z)
			yaw = atan2(-n.x, -n.z) - pose_fwd
			# Таз — так, чтобы самая задняя точка тела была в 3 см от стены
			var back := INF
			var b := Basis(Vector3.UP, yaw)
			var hips: Vector3 = pm.bones.Hips
			for v: Vector3 in (pm.mesh as ArrayMesh).surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
				back = minf(back, (b * (v - Vector3(hips.x, 0.0, hips.z))).dot(n))
			at = Vector3(w.pos.x, at.y, w.pos.z) + n * (0.03 - back)
	else:
		yaw = 0.0 if is_nan(heading) else heading - float(pm.head_yaw)
		if anchor == "doorway" and side != Vector3.ZERO:
			yaw = atan2(-side.x, -side.z) - float(pm.head_yaw)
		if anchor == "floor" and not spec.get("fixed", false) and not heap:
			var w := cp._nearest_wall(at, Vector3.ZERO, 2.5)
			if not w.is_empty():
				var d := Vector2(w.pos.x - at.x, w.pos.z - at.z).length()
				if d > 1.1:
					var target := Vector3(w.pos.x, at.y, w.pos.z) + (w.normal as Vector3) * 0.5
					note = "к стене на %.1f м; " % at.distance_to(target)
					at = target
	# Попытки: поворот ±10…30° и сдвиг до 15 см — первая, где тело в начале ни во что не входит и легло, не
	# перевернувшись (одиночное — наклон до MAX_TILT, в груде — до MAX_TILT_HEAP и не скатилось дальше 0,8 м)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(id)
	var tries := []
	for k in 9:
		var dyaw := 0.0 if k == 0 else deg_to_rad(10.0 * ((k + 1) / 2) * (1 if k % 2 else -1))
		var sh := Vector3.ZERO if k < 3 else Vector3(rng.randf_range(-0.15, 0.15), 0.0, rng.randf_range(-0.15, 0.15))
		if heap and k > 0:
			sh *= 2.0
		tries.append([dyaw, sh])
	# Не вышло в заданную сторону — любая другая (через 45°): тело в тесном месте ложится вдоль прохода
	for k in range(1, 8):
		tries.append([deg_to_rad(45.0 * k), Vector3.ZERO])
	# Сначала ровное место для уже уложенных конечностей. Капсулы при
	# свободном падении способны снова поднять голову и обе ступни.
	if not heap:
		var space := _lvl.get_world_3d().direct_space_state
		for radius in [0.0, 0.3, 0.6, 0.9, 1.2]:
			for j in (1 if radius == 0.0 else 8):
				var center: Vector3 = at + Vector3.RIGHT.rotated(Vector3.UP, j * PI / 4.0) * radius
				var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(center + Vector3.UP * 0.45, center + Vector3.DOWN, VC.GEO_LAYER))
				if hit.is_empty():
					continue
				center.y = hit.position.y + 0.001
				for t: Array in tries:
					var trial := Transform3D(Basis(Vector3.UP, yaw + t[0]), center + t[1])
					var supported: bool = pm.support.size() == 6
					for part in pm.support:
						var pt: Vector3 = trial * pm.support[part]
						if space.intersect_ray(PhysicsRayQueryParameters3D.create(pt + Vector3.UP * 0.009, pt + Vector3.DOWN * 0.01, VC.GEO_LAYER)).is_empty():
							supported = false
							break
					if supported and _penetration(pm.mesh, trial) <= PEN and _contacts(pm.mesh, trial) >= 4:
						_freeze(pm.mesh, trial, id)
						return {"model": model, "pose": pose, "xf": trial, "note": "опора всех частей, сдвиг %.2f" % radius}
		push_error("Не нашлось ровного места для " + id)
		return {}
	var best: Dictionary = {}
	for t: Array in tries:
		var r: Dictionary = await _try_drop(pm, at + (t[1] as Vector3), yaw + float(t[0]), heap, rng)
		if r.is_empty():
			if OS.get_cmdline_user_args().has("--debug"):
				print("    попытка %s: входит в стену / нет опоры" % str(t))
			continue
		# Видимые вершины: не глубже PEN в опору; до касания (капсулы чуть толще меша); наклоном — до 3+ касаний
		var fxf: Transform3D = _vertex_fit(pm.mesh, r.xf, heap)
		if fxf.origin.y - (r.xf as Transform3D).origin.y > MAX_LIFT:
			if OS.get_cmdline_user_args().has("--debug"):
				print("    попытка %s: вытолкнуло вверх на %.2f м" % [str(t), fxf.origin.y - (r.xf as Transform3D).origin.y])
			continue
		fxf = _contact_fit(pm.mesh, fxf, pm.bones.Hips)
		fxf = _vertex_fit(pm.mesh, fxf, heap, true)
		r.xf = fxf
		r.contacts = _contacts(pm.mesh, fxf)
		r.pen = _penetration(pm.mesh, fxf)
		# В груде: новое тело не должно лишать опоры уже лежащие (лечь под их свисающую руку)
		r.broke = 0
		if heap:
			var rid: RID = _vc.add_body(pm.mesh, fxf, "_temp")
			var wab: AABB = fxf * (pm.mesh as ArrayMesh).get_aabb()
			for fb: Array in _frozen:
				if ((fb[1] as Transform3D) * (fb[0] as ArrayMesh).get_aabb()).grow(0.1).intersects(wab):
					if _contacts(fb[0], fb[1], fb[2]) < 4:
						r.broke += 1
			_vc.remove_body(rid)
		var ok: bool = r.tilt <= (MAX_TILT_HEAP if heap else MAX_TILT) and (not heap or r.moved <= 0.8) and r.contacts >= 4 \
			and r.pen <= PEN + 0.001 and r.broke == 0
		if OS.get_cmdline_user_args().has("--debug"):
			print("    попытка %s: наклон %.0f° сдвиг %.2f касаний %d вход %.1f см" % [str(t), r.tilt, r.moved, r.contacts, r.pen * 100.0])
		var score: float = r.tilt + (0.0 if r.contacts >= 3 else 100.0) + r.pen * 10000.0 + r.broke * 100.0
		if best.is_empty() or (ok and not best.ok) or (ok == best.ok and score < best.score):
			best = r
			best.ok = ok
			best.try = t
			best.score = score
		if ok:
			break
	if best.is_empty():
		return {}
	var fxf: Transform3D = best.xf
	# Улёгшееся тело — опора для следующих: видимый меш неподвижным треугольником
	_freeze(pm.mesh, fxf, id)
	if absf(float(best.try[0])) > 0.01 or (best.try[1] as Vector3) != Vector3.ZERO:
		note += "попытка: поворот %+.0f°, сдвиг %.2f м; " % [rad_to_deg(float(best.try[0])), (best.try[1] as Vector3).length()]
	note += "поза %s, сдвиг %.2f м, наклон %.0f°, касаний %d%s" % [pose, best.moved, best.tilt, best.contacts,
		"" if best.ok else " (лучшее из попыток)"]
	return {"model": model, "pose": pose, "xf": fxf, "note": note}


## Одна попытка: поставить тело в at с поворотом yaw над опорой и уронить. {xf, tilt, moved} или {} (в начале входит
## во что-то или под ним нет опоры).
func _try_drop(pm: Dictionary, at: Vector3, yaw: float, heap: bool, rng: RandomNumberGenerator) -> Dictionary:
	var basis := Basis(Vector3.UP, yaw)
	var space := _lvl.get_world_3d().direct_space_state
	var verts: PackedVector3Array = (pm.mesh as ArrayMesh).surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var hips_l: Vector3 = pm.bones.Hips
	var off := Vector3(-hips_l.x, 0.0, -hips_l.z)
	# Высота: самая нижняя точка тела — на DROP над опорой под ней (груда — выше)
	var top := -INF
	for k in range(0, verts.size(), 7):
		var w2 := basis * (verts[k] + off) + Vector3(at.x, 0.0, at.z)
		# Луч сверху — не выше перемычки двери и навеса: опора ищется у земли (груда — до 1,5 м над полом)
		var q := PhysicsRayQueryParameters3D.create(Vector3(w2.x, at.y + (1.5 if heap else 0.9), w2.z), Vector3(w2.x, at.y - 1.5, w2.z),
			VC.GEO_LAYER | VC.PROP_LAYER | BODY_LAYER)
		var hit := space.intersect_ray(q)
		if not hit.is_empty():
			top = maxf(top, (hit.position as Vector3).y - verts[k].y)
	if top == -INF:
		return {}
	var drop := DROP if not heap else rng.randf_range(DROP_HEAP.x, DROP_HEAP.y)
	var xf := Transform3D(basis, Vector3(at.x, top + drop, at.z) + basis * off)
	var body := _make_body(pm)
	# В начале ни одна капсула ни во что не входит (иначе физика выстрелит телом): капсулы бывают чуть ниже меша —
	# поднять до 0,4 м; не вышло (упирается в стену, косяк) — попытка не годится
	# Упирается в стену — отодвинуть от неё (до 0,5 м) и снова поднимать
	var away := Vector3.ZERO
	var wall: Dictionary = _cp._nearest_wall(at, Vector3.ZERO, 1.8)
	if not wall.is_empty():
		away = wall.normal
	var found := false
	for push: float in [0.0, 0.08, 0.16, 0.25, 0.35, 0.5]:
		for lift in (41 if heap else 21):
			var o := xf.origin + away * push + Vector3.UP * 0.02 * lift
			var hit := false
			for cs: CollisionShape3D in body.get_children():
				var q := PhysicsShapeQueryParameters3D.new()
				q.shape = cs.shape
				q.transform = Transform3D(xf.basis, o) * cs.transform
				q.collision_mask = VC.GEO_LAYER | VC.PROP_LAYER | BODY_LAYER
				if not space.intersect_shape(q, 1).is_empty():
					hit = true
					break
			if not hit:
				xf.origin = o
				found = true
				break
		if found:
			break
	if not found:
		if OS.get_cmdline_user_args().has("--debug"):
			for cs: CollisionShape3D in body.get_children():
				var q := PhysicsShapeQueryParameters3D.new()
				q.shape = cs.shape
				q.transform = xf * cs.transform
				q.collision_mask = VC.GEO_LAYER | VC.PROP_LAYER | BODY_LAYER
				for h: Dictionary in space.intersect_shape(q, 4):
					print("      входит в: ", _vc._rid_label.get(h.rid, "?"), " капсулой у ", (xf * cs.transform).origin)
		body.free()
		return {}
	_lvl.add_child(body)
	body.global_transform = xf
	var still := 0
	for step in SETTLE_STEPS:
		await physics_frame
		if body.linear_velocity.length() < 0.01 and body.angular_velocity.length() < 0.02:
			still += 1
			if still > 30:
				break
		else:
			still = 0
	var fxf := body.global_transform
	_lvl.remove_child(body)
	body.free()
	var moved := Vector2(fxf.origin.x - xf.origin.x, fxf.origin.z - xf.origin.z).length()
	var tilt := rad_to_deg(acos(clampf(fxf.basis.y.normalized().dot(xf.basis.y.normalized()), -1.0, 1.0)))
	return {"xf": fxf, "tilt": tilt, "moved": moved}


func _make_body(pm: Dictionary) -> RigidBody3D:
	var body := RigidBody3D.new()
	body.mass = 60.0
	body.collision_layer = BODY_LAYER
	body.collision_mask = VC.GEO_LAYER | VC.PROP_LAYER | BODY_LAYER
	body.linear_damp = 0.6
	body.angular_damp = 3.0
	body.can_sleep = true
	var pmat := PhysicsMaterial.new()
	pmat.friction = 1.0
	pmat.bounce = 0.0
	body.physics_material_override = pmat
	for c: Array in pm.capsules:
		var a: Vector3 = c[0]
		var b: Vector3 = c[1]
		var r: float = c[2]
		var cs := CollisionShape3D.new()
		var len := a.distance_to(b)
		if len < 0.01:
			var sph := SphereShape3D.new()
			sph.radius = r
			cs.shape = sph
			cs.position = (a + b) * 0.5
		else:
			var cap := CapsuleShape3D.new()
			cap.radius = r
			cap.height = len + r * 2.0
			cs.shape = cap
			var y := (b - a) / len
			var x := y.cross(Vector3.FORWARD if absf(y.z) < 0.9 else Vector3.RIGHT).normalized()
			cs.transform = Transform3D(Basis(x, y, x.cross(y)), (a + b) * 0.5)
		body.add_child(cs)
	return body


## По вершинам: сколько ушло в опору (геометрия, предметы, уже лежащие тела) — поднять на столько минус PEN; если
## всё висит — опустить до касания. Опора под вершиной — луч вниз; «ушло» — точка внутри замкнутого объёма.
func _vertex_fit(mesh: ArrayMesh, xf: Transform3D, heap: bool, lift_only := false) -> Transform3D:
	var verts: PackedVector3Array = mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var space := _lvl.get_world_3d().direct_space_state
	var mask := VC.GEO_LAYER | VC.PROP_LAYER | VC.BODY_LAYER
	# Это тело — временно треугольниками на своём слое: уже лежащие тела могут войти в него (тонкая рука нижнего
	# целиком внутри туловища верхнего), а не только оно в них
	var temp := StaticBody3D.new()
	temp.collision_layer = TEMP_LAYER
	temp.collision_mask = 0
	var tcs := CollisionShape3D.new()
	var tsh := ConcavePolygonShape3D.new()
	tsh.backface_collision = true
	tsh.set_faces(mesh.get_faces())
	tcs.shape = tsh
	temp.add_child(tcs)
	_vc.holder.add_child(temp)
	_vc._rid_faces[temp.get_rid()] = mesh.get_faces()
	_vc._rid_label[temp.get_rid()] = "_temp"
	var ab := mesh.get_aabb()
	for _pass in 8:
		temp.global_transform = xf
		var tf: PackedVector3Array = mesh.get_faces()
		for i in tf.size():
			tf[i] = xf * tf[i]
		_vc._rid_faces[temp.get_rid()] = tf
		var deepest := 0.0
		var inv := xf.affine_inverse()
		for fi in _frozen_verts.size():
			var fv := _frozen_verts[fi]
			var l := inv * fv
			if ab.grow(0.02).has_point(l):
				# Как в проверке: внутри по всем видимым объёмам, и ближайшая стенка — у этого тела
				var r2: Dictionary = _vc.inside(fv, TEMP_LAYER | VC.GEO_LAYER | VC.PROP_LAYER | VC.BODY_LAYER, _frozen_rids[fi])
				if r2.what == "_temp":
					deepest = maxf(deepest, float(r2.depth))
		var min_gap := INF
		for k in verts.size():
			var w := xf * verts[k]
			var r: Dictionary = _vc.inside(w, mask, RID())
			deepest = maxf(deepest, r.depth)
			var q := PhysicsRayQueryParameters3D.create(w + Vector3.UP * 0.005, w + Vector3.DOWN * 0.5, mask)
			var hit := space.intersect_ray(q)
			if not hit.is_empty():
				min_gap = minf(min_gap, w.y - (hit.position as Vector3).y)
		if deepest > PEN:
			xf.origin.y += deepest - PEN * 0.5
			continue
		elif not lift_only and min_gap != INF and min_gap > 0.002 and min_gap < 0.3:
			xf.origin.y -= min_gap - 0.002
		else:
			break
	_vc._rid_faces.erase(temp.get_rid())
	_vc.holder.remove_child(temp)
	temp.free()
	return xf


## Доводка до 3+ касаний: капсулы — не меш, после физики меш касается опоры в 1–2 точках. Наклон до ±12° вокруг таза
## и высота: больше всего вершин в пределах 1 см от опоры под ними (разнесённых), ни одна не глубже PEN.
func _contact_fit(mesh: ArrayMesh, xf: Transform3D, hips_l: Vector3) -> Transform3D:
	var verts: PackedVector3Array = mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var space := _lvl.get_world_3d().direct_space_state
	var mask := VC.GEO_LAYER | VC.PROP_LAYER | VC.BODY_LAYER
	var lo := INF
	for v in verts:
		lo = minf(lo, (xf * v).y)
	# Опора под нижними вершинами (по одной на точку, с шагом)
	var pts := []
	var sup := []
	var seen := {}
	for k in verts.size():
		var w := xf * verts[k]
		var key := Vector3i(roundi(w.x * 100.0), roundi(w.y * 100.0), roundi(w.z * 100.0))
		if seen.has(key):
			continue
		seen[key] = true
		var q := PhysicsRayQueryParameters3D.create(w + Vector3.UP * 0.03, w + Vector3.DOWN * 0.4, mask)
		var hit := space.intersect_ray(q)
		if hit.is_empty() or w.y - (hit.position as Vector3).y > 0.15:
			continue
		pts.append(verts[k])
		sup.append((hit.position as Vector3).y)
	if pts.size() < 3:
		return xf
	var pivot := xf * hips_l
	var best := xf
	var best_n := -1
	var best_t := INF
	for ax in range(-12, 13):
		for az in range(-12, 13):
			var r := Basis(Vector3.RIGHT, deg_to_rad(ax)) * Basis(Vector3.BACK, deg_to_rad(az))
			var t := Transform3D(r * xf.basis, pivot + r * (xf.origin - pivot))
			var dy := -INF
			var ys := PackedFloat32Array()
			ys.resize(pts.size())
			for i in pts.size():
				var y := (t * (pts[i] as Vector3)).y
				ys[i] = y
				dy = maxf(dy, float(sup[i]) - y)
			dy -= PEN * 0.8
			var n := 0
			var a := Vector2(INF, INF)
			var b := Vector2(-INF, -INF)
			for i in pts.size():
				var g := ys[i] + dy - float(sup[i])
				if g <= 0.009:
					n += 1
					var w := t * (pts[i] as Vector3)
					a = Vector2(minf(a.x, w.x), minf(a.y, w.z))
					b = Vector2(maxf(b.x, w.x), maxf(b.y, w.z))
			if n >= 3 and (b - a).length() < 0.05:
				n = 2
			var tilt := absf(ax) + absf(az)
			if n > best_n or (n == best_n and tilt < best_t):
				best_n = n
				best_t = tilt
				best = Transform3D(t.basis, t.origin + Vector3.UP * dy)
	return best


## Насколько видимые меши входят друг в друга (как в проверке): вершины этого тела — в геометрию, предметы и тела,
## и вершины уже лежащих тел — в это. Глубина, м.
func _penetration(mesh: ArrayMesh, xf: Transform3D) -> float:
	var deepest := 0.0
	for v: Vector3 in mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
		deepest = maxf(deepest, float(_vc.inside(xf * v, VC.GEO_LAYER | VC.PROP_LAYER | VC.BODY_LAYER, RID()).depth))
	var rid: RID = _vc.add_body(mesh, xf, "_temp")
	var inv := xf.affine_inverse()
	var ab := mesh.get_aabb().grow(0.02)
	for fi in _frozen_verts.size():
		if ab.has_point(inv * _frozen_verts[fi]):
			var r: Dictionary = _vc.inside(_frozen_verts[fi], VC.GEO_LAYER | VC.PROP_LAYER | VC.BODY_LAYER, _frozen_rids[fi])
			if r.what == "_temp":
				deepest = maxf(deepest, float(r.depth))
	_vc.remove_body(rid)
	return deepest


## Касания, как в проверке (tools/tests/visible_check.gd): вершины, под которыми опора не дальше 1 см; 0, если все они
## в одном месте (разнос меньше 4 см).
func _contacts(mesh: ArrayMesh, xf: Transform3D, exclude := RID()) -> int:
	var space := _lvl.get_world_3d().direct_space_state
	var pts := []
	var seen := {}
	for v: Vector3 in mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
		var w := xf * v
		# Одна точка — один раз (у меша вершины на швах развёртки повторяются), как в проверке
		var key := Vector3i(roundi(w.x * 500.0), roundi(w.y * 500.0), roundi(w.z * 500.0))
		if seen.has(key):
			continue
		seen[key] = true
		var q := PhysicsRayQueryParameters3D.create(w + Vector3.UP * 0.012, w + Vector3.DOWN * 0.6,
			VC.GEO_LAYER | VC.PROP_LAYER | VC.BODY_LAYER, [exclude] if exclude.is_valid() else [])
		var hit := space.intersect_ray(q)
		if not hit.is_empty() and w.y - (hit.position as Vector3).y <= 0.01:
			pts.append(w)
	var spread := 0.0
	for a: Vector3 in pts:
		for b: Vector3 in pts:
			spread = maxf(spread, Vector2(a.x - b.x, a.z - b.z).length())
			if spread >= 0.04:
				return pts.size()
	return 0


func _freeze(mesh: ArrayMesh, xf: Transform3D, id: String) -> void:
	var rid: RID = _vc.add_body(mesh, xf, id)
	_frozen.append([mesh, xf, rid])
	var seen := {}
	for v: Vector3 in mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
		var w := xf * v
		var k := Vector3i(roundi(w.x * 500.0), roundi(w.y * 500.0), roundi(w.z * 500.0))
		if not seen.has(k):
			seen[k] = true
			_frozen_verts.append(w)
			_frozen_rids.append(rid)


func _collect(n: Node, acc: Array) -> void:
	if n is MeshInstance3D and n.has_meta("placed_by") and String(n.get_meta("placed_by")) in ["prop_placer", "physics"]:
		acc.append(n)
	for c in n.get_children():
		_collect(c, acc)


func _write(out: Dictionary) -> void:
	var lines := PackedStringArray()
	lines.append("extends RefCounted")
	lines.append("## Тела уровня 1, запечённые физикой (tools/models/bake_corpses.gd — не править руками, перезапустить).")
	lines.append("## id: \"c:N\" — CORPSES, \"f:N\" — затоптанные INTRO.falls.")
	lines.append("## model, pose (data/props.gd POSES), xf — трансформ меша позы (scripts/corpse_placer.gd: pose_mesh).")
	lines.append("const BODIES := {")
	var keys := out.keys()
	keys.sort()
	for id: String in keys:
		var r: Dictionary = out[id]
		var xf: Transform3D = r.xf
		var b := xf.basis
		lines.append("\t\"%s\": {\"model\": \"%s\", \"pose\": \"%s\", \"xf\": Transform3D(Vector3(%.5f, %.5f, %.5f), Vector3(%.5f, %.5f, %.5f), Vector3(%.5f, %.5f, %.5f), Vector3(%.4f, %.4f, %.4f))}," % [
			id, r.model, r.pose, b.x.x, b.x.y, b.x.z, b.y.x, b.y.y, b.y.z, b.z.x, b.z.y, b.z.z, xf.origin.x, xf.origin.y, xf.origin.z])
	lines.append("}")
	var f := FileAccess.open(OUT, FileAccess.WRITE)
	f.store_string("\n".join(lines) + "\n")
	f.close()


# ─── Позы кадрами ────────────────────────────────────────────────────────────

func _poses() -> void:
	await process_frame
	root.content_scale_size = Vector2i(480, 360)
	var args := OS.get_cmdline_user_args()
	var dir := "res://docs/qa/polish7/poses"
	var models := ["townsman", "hero"]
	# -- --poses --models soldier,old_man --dir res://docs/qa/polish9/poses (полировка демо 9: новые модели)
	if args.find("--models") >= 0:
		models = Array(args[args.find("--models") + 1].split(","))
	if args.find("--dir") >= 0:
		dir = args[args.find("--dir") + 1]
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(dir))
	var scene := Node3D.new()
	root.add_child(scene)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.35, 0.37, 0.4)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.7, 0.7, 0.7)
	scene.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(deg_to_rad(-55), deg_to_rad(30), 0)
	scene.add_child(sun)
	var floor_mi := MeshInstance3D.new()
	var pl := PlaneMesh.new()
	pl.size = Vector2(8, 8)
	floor_mi.mesh = pl
	var fm := StandardMaterial3D.new()
	fm.albedo_color = Color(0.55, 0.52, 0.46)
	floor_mi.material_override = fm
	scene.add_child(floor_mi)
	RenderingServer.global_shader_parameter_set("psx_fog_start", 100.0)
	RenderingServer.global_shader_parameter_set("psx_fog_end", 200.0)
	var cam := Camera3D.new()
	scene.add_child(cam)
	cam.current = true
	var mi := MeshInstance3D.new()
	scene.add_child(mi)
	for pose: String in P.POSES:
		for model: String in models:
			var pm := CorpsePlacer.pose_mesh(model, pose)
			mi.mesh = pm.mesh
			mi.material_override = CharacterModel.material(model)
			mi.rotation.y = -float(pm.head_yaw) + PI * 0.5   # голова вправо в кадре
			var c: Vector3 = (pm.mesh as ArrayMesh).get_aabb().get_center()
			for view: Array in [["side", Vector3(0.0, 0.5, 2.6)], ["top", Vector3(1.6, 2.2, 1.6)]]:
				cam.global_position = Vector3(0.0, c.y, 0.0) + (view[1] as Vector3)
				cam.look_at(Vector3(0.0, c.y * 0.6, 0.0))
				for i in 4:
					await process_frame
				await RenderingServer.frame_post_draw
				root.get_viewport().get_texture().get_image().save_png(
					ProjectSettings.globalize_path("%s/%s_%s_%s.png" % [dir, pose, model, view[0]]))
	CorpsePlacer.free_models()
	print("Позы сняты: %s" % dir)
	quit()
