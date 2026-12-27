class_name CorpsePlacer
extends RefCounted
## Для каждой модели собираем статичный меш на родном скелете. Запекание ищет
## ровный участок с опорой под корпусом, головой, кистями и стопами.
## История тела (лужа, брызги, волочение, предмет рядом) — по итоговой позе, в самом конце расстановки (place_stories).
## Отчёт — lines; точки опоры — debug_points (панель 0 → «Точки опоры тел»).

const P := preload("res://data/props.gd")
const BAKE_PATH := "res://data/corpse_bake.gd"
## Кости, чьи точки нужны истории и отладке (в осях меша позы).
const BONES := ["Hips", "Head", "Neck", "LeftHand", "RightHand", "LeftFoot", "RightFoot", "Spine", "Chest"]
## Группы вершин тела для капсул коллизии (запекание физикой): по главной кости вершины.
const GROUPS := {
	"torso": ["Hips", "Spine", "Chest", "UpperChest", "LeftShoulder", "RightShoulder"],
	"head": ["Neck", "Head", "Jaw", "LeftEye", "RightEye"],
	"l_upper_arm": ["LeftUpperArm"], "l_lower_arm": ["LeftLowerArm"], "l_hand": ["LeftHand"],
	"r_upper_arm": ["RightUpperArm"], "r_lower_arm": ["RightLowerArm"], "r_hand": ["RightHand"],
	"l_upper_leg": ["LeftUpperLeg"], "l_lower_leg": ["LeftLowerLeg"], "l_foot": ["LeftFoot", "LeftToes"],
	"r_upper_leg": ["RightUpperLeg"], "r_lower_leg": ["RightLowerLeg"], "r_foot": ["RightFoot", "RightToes"],
}
## Капсула охватывает такую долю вершин своей группы (по расстоянию от оси).
const CAPSULE_COVER := 0.95

## true — уровень собирается для запекания (bake_corpses.gd): тела не ставятся, только собираются заявки.
static var bake_mode := false
## Заявки на тела при bake_mode: [id, spec].
static var bake_specs: Array = []
## Точки опоры поставленных тел (мир) и цвет: для панели 0. Обновляется при каждой сборке уровня.
static var debug_points: Array = []
## Поставленные тела: [подпись, точка таза (мир), в груде] — для отладки и проверочных кадров.
static var placed_bodies: Array = []

var placer: PropPlacer
var world: PlaceWorld
## Отчёт: строка на тело.
var lines := PackedStringArray()
var visible_count := 0
## Истории тел — ставятся в конце (place_stories): [story, {head, hips, hand, xf}, строитель, огоньки, подпись].
var _stories: Array = []
var _bake: Dictionary = {}
var _bake_ok := false

static var _models := {}
static var _poses := {}


func _init(prop_placer: PropPlacer) -> void:
	placer = prop_placer
	world = prop_placer.world
	debug_points.clear()
	placed_bodies.clear()
	if bake_mode:
		bake_specs.clear()
	if ResourceLoader.exists(BAKE_PATH):
		var scr: GDScript = load(BAKE_PATH)
		_bake = scr.get_script_constant_map().get("BODIES", {})
		_bake_ok = not _bake.is_empty()


static func stained(src: ShaderMaterial) -> ShaderMaterial:
	var mat := src.duplicate() as ShaderMaterial
	mat.set_shader_parameter("bloodied", true)
	return mat


## Склеп и лагерь стоят на ровном полу, без записи в запекание уровня. lift — на сколько выше опоры (подстилка), м.
static func place_resting(p: PropPlacer, at: Vector3, model: String, pose: String, heading: float, lift := 0.0) -> void:
	var pm := pose_mesh(model, pose)
	var y := p.world.floor_at(at) + lift
	var xf := Transform3D(Basis(Vector3.UP, deg_to_rad(heading) - float(pm.head_yaw)), Vector3(at.x, y, at.z))
	p.emit_mesh("corpse_" + model, pm.mesh, stained(CharacterModel.material(model)), xf, p._indoor_at(xf.origin))
	p.bodies.append([xf, pm.mesh.get_aabb()])
	p.builder.blobs.add(xf, pm.mesh.get_aabb(), 0.9)


