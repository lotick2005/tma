class_name CorpsePlacer
extends RefCounted
## Тела (полировка демо 6, CLAUDE.md §6): модели горожан и героя в позах гибели, через тот же расстановщик, что
## и предметы (PropPlacer). Поза — от места и того, как человек погиб (data/props.gd DEATHS → POSES → анимации):
##  1. для места (anchor: floor, wall_sit, doorway, stairs, under_stairs, corner) — точка таза и куда голова;
##     «посреди» мостовой (до стены дальше WALL_NEAR) — сдвиг к ближайшей стене до WALL_SHIFT м, в отчёт;
##  2. анимация гибели прогоняется, берётся кадр, где тело уже легло (скорость таза ≈ 0), а не просто последний;
##     если тело в нём упирается в стену или мебель — другая анимация, потом поворот ±30°;
##  3. подгонка: тело опускается так, что самая нижняя точка касается пола (ничто не уходит под пол), наклоняется
##     по рельефу (ступени, порог); потом кости: кисти, ступни и голова опускаются на опору (пол, своё или чужое тело),
##     у стены — спина и затылок к стене; только после этого поза запекается в статичный меш;
##  4. вместе с телом — его история (лужа, брызги на стене, полоса волочения, предмет рядом) через PropPlacer.
## Груда («место, куда сложили мёртвых»): тела по очереди снизу вверх, каждое ложится на пол или на нижние
## (сферы по костям), без пересечений больше HEAP_PEN и без висящих.
## Отчёт — lines (где, поза, история, что сдвинуто); точки опоры — debug_points (панель 0 → «Точки опоры тел»).

const P := preload("res://data/props.gd")
## Точки опоры и сферы тела: [кость, радиус м] — по ним тело ложится на пол и на другие тела.
const SPHERES := [["Hips", 0.12], ["Spine", 0.12], ["Chest", 0.12], ["UpperChest", 0.12], ["Head", 0.1],
	["LeftUpperArm", 0.06], ["LeftLowerArm", 0.05], ["LeftHand", 0.04], ["RightUpperArm", 0.06],
	["RightLowerArm", 0.05], ["RightHand", 0.04], ["LeftUpperLeg", 0.08], ["LeftLowerLeg", 0.06], ["LeftFoot", 0.05],
	["RightUpperLeg", 0.08], ["RightLowerLeg", 0.06], ["RightFoot", 0.05]]
## Точки опоры (для отладки и проверки): голова, таз, кисти, ступни.
const SUPPORT := ["Head", "Hips", "LeftHand", "RightHand", "LeftFoot", "RightFoot"]
## Подгонка костей, по порядку: [кость, которую поворачиваем, кости, чьи вершины должны лечь на опору, предел °].
## Сначала корпус (голова не висит в воздухе), потом руки и ноги целиком (локоть и колено — на пол, не в пол), потом
## нижние звенья (кисть, ступня). Ось поворота — чтобы середина этих вершин шла вниз (или вверх, если ушли в пол).
const UPPER := ["Spine", "Chest", "UpperChest", "Neck", "Head", "LeftShoulder", "RightShoulder"]
const LIMBS := [["Chest", UPPER, 12.0], ["Neck", ["Neck", "Head"], 35.0],
	["LeftUpperArm", ["LeftUpperArm", "LeftLowerArm", "LeftHand", "*LeftFingers"], 35.0],
	["RightUpperArm", ["RightUpperArm", "RightLowerArm", "RightHand", "*RightFingers"], 35.0],
	["LeftLowerArm", ["LeftLowerArm", "LeftHand", "*LeftFingers"], 50.0],
	["RightLowerArm", ["RightLowerArm", "RightHand", "*RightFingers"], 50.0],
	["LeftUpperLeg", ["LeftUpperLeg", "LeftLowerLeg", "LeftFoot", "LeftToes"], 20.0],
	["RightUpperLeg", ["RightUpperLeg", "RightLowerLeg", "RightFoot", "RightToes"], 20.0],
	["LeftLowerLeg", ["LeftLowerLeg", "LeftFoot", "LeftToes"], 45.0],
	["RightLowerLeg", ["RightLowerLeg", "RightFoot", "RightToes"], 45.0]]
## Конец кости висит, если до опоры дальше этого, м; сквозь пол и стены — не глубже этого, м.
const HANG_TOL := 0.03
const PEN_TOL := 0.03
## В груде тела могут вдавливаться друг в друга не больше чем на это, м.
const HEAP_PEN := 0.05
## «Посреди»: до стены дальше WALL_NEAR м — сдвиг к ней до WALL_SHIFT м (таз ложится в WALL_KEEP м от стены).
const WALL_NEAR := 1.1
const WALL_SHIFT := 2.0
const WALL_KEEP := 0.5
## Тело легло: таз до конца анимации не сдвигается больше чем на это, м.
const SETTLE_TOL := 0.06

## Точки опоры поставленных тел (мир) и цвет: для панели 0. Обновляется при каждой сборке уровня.
static var debug_points: Array = []
## Поставленные тела: [подпись, точка таза (мир), в груде] — для отладки и проверочных кадров.
static var placed_bodies: Array = []

var placer: PropPlacer
var world: PlaceWorld
## Отчёт: строка на тело.
var lines := PackedStringArray()
var visible_count := 0
## Сферы уже поставленных тел (для груды): [центр, радиус].
var _heap_spheres: Array = []
## Сферы груды рядом с телом, которое сейчас кладётся (до 1,6 м от точки).
var _near_spheres: Array = []
var _models := {}
var _arrays := {}
var _settle_cache := {}
var _floor_cache := {}


