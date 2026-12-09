class_name HeroFingers
## Кисти героя (полировка демо 12, CLAUDE.md §8 «Руки»): объёмные лоуполи-руки, как в ретро-шутерах, вместо «варежки»
## модели. Квадратная ладонь, четыре отдельных пальца-бруска по три фаланги и большой палец из двух; ~180 треугольников
## на кисть, цвет кожи — с той же текстуры, что и руки (UV кожи предплечья модели).
## В скелете модели (Meshy + Mixamo) из пальцев есть только указательный (Proximal → Intermediate → Distal), поэтому:
##  • ладонь и большой палец — на кости кисти (BoneAttachment3D на <Side>Hand);
##  • четыре пальца — на кости указательного (<Side>IndexProximal): сгиб пальцев из hero_arms (_curl) гнёт все четыре.
## Поза пальцев в меше: правая обхватывает дно светильника снизу (сгиб RIGHT_BEND на фалангу, большой палец сбоку),
## левая чуть согнута (LEFT_BEND), из неё кидают; предмет в левой держится за горло (hero_arms).
## Свою «варежку» модель не рисует (hero_body: вершины кисти — в отдельную часть, она не показывается; тень — целая).

## Размеры от длины ладони L (от запястья до основания указательного в модели): ширина, толщина ладони.
const PALM_W := 0.82
const PALM_T := 0.3
## Фаланги пальцев (доли L) и длина пальца (указательный, средний, безымянный, мизинец).
const PHALANX := [0.36, 0.28, 0.22]
const FINGER_LEN := [0.95, 1.05, 0.97, 0.78]
## Ширина и толщина пальца (доли ширины и толщины ладони); зазор между пальцами — остаток ширины.
const FINGER_W := 0.21
const FINGER_T := 0.72
## Сгиб на фалангу, градусы: правая — обхват дна светильника, левая — чуть согнута.
const RIGHT_BEND := 30.0
const LEFT_BEND := 16.0
## Большой палец: основание (доли L, W, T) и направление (вдоль пальцев, к стороне большого пальца, к ладони).
const THUMB_AT := Vector3(0.3, 0.44, 0.1)
const THUMB_DIR_RIGHT := Vector3(0.55, 0.4, 0.75)
const THUMB_DIR_LEFT := Vector3(0.65, 0.6, 0.42)
const THUMB_SEG := [0.34, 0.27]


## Построить обе кисти. mat — материал рук (кожа, подсветка светильника, скрытие у камеры), layers — слой рук.
static func build(sk: Skeleton3D, mesh: Mesh, mat: Material, layers: int) -> void:
	for side in ["Left", "Right"]:
		var hand := sk.find_bone(side + "Hand")
		var prox := sk.find_bone(side + "IndexProximal")
		if hand < 0 or prox < 0:
			push_warning("HeroFingers: нет костей кисти (%s)" % side)
			continue
		# Кожа — как у предплечья (у «варежки» модели своя, темнее)
		var uv := _skin_uv(mesh, [sk.find_bone(side + "LowerArm")])
		var idx_o := sk.get_bone_rest(prox).origin
		var L := idx_o.length()
		var f := idx_o / L
		var hand_g := sk.get_bone_global_rest(hand)
		# Ладонь в позе покоя смотрит к бедру (как в hero_arms): у правой +X, у левой −X
		var p := hand_g.basis.inverse() * (Vector3.RIGHT if side == "Right" else Vector3.LEFT)
		p = (p - f * p.dot(f)).normalized()
		# Сторона большого пальца — вперёд по модели (+Z)
		var s := f.cross(p).normalized()
		if s.dot(hand_g.basis.inverse() * Vector3.BACK) < 0.0:
			s = -s
		var w := L * PALM_W
		var t := L * PALM_T
		var right: bool = side == "Right"
		# Ладонь и большой палец — в осях кости кисти
		var st := _begin()
		_box(st, f * L * 0.5 - p * t * 0.08, s, p, f, Vector3(w, t, L * 1.02), uv)
		var tb := f * L * THUMB_AT.x + s * w * THUMB_AT.y + p * t * THUMB_AT.z
		var td3: Vector3 = THUMB_DIR_RIGHT if right else THUMB_DIR_LEFT
		var td := (f * td3.x + s * td3.y + p * td3.z).normalized()
		var at := tb
		for i in THUMB_SEG.size():
			var d := td
			var ln: float = L * float(THUMB_SEG[i])
			var side_ax := d.cross(p).normalized()
			_box(st, at + d * ln * 0.5, side_ax, d.cross(side_ax).normalized(), d, Vector3(w * FINGER_W * 1.15, t * FINGER_T * 1.05, ln), uv)
			at += d * ln
		_attach(sk, hand, side + "Palm", _commit(st, mat), Transform3D(), layers)
		# Четыре пальца — в осях кисти, переведены в оси указательного (сгиб указательного гнёт все)
		var fs := _begin()
		var bend := deg_to_rad(RIGHT_BEND if right else LEFT_BEND)
		# Поворот вокруг оси «поперёк ладони» в ту сторону, где кончики уходят к ладони (+p)
		if s.cross(f).dot(p) < 0.0:
			bend = -bend
		for i in 4:
			var base := f * L + s * w * (0.375 - 0.25 * i)
			var dir := f
			var pos := base
			for k in PHALANX.size():
				dir = dir.rotated(s, bend).normalized()
				var ln: float = L * float(PHALANX[k]) * float(FINGER_LEN[i])
				var up := s.cross(dir).normalized()
				if up.dot(p) < 0.0:
					up = -up
				_box(fs, pos + dir * ln * 0.5, s, up, dir, Vector3(w * FINGER_W, t * FINGER_T * (1.0 - 0.08 * k), ln * 1.04), uv)
				pos += dir * ln
		var to_prox := sk.get_bone_rest(prox).affine_inverse()
		_attach(sk, prox, side + "Fingers", _commit(fs, mat), to_prox, layers)