## Поставить тело id (стабильный ключ: "c:N" — CORPSES, "f:N" — затоптанные, "h:N" — груда). spec:
##   model — townsman / townswoman / hero; death — как погиб (DEATHS) или pose — поза (POSES);
##   at — примерная точка таза (мир; для запекания); head — куда голова (рад); side — к стене / на улицу;
##   dye — краска одежды, ash — пепел; story — {pool, splash, drag, item}; label — подпись; heap — в груду.
## Вернёт {xf, mesh, head (мир)} или {}.
func place_body(id: String, spec: Dictionary) -> Dictionary:
	if bake_mode:
		bake_specs.append([id, spec.duplicate()])
		return {}
	var model: String = spec.get("model", "townsman")
	var pose_name := pose_of(spec)
	var b: Dictionary = _bake.get(id, {})
	var note := ""
	var xf: Transform3D
	if b.is_empty() or b.get("model", "") != model or b.get("pose", "") != pose_name:
		# Нет запекания (данные уровня поменялись) — тело кладётся как есть, низом на пол; в отчёт
		push_warning("CorpsePlacer: тело %s (%s) не запечено — запусти tools/models/bake_corpses.gd" % [id, spec.get("label", "")])
		var pm := pose_mesh(model, pose_name)
		var g := world.floor_at(spec.at, 0.9, 1.6)
		var yaw := 0.0 if is_nan(float(spec.get("head", NAN))) else float(spec.head) - float(pm.head_yaw)
		xf = Transform3D(Basis(Vector3.UP, yaw), Vector3(spec.at.x, (spec.at.y if is_nan(g) else g), spec.at.z))
		note = "НЕ ЗАПЕЧЕНО"
	else:
		xf = b.xf
	var pm2 := pose_mesh(model, pose_name)
	var mesh: ArrayMesh = pm2.mesh
	var mat: Material
	if spec.has("dye"):
		mat = Corpses.dyed_material(model, spec.dye)
	else:
		mat = CharacterModel.material(model, spec.get("ash", false))
	mat = stained(mat)
	var indoor: bool = spec.get("indoor", placer._indoor_at(xf.origin))
	placer.emit_mesh(spec.get("label", "corpse_" + model), mesh, mat, xf, indoor)
	placer.bodies.append([xf, mesh.get_aabb().grow(0.03)])
	placer.builder.blobs.add(xf, mesh.get_aabb(), 0.8)
	var bones: Dictionary = pm2.bones
	var w := {}
	for k: String in bones:
		w[k] = xf * (bones[k] as Vector3)
	placed_bodies.append([spec.get("label", model), w.Hips, spec.get("heap", false)])
	for k: String in ["Head", "Hips", "LeftHand", "RightHand", "LeftFoot", "RightFoot"]:
		debug_points.append([w[k], Color(1, 0.2, 0.2) if k == "Hips" else Color(1, 0.9, 0.2)])
	if not spec.get("heap", false):
		visible_count += 1
	var story: Dictionary = spec.get("story", {})
	if not story.is_empty():
		_stories.append([story, {"head": w.Head, "hips": w.Hips, "hand": w.RightHand, "xf": xf, "mesh": mesh},
			placer.builder, placer.glows, spec.get("label", model)])
	lines.append("%s у %s: %s (%s), %s%s" % [spec.get("label", model), placer._where(xf.origin),
		P.POSES[pose_name].desc, pose_name, _story_text(story), (", " + note) if note != "" else ""])
	return {"xf": xf, "mesh": mesh, "head": w.Head}


## Поза тела: из spec.pose или первая из DEATHS[death].
static func pose_of(spec: Dictionary) -> String:
	if spec.has("pose") and P.POSES.has(spec.pose):
		return spec.pose
	var poses: Array = P.DEATHS.get(spec.get("death", "fled"), ["collapse"])
	return poses[0]


## История тел — после всего (ничто, что ставится раньше, её не сдвигает: так раскладка предметов одинакова и в игре,
## и при запекании). Предмет рядом с телом не ложится на само тело.
func place_stories() -> void:
	var b0 := placer.builder
	var g0 := placer.glows
	for s: Array in _stories:
		placer.set_builder(s[2], s[3])
		_story(s[0], s[1])
	placer.set_builder(b0, g0)
	_stories.clear()


## Освободить модели (в конце сборки).
static func free_models() -> void:
	for k in _models:
		(_models[k][0] as Node).free()
	_models.clear()


# ─── Поза: меш, кости, капсулы ───────────────────────────────────────────────