func _init(prop_placer: PropPlacer) -> void:
	placer = prop_placer
	world = prop_placer.world
	debug_points.clear()
	placed_bodies.clear()


## Поставить тело. spec:
##   model — townsman / townswoman / hero; death — как погиб (DEATHS) или pose — поза (POSES);
##   at — примерная точка таза (мир); head — куда голова (рад, как поворот предметов: 0 — на север; NAN — как выйдет);
##   anchor — место (по умолчанию из позы); side — направление к стене / на улицу (Vector3);
##   dye — краска одежды (Color), ash — пепел; fixed — не двигать к стене (затоптанные во вступлении);
##   anim — одна анимация вместо списка; origin_root — точка = конец root motion (а не таз);
##   story — {pool: "head"/"body", splash: true, drag: [°, м], item: вид}; label — подпись; heap — в груду.
## Вернёт {xf, mesh, head (мир)} или {}.
func place_body(spec: Dictionary) -> Dictionary:
	var model: String = spec.get("model", "townsman")
	var anims := _anims_for(spec)
	var anchor: String = spec.get("anchor", P.POSES.get(_pose_of(spec), {}).get("anchor", "floor"))
	var at: Vector3 = spec.at
	var heading: float = spec.get("head", NAN)
	_near_spheres.clear()
	for sp: Array in _heap_spheres:
		if Vector2((sp[0] as Vector3).x - at.x, (sp[0] as Vector3).z - at.z).length() < 1.6:
			_near_spheres.append(sp)
	var note := ""
	_floor_cache.clear()
	# Место
	var side: Vector3 = spec.get("side", Vector3.ZERO)
	match anchor:
		"wall_sit", "corner":
			var w := _nearest_wall(at, side)
			if not w.is_empty():
				var n: Vector3 = w.normal
				side = -n
				at = Vector3(w.pos.x, at.y, w.pos.z) + n * 0.32
				heading = atan2(-n.x, -n.z)   # «вперёд» (ноги) — от стены
				if anchor == "corner":
					var w2 := _nearest_wall(at, Vector3(n.z, 0, -n.x))
					if not w2.is_empty():
						at += (w2.normal as Vector3) * maxf(0.0, 0.45 - at.distance_to(w2.pos))
		"doorway":
			# side — на улицу: голова и рука на улице, ноги в доме, таз на пороге
			if side != Vector3.ZERO:
				heading = atan2(-side.x, -side.z)
		"floor", "under_stairs", "stairs":
			if not spec.get("fixed", false) and not spec.get("heap", false):
				var w := _nearest_wall(at, Vector3.ZERO, WALL_SHIFT + WALL_KEEP)
				if not w.is_empty():
					var d := Vector2(w.pos.x - at.x, w.pos.z - at.z).length()
					if d > WALL_NEAR:
						var n: Vector3 = w.normal
						var target := Vector3(w.pos.x, at.y, w.pos.z) + n * WALL_KEEP
						note = "сдвинуто к стене на %.1f м" % at.distance_to(target)
						at = target
				else:
					note = "стены ближе %.1f м нет — лежит посреди" % (WALL_SHIFT + WALL_KEEP)
	# Перебор: анимации × поворот (0, +30°, −30°)
	var best: Dictionary = {}
	var turns := [0.0] if spec.get("fixed", false) else [0.0, deg_to_rad(30.0), deg_to_rad(-30.0)]
	for turn: float in turns:
		for a: String in anims:
			var cand := _try(model, a, at, heading + turn if not is_nan(heading) else NAN, anchor, side, spec)
			if cand.is_empty():
				continue
			if best.is_empty() or cand.hits < best.hits:
				best = cand
			if cand.hits == 0:
				break
		if not best.is_empty() and best.hits == 0:
			break
	if best.is_empty():
		lines.append("тело %s у %s — не встало (нет пола)" % [spec.get("label", model), placer._where(at)])
		return {}
	var skel: Skeleton3D = best.skel
	# Поза лучшего кандидата (перебор мог оставить скелет в другой)
	_set_pose(skel, best.anim, best.t)
	# Упирается в стену — отодвинуть от неё до 0,4 м
	if best.hits > 0:
		var w := _nearest_wall((best.xf as Transform3D).origin, Vector3.ZERO, 1.2)
		if not w.is_empty():
			var start: Transform3D = best.xf
			for d: float in [0.05, 0.1, 0.15, 0.2, 0.3, 0.4, 0.5]:
				var t2 := start
				t2.origin += (w.normal as Vector3) * d
				best.xf = t2
				best.hits = _wall_hits(skel, best)
				if best.hits == 0:
					note += ("; " if note != "" else "") + "отодвинуто от стены на %.1f м" % d
					break
			if best.hits > 0:
				best.xf = start
	# Кости по опоре, у стены — спина к стене
	if anchor == "wall_sit":
		_lean_back(skel, best, side)
	best.xf = _fit_vertical(skel, best)
	_fit_vertices(skel, best)
	for pass_i in (1 if spec.get("heap", false) else 2):
		for l: Array in LIMBS:
			# Второй проход — только нижние звенья (кисть, ступня, голова): после корпуса и рук их могло сдвинуть
			if pass_i == 1 and l[0] not in ["LeftLowerArm", "RightLowerArm", "LeftLowerLeg", "RightLowerLeg", "Neck"]:
				continue
			# Сидящий у стены: корпус и голова — к стене (_lean_back), не на пол
			if anchor == "wall_sit" and l[0] in ["Chest", "Neck"]:
				continue
			_settle_limb(skel, best, l[0], l[1], spec.get("heap", false), l[2])
			if l[0] == "Neck":
				_fit_vertices(skel, best)
		_fit_vertices(skel, best)
	# После подгонки костей (рука могла уйти в стену) — ещё раз: отодвинуть от стены, пока ничего в ней нет
	var hits := _wall_hits(skel, best)
	if hits > 0 and anchor != "wall_sit":
		var w2 := _nearest_wall((best.xf as Transform3D).origin, Vector3.ZERO, 1.4)
		if not w2.is_empty():
			var base_xf: Transform3D = best.xf
			var keep_xf := base_xf
			var keep_h := hits
			var keep_d := 0.0
			for d: float in [0.04, 0.08, 0.12, 0.18, 0.25, 0.35, 0.5]:
				var t3 := base_xf
				t3.origin += (w2.normal as Vector3) * d
				best.xf = t3
				_fit_vertices(skel, best)
				var h2 := _wall_hits(skel, best)
				if h2 < keep_h:
					keep_h = h2
					keep_xf = best.xf
					keep_d = d
				if h2 == 0:
					break
			best.xf = keep_xf
			hits = keep_h
			if keep_d > 0.0:
				note += ("; " if note != "" else "") + "отодвинуто от стены на %.2f м" % keep_d
	# Всё ещё задевает (дверной косяк) — повернуть вокруг таза на несколько градусов
	if hits > 0 and anchor != "wall_sit":
		var base_xf: Transform3D = best.xf
		var hips_w := _bone_world(skel, best, "Hips")
		var keep_xf := base_xf
		var keep_a := 0.0
		for a: float in [8.0, -8.0, 16.0, -16.0, 24.0, -24.0]:
			var r := Basis(Vector3.UP, deg_to_rad(a))
			var t4 := Transform3D(r * base_xf.basis, hips_w + r * (base_xf.origin - hips_w))
			best.xf = t4
			_fit_vertices(skel, best)
			var h3 := _wall_hits(skel, best)
			if h3 < hits:
				hits = h3
				keep_xf = best.xf
				keep_a = a
			if h3 == 0:
				break
		best.xf = keep_xf
		if keep_a != 0.0:
			note += ("; " if note != "" else "") + "повёрнуто на %+.0f°" % keep_a
	var body_xf: Transform3D = best.xf
	var mesh := _bake(skel, best.turn, model)
	var check := _check(mesh, body_xf, best.base_y)
	var mat: Material
	if spec.has("dye"):
		mat = Corpses.dyed_material(model, spec.dye)
	else:
		mat = CharacterModel.material(model, spec.get("ash", false))
	var indoor: bool = spec.get("indoor", placer._indoor_at(body_xf.origin))
	placer.emit_mesh(spec.get("label", "corpse_" + model), mesh, mat, body_xf, indoor)
	placer.builder.blobs.add(body_xf, mesh.get_aabb(), 0.8)
	var head_w := _bone_world(skel, best, "Head")
	placed_bodies.append([spec.get("label", model), _bone_world(skel, best, "Hips"), spec.get("heap", false)])
	for b: String in SUPPORT:
		debug_points.append([_bone_world(skel, best, b), Color(1, 0.2, 0.2) if b == "Hips" else Color(1, 0.9, 0.2)])
	if spec.get("heap", false):
		for s: Array in SPHERES:
			_heap_spheres.append([_bone_world(skel, best, s[0]), s[1]])
	else:
		visible_count += 1
	# История
	var story: Dictionary = spec.get("story", {})
	_story(story, skel, best, body_xf)
	var desc: String = P.POSES.get(best.pose, {}).get("desc", best.anim)
	lines.append("%s у %s: %s (%s), %s%s%s" % [spec.get("label", model), placer._where(body_xf.origin), desc, best.anim,
		_story_text(story), (", " + note) if note != "" else "", check])
	return {"xf": body_xf, "mesh": mesh, "head": head_w}