static func _begin() -> SurfaceTool:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	return st


static func _commit(st: SurfaceTool, mat: Material) -> ArrayMesh:
	var m := st.commit()
	m.surface_set_material(0, mat)
	return m


## Брусок: центр, оси (x — поперёк, y — толщина, z — вдоль), размер; плоские нормали, UV — точка кожи.
static func _box(st: SurfaceTool, c: Vector3, ax: Vector3, ay: Vector3, az: Vector3, size: Vector3, uv: Vector2) -> void:
	var h := size * 0.5
	var corner := func(sx: float, sy: float, sz: float) -> Vector3:
		return c + ax * h.x * sx + ay * h.y * sy + az * h.z * sz
	var faces := [
		[az, [Vector3(-1, -1, 1), Vector3(1, -1, 1), Vector3(1, 1, 1), Vector3(-1, 1, 1)]],
		[-az, [Vector3(1, -1, -1), Vector3(-1, -1, -1), Vector3(-1, 1, -1), Vector3(1, 1, -1)]],
		[ax, [Vector3(1, -1, 1), Vector3(1, -1, -1), Vector3(1, 1, -1), Vector3(1, 1, 1)]],
		[-ax, [Vector3(-1, -1, -1), Vector3(-1, -1, 1), Vector3(-1, 1, 1), Vector3(-1, 1, -1)]],
		[ay, [Vector3(-1, 1, 1), Vector3(1, 1, 1), Vector3(1, 1, -1), Vector3(-1, 1, -1)]],
		[-ay, [Vector3(-1, -1, -1), Vector3(1, -1, -1), Vector3(1, -1, 1), Vector3(-1, -1, 1)]],
	]
	for fc: Array in faces:
		var q: Array = fc[1]
		var pts: Array[Vector3] = []
		for k: Vector3 in q:
			pts.append(corner.call(k.x, k.y, k.z))
		# Обход — наружу по нормали грани
		var n: Vector3 = fc[0]
		var tri := [0, 1, 2, 0, 2, 3]
		if (pts[1] - pts[0]).cross(pts[2] - pts[0]).dot(n) > 0.0:
			tri = [0, 2, 1, 0, 3, 2]
		for i in tri:
			st.set_normal(n)
			st.set_uv(uv)
			st.add_vertex(pts[i])


static func _attach(sk: Skeleton3D, bone: int, node_name: String, mesh: ArrayMesh, xf: Transform3D, layers: int) -> void:
	var ba := BoneAttachment3D.new()
	ba.name = node_name + "Bone"
	sk.add_child(ba)
	ba.bone_idx = bone
	var mi := MeshInstance3D.new()
	mi.name = node_name
	mi.mesh = mesh
	mi.transform = xf
	mi.layers = layers
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.material_override = mesh.surface_get_material(0)
	ba.add_child(mi)


## UV кожи: UV вершины модели в середине участка, который почти целиком висит на этих костях (средняя UV по
## развёртке попадала бы на шов или тёмное место).
static func _skin_uv(mesh: Mesh, bones: Array) -> Vector2:
	var arr := mesh.surface_get_arrays(0)
	var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var uvs: PackedVector2Array = arr[Mesh.ARRAY_TEX_UV]
	var bi: PackedInt32Array = arr[Mesh.ARRAY_BONES]
	var bw: PackedFloat32Array = arr[Mesh.ARRAY_WEIGHTS]
	var per := bi.size() / maxi(v.size(), 1)
	var pick: Array[int] = []
	var mid := Vector3.ZERO
	for i in v.size():
		var w := 0.0
		for k in per:
			if bi[i * per + k] in bones:
				w += bw[i * per + k]
		if w > 0.9:
			pick.append(i)
			mid += v[i]
	if pick.is_empty():
		return Vector2(0.5, 0.5)
	mid /= pick.size()
	var best := pick[0]
	for i in pick:
		if v[i].distance_squared_to(mid) < v[best].distance_squared_to(mid):
			best = i
	return uvs[best]