## Меш позы и точки костей в его осях: таз над началом координат, самая нижняя точка на y = 0, голова — куда выйдет
## (head_yaw — поворот, при котором голова смотрит в −Z). Кеш по модели и позе.
## {mesh, bones: {кость: Vector3}, head_yaw, capsules: [[a, b, r], …]}
static func pose_mesh(model: String, pose_name: String) -> Dictionary:
	var key := model + "|" + pose_name
	if _poses.has(key):
		return _poses[key]
	var pz: Dictionary = P.POSES[pose_name]
	var m := _skel(model)
	var skel: Skeleton3D = m[1]
	var variant: int = pz.variant
	var g := _resting_pose(skel, variant, pose_name, model in ["townswoman", "matron", "merchant", "old_man"])
	var turn := Transform3D(Basis(Vector3.UP, PI), Vector3.ZERO)
	var c: Vector3 = turn * (g[skel.find_bone("Hips")] as Transform3D).origin
	turn.origin = Vector3(-c.x, 0.0, -c.z)
	var mesh := _bake_mesh(m, g, turn, variant, LEG_LIFT.has(pose_name))
	var low := mesh.get_aabb().position.y
	var lift := Transform3D(Basis(), Vector3(0.0, -low, 0.0))
	mesh = _transformed(mesh, lift)
	var full := lift * turn
	var bones := {}
	for bn: String in BONES:
		var bi := skel.find_bone(bn)
		if bi >= 0:
			bones[bn] = full * (g[bi] as Transform3D).origin
	var d: Vector3 = bones.Head - bones.Hips
	var head_yaw := atan2(-d.x, -d.z) if Vector2(d.x, d.z).length() > 0.05 else 0.0
	var support := {}
	var vertices: PackedVector3Array = mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	for i in vertices.size():
		var part: String = m[3][i]
		if part in ["head","torso","l_hand","r_hand","l_foot","r_foot"] and (not support.has(part) or vertices[i].y < support[part].y):
			support[part] = vertices[i]
	var res := {"support": support, "mesh": mesh, "bones": bones, "head_yaw": head_yaw, "capsules": _capsules(m, mesh)}
	_poses[key] = res
	return res


## [узел модели, скелет, меш, группа вершины (по индексу: имя группы GROUPS или "")].
static func _skel(model: String) -> Array:
	if not _models.has(model):
		var inst: Node = (load(CharacterModel.MODEL_DIR + model + ".glb") as PackedScene).instantiate()
		var skel: Skeleton3D = inst.find_child("GeneralSkeleton", true, false)
		var mi: MeshInstance3D = null
		for ch in skel.get_children():
			if ch is MeshInstance3D:
				mi = ch
		var arr := mi.mesh.surface_get_arrays(0)
		var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var bi: PackedInt32Array = arr[Mesh.ARRAY_BONES]
		var bw: PackedFloat32Array = arr[Mesh.ARRAY_WEIGHTS]
		var per := bi.size() / v.size()
		var skin := mi.skin
		var by_bone := {}
		for g: String in GROUPS:
			for bn: String in GROUPS[g]:
				by_bone[bn] = g
		# Mixamo сохраняет конечные кости пальцев и головы со своим
		# префиксом. Они получают ту же опору, что и родительская кость.
		var by_bind := PackedStringArray()
		for b in skin.get_bind_count():
			var bone := skin.get_bind_bone(b)
			if bone < 0:
				bone = skel.find_bone(skin.get_bind_name(b))
			while bone >= 0 and not by_bone.has(skel.get_bone_name(bone)):
				bone = skel.get_bone_parent(bone)
			by_bind.append(by_bone[skel.get_bone_name(bone)] if bone >= 0 else "torso")
		var group := PackedStringArray()
		group.resize(v.size())
		for i in v.size():
			var best_w := 0.0
			var best_b := 0
			for k in per:
				if bw[i * per + k] > best_w:
					best_w = bw[i * per + k]
					best_b = bi[i * per + k]
			group[i] = by_bind[best_b]
		_models[model] = [inst, skel, mi, group, by_bind]
	return _models[model]