# ─── Поза ────────────────────────────────────────────────────────────────────

func _pose_of(spec: Dictionary) -> String:
	if spec.has("pose"):
		return spec.pose
	var poses: Array = P.DEATHS.get(spec.get("death", "fled"), ["prone"])
	return poses[0]


## Анимации-кандидаты: из позы или по тому, как погиб; элемент — "поза|анимация".
func _anims_for(spec: Dictionary) -> Array:
	if spec.has("anim"):
		return ["%s|%s" % [spec.get("pose", ""), spec.anim]]
	var poses: Array = [spec.pose] if spec.has("pose") else P.DEATHS.get(spec.get("death", "fled"), ["prone"])
	var out := []
	for pz: String in poses:
		for a: String in P.POSES[pz].anims:
			out.append("%s|%s" % [pz, a])
	if spec.has("vary"):
		# Груда: начинать с разных поз, чтобы соседние не были одинаковыми
		var k: int = spec.vary % out.size()
		out = out.slice(k) + out.slice(0, k)
	return out


## [узел модели, скелет, меш, части: имя → индексы вершин (голова, кисти, ступни), все вершины (через 3)].
func _skel(model: String) -> Array:
	if not _models.has(model):
		var inst: Node = (load(CharacterModel.MODEL_DIR + model + ".glb") as PackedScene).instantiate()
		var skel: Skeleton3D = inst.find_child("GeneralSkeleton", true, false)
		var mi: MeshInstance3D = null
		for c in skel.get_children():
			if c is MeshInstance3D:
				mi = c
		# Части тела по главной кости вершины
		var arr := mi.mesh.surface_get_arrays(0)
		var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var bi: PackedInt32Array = arr[Mesh.ARRAY_BONES]
		var bw: PackedFloat32Array = arr[Mesh.ARRAY_WEIGHTS]
		var per := bi.size() / v.size()
		var skin := mi.skin
		var parts := {"Head": PackedInt32Array(), "LeftHand": PackedInt32Array(), "RightHand": PackedInt32Array(),
			"LeftFoot": PackedInt32Array(), "RightFoot": PackedInt32Array(), "all": PackedInt32Array(),
			"Back": PackedInt32Array()}
		for i in v.size():
			var best_w := 0.0
			var best_b := 0
			for k in per:
				if bw[i * per + k] > best_w:
					best_w = bw[i * per + k]
					best_b = bi[i * per + k]
			var bone_name := skin.get_bind_name(best_b)
			if skin.get_bind_bone(best_b) >= 0:
				bone_name = skel.get_bone_name(skin.get_bind_bone(best_b))
			var part := ""
			if bone_name == "Head" or bone_name.ends_with("Eye") or bone_name == "Jaw":
				part = "Head"
			elif bone_name.begins_with("Left") and (bone_name.contains("Hand") or bone_name.contains("Thumb") or bone_name.contains("Index")
					or bone_name.contains("Middle") or bone_name.contains("Ring") or bone_name.contains("Little")):
				part = "LeftHand"
			elif bone_name.begins_with("Right") and (bone_name.contains("Hand") or bone_name.contains("Thumb") or bone_name.contains("Index")
					or bone_name.contains("Middle") or bone_name.contains("Ring") or bone_name.contains("Little")):
				part = "RightHand"
			elif bone_name == "LeftFoot" or bone_name == "LeftToes":
				part = "LeftFoot"
			elif bone_name == "RightFoot" or bone_name == "RightToes":
				part = "RightFoot"
			if part != "":
				parts[part].append(i)
			var bk := "#" + bone_name
			if bone_name.begins_with("Left") and (bone_name.contains("Thumb") or bone_name.contains("Index")
					or bone_name.contains("Middle") or bone_name.contains("Ring") or bone_name.contains("Little")):
				bk = "#*LeftFingers"
			elif bone_name.begins_with("Right") and (bone_name.contains("Thumb") or bone_name.contains("Index")
					or bone_name.contains("Middle") or bone_name.contains("Ring") or bone_name.contains("Little")):
				bk = "#*RightFingers"
			if not parts.has(bk):
				parts[bk] = PackedInt32Array()
			if i % 2 == 0:
				parts[bk].append(i)
			if i % 3 == 0:
				parts["all"].append(i)
			# Спина и голова (сидящий у стены касается ими стены, а не кистями)
			if bone_name in ["Hips", "Spine", "Chest", "UpperChest", "Neck", "Head", "LeftShoulder", "RightShoulder"]:
				parts["Back"].append(i)
		_models[model] = [inst, skel, mi, parts]
	return _models[model]