# Позы строятся от скелета конкретной модели. Углы отведения плеча, предплечья,
# бедра и голени заданы отдельно для левой и правой сторон.
const LIMBS := [
	[12, 38, 6, 8, 48, 62, 16, 11], [7, 9, 3, 5, 28, 54, 14, 9],
	[55, 82, 12, 8, 12, 32, 4, 6], [34, 86, 7, 4, 18, 30, 13, 16],
	[20, 32, 8, 12, 69, 98, 14, 7], [43, 61, 28, 12, 9, 17, 4, 7],
	[15, 30, 7, 6, 37, 46, 9, 4], [61, 72, 9, 5, 23, 42, 18, 12],
	[8, 14, 4, 7, 41, 64, 18, 12], [25, 52, 18, 14, 13, 27, 5, 7],
	[31, 65, 16, 8, 55, 92, 12, 18], [22, 25, 5, 7, 7, 12, 8, 12],
	[8, 11, 4, 3, 12, 17, 5, 3], [24, 49, 4, 7, 12, 27, 14, 10],
	[8, 40, 10, 5, 36, 76, 8, 9], [6, 9, 3, 4, 7, 10, 4, 2],
	[152, 166, 1, -2, 160, 174, 1, -2],
]
## Ноги подняты от земли, ° (поза «волокут»).
const LEG_LIFT := {"dragged": 37.0}

static func _resting_pose(sk: Skeleton3D, variant: int, pose: String, skirt: bool) -> Array:
	var angles: Array = LIMBS[variant]
	var prone := pose in ["collapse", "fallen", "doorway", "hit_collapse"]
	var base := Basis(Vector3.RIGHT, PI * (0.5 if prone else -0.5))
	var raise := deg_to_rad(float(LEG_LIFT.get(pose, 0.0)))
	var rotations := {}
	for side in ["Left", "Right"]:
		var sign_x := 1.0 if side == "Left" else -1.0
		var j := 0 if side == "Left" else 4
		for chain in [["UpperArm","LowerArm","Hand"], ["UpperLeg","LowerLeg","Foot"]]:
			for i in 2:
				var b := sk.find_bone(side + chain[i])
				var end := sk.find_bone(side + chain[i+1])
				var from := sk.get_bone_global_rest(end).origin - sk.get_bone_global_rest(b).origin
				var angle := deg_to_rad(angles[j]) * sign_x
				if skirt and chain[2] == "Foot":
					angle *= 0.36
				var to := Vector3(sin(angle), -cos(angle), 0)
				if chain[2] == "Foot" and raise > 0.0:
					to = Vector3(to.x, to.y * cos(raise), -to.y * sin(raise))
				# Не скручиваем бедро и подол вместе со стопой.
				var align := base * Basis(Quaternion(from.normalized(), to))
				rotations[b] = align
				if i == 1:
					var roll := (1.24 if prone else 0.29) if chain[2] == "Foot" else 1.06
					rotations[end] = base * Basis(to, -sign_x * roll) * base.inverse() * align
				j += 1
	var twist := (1.04 if prone else 0.26 + 0.11 * (variant % 5)) * (1 if variant % 2 else -1)
	rotations[sk.find_bone("Neck")] = base * Basis(Vector3.UP, twist * 0.45)
	rotations[sk.find_bone("Head")] = base * Basis(Vector3.UP, twist)
	var g := []
	var r := []
	for i in sk.get_bone_count():
		var parent := sk.get_bone_parent(i)
		var rest := sk.get_bone_global_rest(i)
		var pos := Vector3.ZERO
		if parent >= 0:
			pos = g[parent].origin + r[parent] * (rest.origin - sk.get_bone_global_rest(parent).origin)
		r.append(rotations.get(i, base if parent < 0 else r[parent]))
		g.append(Transform3D(r[i] * rest.basis, pos))
	return g


## legs_up — ноги на весу: к полу не подводятся, едут вместе с тазом.
static func _bake_mesh(m: Array, g: Array, turn: Transform3D, variant: int, legs_up := false) -> ArrayMesh:
	var skel: Skeleton3D = m[1]
	var mi: MeshInstance3D = m[2]
	var skin := mi.skin
	var bind := {}
	for b in skin.get_bind_count():
		var bone := skel.find_bone(skin.get_bind_name(b)) if skin.get_bind_bone(b) < 0 else skin.get_bind_bone(b)
		bind[b] = (g[bone] as Transform3D) * skin.get_bind_pose(b)
	# Носок сандалии у солдата сужается в остриё. Скругляем в исходной
	# позе до скиннинга, одинаково для всех весов, не трогая пятку и голень.
	var ankle := skel.get_bone_global_rest(skel.find_bone("LeftFoot")).origin
	var out := ArrayMesh.new()
	for s in mi.mesh.get_surface_count():
		var arr := mi.mesh.surface_get_arrays(s)
		var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var n: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
		var bi: PackedInt32Array = arr[Mesh.ARRAY_BONES]
		var bw: PackedFloat32Array = arr[Mesh.ARRAY_WEIGHTS]
		var per := bi.size() / v.size()
		for i in v.size():
			var point := v[i]
			if point.y < ankle.y + 0.04 and point.z > ankle.z + 0.105:
				var tip := point.z - ankle.z - 0.105
				point.z -= (tip - 0.067*tanh(tip/0.067)) * (1.0-smoothstep(ankle.y, ankle.y+0.04, point.y))
			var pv := Vector3.ZERO
			var pn := Vector3.ZERO
			for k in per:
				var w := bw[i * per + k]
				if w > 0.0:
					var bx: Transform3D = bind[bi[i * per + k]]
					pv += (bx * point) * w
					pn += (bx.basis * n[i]) * w
			v[i] = turn * pv
			n[i] = (turn.basis * pn).normalized()
		# Подводим опорные поверхности к полу, распределяя поправку через веса
		# скиннинга. Не обрезаем низ плоскостью и не тянем отдельные вершины.
		var groups: PackedStringArray = m[3]
		var by_bind: PackedStringArray = m[4]
		var shifts := {}
		var offsets := {}
		# Один край плаща, привязанный к плечу, не должен поднимать
		# весь корпус. Ограничиваем высоту опоры, остаток ткани ложится на пол.
		for step in 10:
			var low := {}
			for i in v.size():
				low[groups[i]] = minf(low.get(groups[i], INF), v[i].y)
			for part in low:
				var limit := 0.145 if part == "torso" else 0.115
				var offset: float = offsets.get(part,0.0)
				low[part] = maxf(low[part],offset-limit)
				offsets[part] = offset-low[part]
			if legs_up:
				for part: String in low:
					if "leg" in part or "foot" in part:
						low[part] = low.torso
			for i in v.size():
				var dy := 0.0
				for k in per:
					var idx := i * per + k
					dy -= bw[idx] * float(low.get(by_bind[bi[idx]], 0.0))
				v[i].y += dy
			for b in bind:
				shifts[b] = shifts.get(b, 0.0) - low.get(by_bind[b], 0.0)
		for b in bind:
			var bone := skel.find_bone(skin.get_bind_name(b)) if skin.get_bind_bone(b) < 0 else skin.get_bind_bone(b)
			g[bone].origin.y += shifts[b]
		# Подол между ногами и складки в местах смешения весов смягчаются о камень.
		for i in v.size():
			v[i].y = maxf(0.0, v[i].y - 0.008)
		var stains := PackedVector2Array()
		var chest: Vector3 = turn * g[skel.find_bone("Chest")].origin
		chest.x += 0.085 if variant % 2 else -0.085
		for pt in v:
			stains.append(Vector2(pt.x - chest.x, pt.z - chest.z))
		arr[Mesh.ARRAY_TEX_UV2] = stains
		arr[Mesh.ARRAY_VERTEX] = v
		arr[Mesh.ARRAY_NORMAL] = n
		arr[Mesh.ARRAY_BONES] = null
		arr[Mesh.ARRAY_WEIGHTS] = null
		arr[Mesh.ARRAY_TANGENT] = null
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return out


static func _transformed(m: ArrayMesh, xf: Transform3D) -> ArrayMesh:
	var out := ArrayMesh.new()
	for s in m.get_surface_count():
		var arr := m.surface_get_arrays(s)
		var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		for i in v.size():
			v[i] = xf * v[i]
		arr[Mesh.ARRAY_VERTEX] = v
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return out