## Вершины (по индексам) в позе скелета, в мире (cand.xf · cand.turn).
func _skin_world(skel: Skeleton3D, cand: Dictionary, idx: PackedInt32Array) -> PackedVector3Array:
	var m := _skel(cand.model)
	var mi: MeshInstance3D = m[2]
	var skin := mi.skin
	var bind := {}
	for b in skin.get_bind_count():
		var bone := skel.find_bone(skin.get_bind_name(b)) if skin.get_bind_bone(b) < 0 else skin.get_bind_bone(b)
		bind[b] = _gp(skel, bone) * skin.get_bind_pose(b)
	if not _arrays.has(cand.model):
		_arrays[cand.model] = mi.mesh.surface_get_arrays(0)
	var arr: Array = _arrays[cand.model]
	var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var bi: PackedInt32Array = arr[Mesh.ARRAY_BONES]
	var bw: PackedFloat32Array = arr[Mesh.ARRAY_WEIGHTS]
	var per := bi.size() / v.size()
	var full: Transform3D = (cand.xf as Transform3D) * (cand.turn as Transform3D)
	var out := PackedVector3Array()
	out.resize(idx.size())
	for j in idx.size():
		var i := idx[j]
		var pv := Vector3.ZERO
		for k in per:
			var w := bw[i * per + k]
			if w > 0.0:
				pv += ((bind[bi[i * per + k]] as Transform3D) * v[i]) * w
		out[j] = full * pv
	return out


## По вершинам: поднять / опустить тело, чтобы самая нижняя точка касалась пола (ничто не под полом).
## В груде опора — ещё и сферы нижних тел (по костям), там тело уже уложено сферами: только «не под полом».
func _fit_vertices(skel: Skeleton3D, cand: Dictionary) -> void:
	var pts := _skin_world(skel, cand, _skel(cand.model)[3]["all"])
	var base: float = cand.base_y
	var lift := -INF
	for w in pts:
		var f := _floor(w, base)
		if not is_nan(f):
			lift = maxf(lift, f - w.y)
	if lift == -INF:
		return
	if cand.get("heap_mode", false):
		lift = maxf(lift, 0.0)
	var xf: Transform3D = cand.xf
	xf.origin.y += lift
	cand.xf = xf


## Освободить модели (в конце сборки).
func free_models() -> void:
	for k in _models:
		(_models[k][0] as Node).free()
	_models.clear()


## Поставить позу: кадр t анимации (−1 — где тело легло). Вернёт время кадра.
func _set_pose(skel: Skeleton3D, anim_name: String, t: float) -> float:
	var a: Animation = Anims.library().get_animation(anim_name)
	if a == null:
		return -1.0
	if t < 0.0:
		t = _settle_time(skel, a)
	skel.reset_bone_poses()
	_apply(skel, a, t)
	return t


## Кадр анимации на скелет.
func _apply(skel: Skeleton3D, a: Animation, t: float) -> void:
	_apply_tracks(skel, a, t)
	_recalc(skel)