## Капсулы коллизии позы: по группе вершин — ось главного направления, радиус охватывает CAPSULE_COVER вершин.
## [[точка a, точка b, радиус], …] в осях меша позы (поверхность 0 — у моделей она одна).
static func _capsules(m: Array, mesh: ArrayMesh) -> Array:
	var group: PackedStringArray = m[3]
	var v: PackedVector3Array = mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var sets := {}
	for i in mini(v.size(), group.size()):
		if group[i] == "":
			continue
		if not sets.has(group[i]):
			sets[group[i]] = []
		(sets[group[i]] as Array).append(v[i])
	var out := []
	for gname: String in sets:
		var pts: Array = sets[gname]
		if pts.size() < 4:
			continue
		var c := Vector3.ZERO
		for p: Vector3 in pts:
			c += p
		c /= pts.size()
		# Оси: главная (u) — степенной метод по ковариации, вторая (v) — так же в плоскости, поперёк u; третья w = u × v
		var cov := Basis(Vector3.ZERO, Vector3.ZERO, Vector3.ZERO)
		for p: Vector3 in pts:
			var d := p - c
			cov.x += d * d.x
			cov.y += d * d.y
			cov.z += d * d.z
		var u := _main_axis(cov, Vector3(1, 0.7, 0.3).normalized(), Vector3.ZERO)
		var av := _main_axis(cov, u.cross(Vector3.UP if absf(u.y) < 0.9 else Vector3.RIGHT).normalized(), u)
		var wv := u.cross(av).normalized()
		var t0 := INF
		var t1 := -INF
		var dv := []
		var dw := []
		for p: Vector3 in pts:
			var d := p - c
			var t := d.dot(u)
			t0 = minf(t0, t)
			t1 = maxf(t1, t)
			dv.append(absf(d.dot(av)))
			dw.append(absf(d.dot(wv)))
		dv.sort()
		dw.sort()
		var k := clampi(int(dv.size() * CAPSULE_COVER), 0, dv.size() - 1)
		var rv: float = dv[k]
		var rw: float = maxf(0.025, dw[k])
		# Плоская часть (туловище лёжа: широкое и тонкое) — 2–3 капсулы рядом радиусом по тонкой стороне: круглая
		# толстая капсула катала бы тело и не давала ему лечь спиной или грудью
		var n := 1
		var r := maxf(rv, rw)
		if rv > rw * 1.6:
			n = mini(3, ceili(rv / rw))
			r = rw
		for mi2 in n:
			var o := Vector3.ZERO if n == 1 else av * lerpf(-(rv - r), rv - r, float(mi2) / float(n - 1))
			var a := c + o + u * minf(t0 + r, (t0 + t1) * 0.5)
			var b := c + o + u * maxf(t1 - r, (t0 + t1) * 0.5)
			out.append([a, b, r])
	return out


## Главное направление ковариации cov (степенной метод), без составляющей along (уже найденная ось).
static func _main_axis(cov: Basis, start: Vector3, along: Vector3) -> Vector3:
	var u := start
	for _i in 32:
		var nu := cov * u
		if along != Vector3.ZERO:
			nu -= along * nu.dot(along)
		if nu.length() < 1e-9:
			break
		u = nu.normalized()
	return u


# ─── История ─────────────────────────────────────────────────────────────────

func _story(story: Dictionary, body: Dictionary) -> void:
	var head: Vector3 = body.head
	var hips: Vector3 = body.hips
	var xf: Transform3D = body.xf
	var ground := func(p: Vector3) -> float:
		var y := world.floor_at(Vector3(p.x, xf.origin.y + 0.3, p.z), 0.6, 1.2, true)
		return xf.origin.y if is_nan(y) else y
	if story.has("pool"):
		var at := head if story.pool == "head" else hips
		placer.place("blood_pool", Vector3(at.x, ground.call(at), at.z), NAN, {"tag": "лужа"})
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
			placer.place("blood_trail_%d" % (1 + i % PropLibrary.TRAIL_VARIANTS), Vector3(p.x, ground.call(p), p.z), yaw,
				{"no_shift": true})
	if story.has("item"):
		# Предмет у руки, снаружи от тела: от таза через кисть и дальше, пока не выйдет из габарита тела
		var hand: Vector3 = body.hand
		var off := hand - hips
		off.y = 0.0
		off = off.normalized() if off.length() > 0.05 else Vector3.RIGHT
		var inv: Transform3D = xf.affine_inverse()
		var ab: AABB = (body.mesh as Mesh).get_aabb().grow(0.08)
		var p := hand + off * 0.2
		for _i in 10:
			var l := inv * Vector3(p.x, xf.origin.y + 0.05, p.z)
			if not (l.x > ab.position.x and l.x < ab.end.x and l.z > ab.position.z and l.z < ab.end.z):
				break
			p += off * 0.1
		placer.place(story.item, Vector3(p.x, ground.call(p), p.z), NAN, {"tag": "у тела", "avoid_bodies": true})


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
	var g := world.floor_at(at, 0.9, 1.6)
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