## Глобальные позы костей (в осях скелета), посчитанные здесь: у скелета вне дерева get_bone_global_pose() после
## первого вызова больше не пересчитывается (и force_update_all_bone_transforms не помогает) — возвращал позу
## прошлого тела. Пересчитывать после каждого изменения позы (_apply, поворот кости).
var _g: Array[Transform3D] = []
var _g_skel: Skeleton3D


func _recalc(skel: Skeleton3D) -> void:
	var n := skel.get_bone_count()
	_g.resize(n)
	var done := PackedByteArray()
	done.resize(n)
	for b in n:
		_calc_bone(skel, b, done)
	_g_skel = skel


func _calc_bone(skel: Skeleton3D, b: int, done: PackedByteArray) -> void:
	if done[b] == 1:
		return
	var parent := skel.get_bone_parent(b)
	if parent >= 0:
		_calc_bone(skel, parent, done)
		_g[b] = _g[parent] * skel.get_bone_pose(b)
	else:
		_g[b] = skel.get_bone_pose(b)
	done[b] = 1


func _gp(skel: Skeleton3D, b: int) -> Transform3D:
	if _g_skel != skel:
		_recalc(skel)
	return _g[b]


func _apply_tracks(skel: Skeleton3D, a: Animation, t: float) -> void:
	for i in a.get_track_count():
		var path := String(a.track_get_path(i))
		var bname := path.get_slice(":", 1)
		var bone := skel.find_bone(bname)
		if bone < 0 or bname == "Root":
			continue
		match a.track_get_type(i):
			Animation.TYPE_POSITION_3D:
				skel.set_bone_pose_position(bone, a.position_track_interpolate(i, t))
			Animation.TYPE_ROTATION_3D:
				skel.set_bone_pose_rotation(bone, a.rotation_track_interpolate(i, t))
			Animation.TYPE_SCALE_3D:
				skel.set_bone_pose_scale(bone, a.scale_track_interpolate(i, t))


## Кадр, где тело уже легло: таз (с root motion) почти не движется SETTLE_HOLD с подряд и низко. Нет — последний кадр.
func _settle_time(skel: Skeleton3D, a: Animation) -> float:
	var key := a.resource_name if a.resource_name != "" else str(a.get_instance_id())
	if _settle_cache.has(key):
		return _settle_cache[key]
	var t := _settle_calc(skel, a)
	_settle_cache[key] = t
	return t


func _settle_calc(skel: Skeleton3D, a: Animation) -> float:
	var root_track := -1
	for i in a.get_track_count():
		if String(a.track_get_path(i)).get_slice(":", 1) == "Root" and a.track_get_type(i) == Animation.TYPE_POSITION_3D:
			root_track = i
	var hips := skel.find_bone("Hips")
	var head_b := skel.find_bone("Head")
	var dt := 1.0 / 15.0
	var pts: Array = []
	var t := 0.0
	while t <= a.length + 0.001:
		skel.reset_bone_poses()
		_apply(skel, a, t)
		var p := _gp(skel, hips).origin
		var ph := _gp(skel, head_b).origin
		if root_track >= 0:
			p += a.position_track_interpolate(root_track, t)
			ph += a.position_track_interpolate(root_track, t)
		pts.append([t, p, ph])
		t += dt
	# Легло: с этого кадра и до конца анимации таз (с root motion) не уходит дальше SETTLE_TOL — а не просто «на миг
	# замер» (на коленях перед падением ничком таз тоже стоит)
	for i in pts.size():
		var p0: Vector3 = pts[i][1]
		var ok := true
		var h0: Vector3 = pts[i][2]
		for k in range(i + 1, pts.size()):
			if ((pts[k][1] as Vector3) - p0).length() > SETTLE_TOL or ((pts[k][2] as Vector3) - h0).length() > SETTLE_TOL * 1.5:
				ok = false
				break
		if ok:
			return pts[i][0]
	return a.length


## Попробовать анимацию в месте: {skel, turn, xf, hits (точек в стенах), anim, pose} или {}.
func _try(model: String, pa: String, at: Vector3, heading: float, anchor: String, side: Vector3, spec: Dictionary) -> Dictionary:
	var pose_name := pa.get_slice("|", 0)
	var a := pa.get_slice("|", 1)
	var t := -1.0
	if a.contains("@"):
		t = float(a.get_slice("@", 1))
		a = a.get_slice("@", 0)
	var m := _skel(model)
	var skel: Skeleton3D = m[1]
	var anim_res: Animation = Anims.library().get_animation(a)
	if anim_res and t > anim_res.length:
		t = anim_res.length
	t = _set_pose(skel, a, t)
	if t < 0.0:
		return {}
	var turn := Transform3D(Basis(Vector3.UP, PI), Vector3.ZERO)
	if not spec.get("origin_root", false):
		var c := turn * _gp(skel, skel.find_bone("Hips")).origin
		turn.origin = Vector3(-c.x, 0.0, -c.z)
	# Куда «смотрит» поза: лежачая — от таза к голове, сидячая — от таза к коленям (ноги вперёд)
	var hips_l := turn * _gp(skel, skel.find_bone("Hips")).origin
	var dir_l: Vector3
	if anchor == "wall_sit":
		var kl := turn * _gp(skel, skel.find_bone("LeftLowerLeg")).origin
		var kr := turn * _gp(skel, skel.find_bone("RightLowerLeg")).origin
		dir_l = (kl + kr) * 0.5 - hips_l
	else:
		dir_l = turn * _gp(skel, skel.find_bone("Head")).origin - hips_l
	dir_l.y = 0.0
	var pose_yaw := atan2(-dir_l.x, -dir_l.z) if dir_l.length() > 0.05 else 0.0
	var yaw: float = spec.get("yaw", 0.0) if spec.get("origin_root", false) else (0.0 if is_nan(heading) else heading - pose_yaw)
	var g := _floor(at, at.y)
	if is_nan(g):
		return {}
	var xf := Transform3D(Basis(Vector3.UP, yaw), Vector3(at.x, g, at.z))
	var cand := {"skel": skel, "turn": turn, "xf": xf, "anim": a, "pose": pose_name, "model": model, "base_y": g,
		"heap_mode": spec.get("heap", false), "t": t, "no_tilt": anchor == "wall_sit"}
	# Сначала вертикаль и наклон по рельефу, потом — сколько точек в стенах и мебели
	cand.xf = _fit_vertical(skel, cand)
	if anchor == "wall_sit":
		_snap_back(skel, cand, side)
	cand.hits = _wall_hits(skel, cand)
	return cand


# ─── Подгонка ────────────────────────────────────────────────────────────────

## Точка кости в мире.
func _bone_world(skel: Skeleton3D, cand: Dictionary, bone: String) -> Vector3:
	return (cand.xf as Transform3D) * ((cand.turn as Transform3D) * _gp(skel, skel.find_bone(bone)).origin)


## Пол под точкой (кеш по 5 см).
func _floor(p: Vector3, base: float) -> float:
	var key := Vector2i(roundi(p.x * 20.0), roundi(p.z * 20.0))
	if _floor_cache.has(key):
		return _floor_cache[key]
	var y := world.floor_at(Vector3(p.x, base, p.z), 0.9, 1.6)
	_floor_cache[key] = y
	return y


## Опора под точкой: пол или (в груде) верх сфер уже лежащих тел.
func _support(p: Vector3, base: float, r: float, heap: bool) -> float:
	var y := _floor(p, base)
	if is_nan(y):
		y = base
	if heap:
		for s: Array in _near_spheres:
			var c: Vector3 = s[0]
			var rr: float = s[1] + r
			var d := Vector2(c.x - p.x, c.z - p.z).length()
			if d < rr:
				y = maxf(y, c.y + sqrt(rr * rr - d * d) - r - HEAP_PEN * 0.5)
	return y


## Опустить тело так, чтобы самая нижняя сфера касалась опоры, и наклонить по рельефу (голова — ноги, вбок).
## В груде — подобрать наклон, при котором тело ниже всего (ложится на нижние).
func _fit_vertical(skel: Skeleton3D, cand: Dictionary) -> Transform3D:
	var heap: bool = _near_spheres.size() > 0 and cand.get("heap_mode", false)
	var base: float = cand.base_y
	var xf: Transform3D = cand.xf
	var yaw := xf.basis.orthonormalized().get_euler().y
	var turn: Transform3D = cand.turn
	var local := []
	for s: Array in SPHERES:
		local.append([turn * _gp(skel, skel.find_bone(s[0])).origin, s[1]])
	var best_xf := xf
	var best_score := INF
	var tilts := [Vector2.ZERO]
	var steps := [-0.14, 0.0, 0.14] if heap else [-0.2, -0.1, 0.0, 0.1, 0.2]
	if cand.get("no_tilt", false):
		steps = []
	for px: float in steps:
		for rz: float in ([-0.14, 0.0, 0.14] if heap else [-0.1, 0.0, 0.1]):
			if px != 0.0 or rz != 0.0:
				tilts.append(Vector2(px, rz))
	for tl: Vector2 in tilts:
		var basis := Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, tl.x) * Basis(Vector3.BACK, tl.y)
		var o := Vector3(xf.origin.x, 0.0, xf.origin.z)
		# Подъём: ни одна сфера не ниже опоры
		var lift := -INF
		var pts := []
		for s: Array in local:
			var w := o + basis * (s[0] as Vector3)
			var sup := _support(w, base, s[1], heap)
			lift = maxf(lift, sup + float(s[1]) - w.y)
			pts.append([w, s[1], sup])
		# Оценка: сколько сфер висит над опорой (меньше — лучше лежит), плюс низко ли центр (груда)
		var gap := 0.0
		for e: Array in pts:
			var wy: float = (e[0] as Vector3).y + lift
			gap += maxf(0.0, wy - float(e[1]) - float(e[2]))
		var score := gap + absf(tl.x) * 0.3 + absf(tl.y) * 0.3
		if heap:
			score += lift * 2.0
		if score < best_score:
			best_score = score
			best_xf = Transform3D(basis, o + Vector3.UP * lift)
	return best_xf


## Сколько вершин тела (каждая третья) внутри стен и мебели глубже PEN_TOL.
func _wall_hits(skel: Skeleton3D, cand: Dictionary) -> int:
	var n := 0
	for w in _skin_world(skel, cand, _skel(cand.model)[3]["all"]):
		if world.inside(w, PEN_TOL):
			n += 1
	return n


## Сидящий у стены: сдвинуть вдоль нормали, чтобы спина касалась стены (ближайшая к стене вершина — в 1 см).
func _snap_back(skel: Skeleton3D, cand: Dictionary, side: Vector3) -> void:
	if side == Vector3.ZERO:
		return
	var wall := _nearest_wall((cand.xf as Transform3D).origin, side)
	if wall.is_empty():
		return
	var n: Vector3 = wall.normal
	var d := _wall_gap(skel, cand, wall)
	var xf: Transform3D = cand.xf
	xf.origin -= n * (d - 0.01)
	cand.xf = xf


## Расстояние от стены до ближайшей к ней вершины тела (вдоль нормали стены).
func _wall_gap(skel: Skeleton3D, cand: Dictionary, wall: Dictionary, part := "Back") -> float:
	var n: Vector3 = wall.normal
	var wp: Vector3 = wall.pos
	var d := INF
	for w in _skin_world(skel, cand, _skel(cand.model)[3][part]):
		d = minf(d, (w - wp).dot(n))
	return d


## Спина и затылок к стене: наклонить позвоночник назад, пока тело (затылок, лопатки) не коснётся стены.
func _lean_back(skel: Skeleton3D, cand: Dictionary, side: Vector3) -> void:
	var wall := _nearest_wall((cand.xf as Transform3D).origin, side)
	if wall.is_empty():
		return
	var n: Vector3 = wall.normal
	var axis_w := n.cross(Vector3.UP).normalized()
	var head_idx: PackedInt32Array = _skel(cand.model)[3]["Head"]
	var wp: Vector3 = wall.pos
	var head_gap := func() -> float:
		var d := INF
		for w in _skin_world(skel, cand, head_idx):
			d = minf(d, (w - wp).dot(n))
		return d
	# Не больше ~25° на весь позвоночник: сидит, а не лежит
	for bone in ["Spine", "Chest"]:
		if absf(head_gap.call() - 0.01) < 0.015:
			break
		_rotate_until(skel, cand, bone, axis_w, head_gap, 0.01, deg_to_rad(12.0))
	# Ничего не ушло в стену: если наклон вдавил плечи или кисти — отодвинуть всё тело
	var d: float = minf(_wall_gap(skel, cand, wall), _wall_gap(skel, cand, wall, "all"))
	if d < 0.0:
		var xf: Transform3D = cand.xf
		xf.origin += n * (0.01 - d)
		cand.xf = xf


## Повернуть кость вокруг оси (мир) на угол из [−max, max], чтобы f() стало ≈ target (f монотонна по углу, бисекция).
func _rotate_until(skel: Skeleton3D, cand: Dictionary, bone: String, axis_w: Vector3, f: Callable, target: float,
		max_a: float) -> void:
	var bi := skel.find_bone(bone)
	var rest_q := skel.get_bone_pose_rotation(bi)
	var s_basis: Basis = ((cand.xf as Transform3D) * (cand.turn as Transform3D)).basis
	var axis_s := (s_basis.inverse() * axis_w).normalized()
	var parent := skel.get_bone_parent(bi)
	var pg := _gp(skel, parent).basis if parent >= 0 else Basis()
	var g0 := _gp(skel, bi).basis
	var apply := func(ang: float) -> void:
		var ng := Basis(axis_s, ang) * g0
		skel.set_bone_pose_rotation(bi, (pg.inverse() * ng).get_rotation_quaternion())
		_recalc(skel)
	var f0: float = f.call()
	apply.call(max_a)
	var fp: float = f.call()
	apply.call(-max_a)
	var fm: float = f.call()
	# Направление, в котором f приближается к target
	var lo := 0.0
	var hi := max_a if absf(fp - target) < absf(fm - target) else -max_a
	var f_hi := fp if hi > 0.0 else fm
	if signf(f0 - target) == signf(f_hi - target):
		# Не дотянуться — повернуть, насколько можно, но не дальше лучшего
		apply.call(hi if absf(f_hi - target) < absf(f0 - target) else 0.0)
		if absf(f_hi - target) >= absf(f0 - target):
			skel.set_bone_pose_rotation(bi, rest_q)
			_recalc(skel)
		return
	for _i in 8:
		var mid := (lo + hi) * 0.5
		apply.call(mid)
		var fm2: float = f.call()
		if signf(fm2 - target) == signf(f0 - target):
			lo = mid
		else:
			hi = mid
	apply.call((lo + hi) * 0.5)


## Звено (корпус, рука, нога, предплечье, голень, шея) — на опору: висит — опустить, ушло в пол — поднять (поворотом
## в суставе bone). Зазор — по самой нижней вершине звена над опорой (пол, своё или, в груде, чужое тело).
func _settle_limb(skel: Skeleton3D, cand: Dictionary, bone: String, bones: Array, heap: bool, limit := 45.0) -> void:
	var base: float = cand.base_y
	var parts: Dictionary = _skel(cand.model)[3]
	var idx := PackedInt32Array()
	var key := ",".join(bones)
	if parts.has(key):
		idx = parts[key]
	else:
		# Каждая третья вершина звена: зазор по ним почти тот же, а считать втрое быстрее
		var k := 0
		for b: String in bones:
			for i in (parts.get("#" + b, PackedInt32Array()) as PackedInt32Array):
				if k % 3 == 0:
					idx.append(i)
				k += 1
		parts[key] = idx
	if idx.is_empty() or skel.find_bone(bone) < 0:
		return
	var gap := func() -> float:
		var g := INF
		for w in _skin_world(skel, cand, idx):
			g = minf(g, w.y - _support(w, base, 0.0, heap))
		return g
	var g0: float = gap.call()
	if g0 >= 0.0 and g0 <= HANG_TOL * 0.5:
		return
	# Ось: середина звена поворачивается вокруг сустава вниз (или вверх)
	var pts := _skin_world(skel, cand, idx)
	var mid := Vector3.ZERO
	for w in pts:
		mid += w
	mid /= maxf(1.0, pts.size())
	var rp := _bone_world(skel, cand, bone)
	var seg := mid - rp
	var axis := seg.cross(Vector3.DOWN)
	if axis.length() < 0.01:
		return
	_rotate_until(skel, cand, bone, axis.normalized(), gap, 0.006, deg_to_rad(limit))


# ─── Запекание и проверка ────────────────────────────────────────────────────

func _bake(skel: Skeleton3D, turn: Transform3D, model: String) -> ArrayMesh:
	var mi: MeshInstance3D = _skel(model)[2]
	var skin := mi.skin
	var bind := {}
	for b in skin.get_bind_count():
		var bone := skel.find_bone(skin.get_bind_name(b)) if skin.get_bind_bone(b) < 0 else skin.get_bind_bone(b)
		bind[b] = _gp(skel, bone) * skin.get_bind_pose(b)
	var out := ArrayMesh.new()
	for s in mi.mesh.get_surface_count():
		var arr := mi.mesh.surface_get_arrays(s)
		var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var n: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
		var bi: PackedInt32Array = arr[Mesh.ARRAY_BONES]
		var bw: PackedFloat32Array = arr[Mesh.ARRAY_WEIGHTS]
		var per := bi.size() / v.size()
		for i in v.size():
			var pv := Vector3.ZERO
			var pn := Vector3.ZERO
			for k in per:
				var w := bw[i * per + k]
				if w > 0.0:
					var bx: Transform3D = bind[bi[i * per + k]]
					pv += (bx * v[i]) * w
					pn += (bx.basis * n[i]) * w
			v[i] = turn * pv
			n[i] = (turn.basis * pn).normalized()
		arr[Mesh.ARRAY_VERTEX] = v
		arr[Mesh.ARRAY_NORMAL] = n
		arr[Mesh.ARRAY_BONES] = null
		arr[Mesh.ARRAY_WEIGHTS] = null
		arr[Mesh.ARRAY_TANGENT] = null
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return out


## По вершинам: сколько ушло под пол и в стены глубже допуска (у груды — только пол и стены). "" — всё в порядке.
func _check(mesh: ArrayMesh, xf: Transform3D, base: float) -> String:
	var max_pen := 0.0
	var in_wall := 0
	for s in mesh.get_surface_count():
		var v: PackedVector3Array = mesh.surface_get_arrays(s)[Mesh.ARRAY_VERTEX]
		for i in range(0, v.size(), 3):
			var w := xf * v[i]
			var f := _floor(w, base)
			if not is_nan(f):
				max_pen = maxf(max_pen, f - w.y)
			if world.inside(w, PEN_TOL):
				in_wall += 1
	var out := ""
	if max_pen > PEN_TOL:
		out += "; ПОД ПОЛОМ до %.0f см" % (max_pen * 100.0)
	if in_wall > 0:
		out += "; В СТЕНЕ %d точек" % in_wall
	return out


# ─── История ─────────────────────────────────────────────────────────────────

func _story(story: Dictionary, skel: Skeleton3D, cand: Dictionary, xf: Transform3D) -> void:
	if story.is_empty():
		return
	var head := _bone_world(skel, cand, "Head")
	var hips := _bone_world(skel, cand, "Hips")
	if story.has("pool"):
		var at := head if story.pool == "head" else hips
		placer.place("blood_pool", Vector3(at.x, xf.origin.y, at.z), NAN, {"tag": "лужа"})
	if story.get("splash", false):
		var w := _nearest_wall(hips, Vector3.ZERO, P.SPLASH_REACH)
		if not w.is_empty():
			placer.place("blood_splatter", w.pos, NAN, {"on": "wall", "side": -(w.normal as Vector3)})
	if story.has("drag"):
		var d: Array = story.drag
		var yaw := deg_to_rad(float(d[0]))
		var dir := Basis(Vector3.UP, yaw) * Vector3.FORWARD
		var length: float = d[1]
		var step := PropLibrary.TRAIL_SIZE.y
		var n := maxi(1, roundi(length / step))
		for i in n:
			var p := hips + dir * (0.5 + step * (i + 0.5))
			placer.place("blood_trail_%d" % (1 + i % PropLibrary.TRAIL_VARIANTS), Vector3(p.x, xf.origin.y, p.z), yaw,
				{"no_shift": true})
	if story.has("item"):
		var hand := _bone_world(skel, cand, "RightHand")
		var off := (hand - hips)
		off.y = 0.0
		var p := hand + off.normalized() * 0.25
		placer.place(story.item, Vector3(p.x, xf.origin.y, p.z), NAN, {"tag": "у тела"})


func _story_text(story: Dictionary) -> String:
	var parts := PackedStringArray()
	if story.has("pool"):
		parts.append("лужа под " + ("головой" if story.pool == "head" else "телом"))
	if story.get("splash", false):
		parts.append("брызги на стене")
	if story.has("drag"):
		parts.append("полоса волочения %.0f м" % float(story.drag[1]))
	if story.has("item"):
		parts.append("рядом " + str(story.item))
	return "история: " + (", ".join(parts) if not parts.is_empty() else "—")


# ─── Стены ───────────────────────────────────────────────────────────────────

## Ближайшая стена: лучи на высоте 0,4 м в 8 сторон (или в сторону side). {pos, normal} или {}.
func _nearest_wall(at: Vector3, side: Vector3, reach := 1.6) -> Dictionary:
	var g := _floor(at, at.y)
	var y := (at.y if is_nan(g) else g) + 0.4
	var dirs := []
	if side != Vector3.ZERO:
		dirs.append(side.normalized())
	else:
		for i in 8:
			var a := TAU * i / 8.0
			dirs.append(Vector3(cos(a), 0.0, sin(a)))
	var best: Dictionary = {}
	var best_d := INF
	for d: Vector3 in dirs:
		var from := Vector3(at.x, y, at.z)
		var hit := world.ray(from, from + d * reach, true)
		if hit.is_empty() or absf((hit.normal as Vector3).y) > 0.3:
			continue
		var dist := from.distance_to(hit.pos)
		if dist < best_d:
			best_d = dist
			var n: Vector3 = hit.normal
			n.y = 0.0
			best = {"pos": hit.pos, "normal": n.normalized()}
	return best
